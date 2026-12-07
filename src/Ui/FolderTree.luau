--!strict
--# selene: allow(mixed_table)

--[=[
	The Folders page's tree: the place's folders and models under the roots Apply sweeps, with a
	search over all of them. Only the rows on screen are built. It keeps its own
	selection, shared with the properties pane; it never reads or changes Studio's Selection.

	@class FolderTree
]=]

local Hint = require("./Hint")
local Icon = require("./Icons")
local Kit = require("./Kit")
local Override = require("../Pure/Override")
local PlaceTree = require("../Services/PlaceTree")
local StudioIcons = require("../Pure/StudioIcons")
local Style = require("./Style")
local Text = require("../Pure/Text")
local Tree = require("../Pure/Tree")
local Window = require("../Pure/Window")
local vide = require("../Packages/vide")

local create = vide.create :: any

type Row = Tree.Row<Instance>
type MenuItem = { Text: string?, Run: (() -> ())? }

local ROW_HEIGHT = Kit.RowHeight
local ROW_PADDING = Style.RowPadding
local INDENT = 16
local ARROW_WIDTH = Style.Icon.M + Style.Space.S
local SEARCH_MIN = 2
local SEARCH_CAP = 500
local STATUS_HEIGHT = 18
local YIELD_BUDGET = 0.008
local BLACK = Color3.new(0, 0, 0)
local DIM_HEX = Style.TextFaint:ToHex()
local SEARCH_HEIGHT = Style.Height.Inline + Style.Space.M * 2
local MENU_CAP = 2000
local MENU_ROW = 28
local MENU_WIDTH = 180
local MENU_REACH = 2000
local MENU_Z = 10
local GLYPHS = { Custom = "Edit", Off = "Block" }
local GLYPH_HINTS = {
	Custom = "Custom: its own icon or colour",
	Off = "Styling off: keeps Studio's icon",
}

local classIcons: { [string]: string } = {}

for _, set in StudioIcons.Sets do
	if set.Name == "Classes" then
		for _, entry in set.Icons do
			classIcons[entry.Name] = StudioIcons.Uri(set, entry)
		end
	end
end

--[[
	@param instance Instance
	@return boolean -- whether the tree shows it as a row
]]
local function isShown(instance: Instance): boolean
	return instance:IsA("Folder") or instance:IsA("Model")
end

--[[
	@param instance Instance
	@return string -- its own ExplorerIconContent, else its class icon, else a folder
	@return Color3 -- a folder's IconTint, or white when it has none
]]
local function iconOf(instance: Instance): (string, Color3)
	local ok, content = pcall(function()
		return (instance :: any).ExplorerIconContent :: Content
	end)
	local uri = if ok and content then content.Uri else nil
	local tint = Style.White

	if instance:IsA("Folder") then
		local tinted, value = pcall(function()
			return (instance :: any).IconTint :: Color3
		end)

		if tinted and value ~= BLACK then
			tint = value
		end
	end

	return if uri and uri ~= "" then uri else classIcons[instance.ClassName] or classIcons.Folder, tint
end

--[[
	@param instance Instance
	@return string -- the names above it from its service down, such as "Workspace › Map"
]]
local function pathOf(instance: Instance): string
	local names = {}
	local at = instance.Parent

	while at and at ~= game do
		table.insert(names, 1, at.Name)
		at = at.Parent
	end

	return Tree.PathLabel(names)
end

--[[
	@param instance Instance
	@param into { Instance } -- filled with the shown instances under it, stopping at each one
]]
local function shownChildren(instance: Instance, into: { Instance })
	for _, child in instance:GetChildren() do
		if #into > MENU_CAP then
			return
		end

		if isShown(child) then
			table.insert(into, child)
		else
			shownChildren(child, into)
		end
	end
end

--[[
	@param instance Instance
	@return Instance? -- the row above it in the tree: the nearest shown ancestor or its service
]]
local function parentRow(instance: Instance): Instance?
	local at = instance.Parent

	while at and at ~= game do
		if isShown(at) or at.Parent == game then
			return at
		end

		at = at.Parent
	end

	return nil
end

--[=[
	@within FolderTree
	@param tree PlaceTree.PlaceTree -- owned by the caller, which destroys it
	@param say (text: string) -> () -- shows a short message, such as a capped menu action
	@param picked vide.Source<{ Instance }> -- the page's selection, which the tree sets
	@return Frame -- a search box and the windowed tree; its connections end with the current vide scope
]=]
local function FolderTree(tree: PlaceTree.PlaceTree, say: (string) -> (), picked: any): any
	local query = vide.source("")
	local hits = vide.source({} :: { Row })
	local scanning = vide.source(false)
	local seeded: { [Instance]: boolean } = {}

	-- the page's selection outlives this view, so a tab switch shows it highlighted again
	for _, instance in vide.untrack(picked) do
		seeded[instance] = true
	end

	local selected = vide.source(seeded)
	local viewTop = vide.source(0)
	local viewHeight = vide.source(600)
	local live = true
	local searchId = 0
	local anchor: Instance? = nil
	local pending: { Instance } = {}
	local rootFrame: GuiObject? = nil
	local focusReleased: RBXScriptConnection? = nil
	local menu = vide.source(nil :: { Instance: Instance, At: Vector2 }?)

	--[[ @return boolean -- whether the search shows hits instead of the tree ]]
	local function searching(): boolean
		return #query() >= SEARCH_MIN
	end

	--[[ @return { Row } -- the rows shown, top to bottom: the search's hits or the open tree ]]
	local rows = vide.derive(function(): { Row }
		tree.Version()

		if searching() then
			local alive: { Row } = {}

			for _, row in hits() do
				if row.Node.Key:IsDescendantOf(game) then
					table.insert(alive, row)
				end
			end

			return alive
		end

		return Tree.Flatten(tree.Roots, tree.Expanded)
	end)

	--[[ @return { [Instance]: number } -- each shown instance's slot, from 0 ]]
	local slots = vide.derive(function(): { [Instance]: number }
		local out = {}

		for index, row in rows() do
			out[row.Node.Key] = index - 1
		end

		return out
	end)

	--[[ @return { Instance } -- the rows on screen plus a few each side; only these are built ]]
	local function onScreen(): { Instance }
		local list = rows()
		local first, last = Window.Range(#list, nil, 0, viewTop(), viewHeight(), ROW_HEIGHT, ROW_PADDING)
		local out = {}

		for index = first + 1, last + 1 do
			table.insert(out, list[index].Node.Key)
		end

		return out
	end

	--[[
		@param typed string
		Scans every root for folders and models whose name holds `typed`, a few ms a frame, into `hits`.
	]]
	local function search(typed: string)
		searchId += 1

		local id = searchId

		hits({})
		scanning(#typed >= SEARCH_MIN)

		if #typed < SEARCH_MIN then
			return
		end

		task.spawn(function()
			-- a frame late, so fast typing starts one scan rather than one per key
			task.wait()

			local found: { Row } = {}
			local stack: { Instance } = {}
			local last = os.clock()

			for index = #tree.Roots, 1, -1 do
				table.insert(stack, tree.Roots[index].Key)
			end

			while #stack > 0 and #found < SEARCH_CAP do
				if not live or id ~= searchId then
					return
				end

				local at = table.remove(stack) :: Instance
				local children = at:GetChildren()

				for index = #children, 1, -1 do
					table.insert(stack, children[index])
				end

				if isShown(at) and Text.Found(at.Name, typed) then
					table.insert(found, {
						Node = { Key = at, Path = {}, Children = {} },
						Depth = 0,
						Expanded = false,
						Loading = false,
						HasChildren = false,
					})
				end

				if os.clock() - last > YIELD_BUDGET then
					hits(table.clone(found))
					task.wait()
					last = os.clock()
				end
			end

			if live and id == searchId then
				hits(found)
				scanning(false)
			end
		end)
	end

	-- each change of the typed text starts a new search
	vide.effect(function()
		local text = query()

		vide.untrack(function()
			search(text)
		end)
	end)

	--[[ @param list { Instance } -- becomes the page's selection and the highlighted rows ]]
	local function setPicked(list: { Instance })
		local set = {}

		for _, instance in list do
			set[instance] = true
		end

		selected(set)
		picked(list)
	end

	--[[
		@param instance Instance
		@return boolean -- true once every node above it is open and scanned, or it is not in the tree
	]]
	local function reveal(instance: Instance): boolean
		local chain = {}
		local at = instance.Parent

		while at and at ~= game do
			if isShown(at) or at.Parent == game then
				table.insert(chain, 1, at)
			end

			at = at.Parent
		end

		for _, key in chain do
			local node = tree.Get(key)

			if not node then
				return true
			end

			tree.Expand(key)

			if node.Children == nil then
				return false
			end
		end

		return true
	end

	--[[ Opens the nodes above the selection made by the menu. ]]
	local function revealPass()
		if not live then
			return
		end

		vide.batch(function()
			for index = #pending, 1, -1 do
				if reveal(pending[index]) then
					table.remove(pending, index)
				end
			end
		end)
	end

	--[[
		@param list { Instance }
		@return { Instance } -- the list cut to MENU_CAP, with a message when it was longer
	]]
	local function capped(list: { Instance }): { Instance }
		if #list <= MENU_CAP then
			return list
		end

		say(`Only the first {MENU_CAP} taken`)

		return table.move(list, 1, MENU_CAP, 1, {})
	end

	--[[
		@param instance Instance
		@param input InputObject -- Shift picks the range from the last click, Ctrl adds or removes one
	]]
	local function click(instance: Instance, input: InputObject)
		if input:IsModifierKeyDown(Enum.ModifierKey.Shift) then
			setPicked(capped(Tree.RangeBetween(vide.untrack(rows), anchor or instance, instance)))

			return
		end

		if input:IsModifierKeyDown(Enum.ModifierKey.Ctrl) then
			local list = table.clone(vide.untrack(picked))
			local at = table.find(list, instance)

			if at then
				table.remove(list, at)
			else
				table.insert(list, instance)
			end

			setPicked(list)
		else
			setPicked({ instance })

			-- a search hit opens its folders in the tree, so it is still there once the search is cleared
			if vide.untrack(searching) then
				pending = { instance }
				revealPass()
			end
		end

		anchor = instance
	end

	--[[ @param instance Instance -- opens or closes its node ]]
	local function toggle(instance: Instance)
		if tree.Expanded[instance] then
			tree.Collapse(instance)
		else
			tree.Expand(instance)
		end
	end

	--[[ @param list { Instance } -- selects these and opens the nodes above them, without scrolling ]]
	local function selectRows(list: { Instance })
		setPicked(list)
		pending = table.clone(list)
		revealPass()
	end

	--[[ Opens every node below `start`, a level at a time as the scans finish, up to MENU_CAP rows. ]]
	local function expandBelow(start: Instance)
		task.spawn(function()
			local level = { start }
			local count = 0

			while #level > 0 and live do
				vide.batch(function()
					for _, key in level do
						tree.Expand(key)
					end
				end)

				local nextLevel, empty = {}, {}
				local full = false

				for _, key in level do
					local node = tree.Get(key)

					-- the scan runs on its own budget; a node closed or removed meanwhile is skipped
					while live and node and node.Children == nil and tree.Expanded[key] and tree.Get(key) == node do
						task.wait()
					end

					local children = if node and tree.Expanded[key] then node.Children else nil

					if children and #children == 0 then
						table.insert(empty, key)
					end

					for _, child in (children or {}) :: { PlaceTree.Node } do
						if count >= MENU_CAP then
							full = true

							break
						end

						count += 1
						table.insert(nextLevel, child.Key)
					end
				end

				vide.batch(function()
					for _, key in empty do
						tree.Collapse(key)
					end
				end)

				if full then
					say(`Opened the first {MENU_CAP} rows`)

					return
				end

				level = nextLevel
			end
		end)
	end

	--[[ Closes every open node in the tree. ]]
	local function collapseAll()
		vide.batch(function()
			for key in table.clone(tree.Expanded) do
				tree.Collapse(key)
			end
		end)
	end

	--[[
		@param instance Instance
		@return { MenuItem } -- the menu's items for the row; an empty one is the divider
	]]
	local function menuItems(instance: Instance): { MenuItem }
		local items: { MenuItem } = {}
		local node = tree.Get(instance)
		local opens = not vide.untrack(searching) and node ~= nil and (node.Children == nil or #node.Children > 0)
		local parent = parentRow(instance)
		local children: { Instance } = {}
		local hasChildren = if node and node.Children then #node.Children > 0 else nil

		if hasChildren == nil then
			shownChildren(instance, children)
			hasChildren = #children > 0
		end

		if opens then
			table.insert(items, {
				Text = if tree.Expanded[instance] then "Collapse" else "Expand",
				Run = function()
					toggle(instance)
				end,
			})
			table.insert(items, {
				Text = "Expand all below",
				Run = function()
					expandBelow(instance)
				end,
			})
		end

		if not vide.untrack(searching) then
			table.insert(items, { Text = "Collapse all", Run = collapseAll })
		end

		local selects: { MenuItem } = {}

		if hasChildren then
			table.insert(selects, {
				Text = "Select children",
				Run = function()
					if #children == 0 then
						shownChildren(instance, children)
					end

					selectRows(capped(children))
				end,
			})
			table.insert(selects, {
				Text = "Select all descendants",
				Run = function()
					local found = {}

					for _, descendant in instance:GetDescendants() do
						if isShown(descendant) then
							table.insert(found, descendant)

							if #found > MENU_CAP then
								break
							end
						end
					end

					selectRows(capped(found))
				end,
			})
		end

		if parent and isShown(instance) then
			table.insert(selects, {
				Text = "Select parent",
				Run = function()
					selectRows({ parent })
				end,
			})
			table.insert(selects, {
				Text = "Select siblings",
				Run = function()
					local siblings = {}

					shownChildren(parent, siblings)
					selectRows(capped(siblings))
				end,
			})
		end

		if #items > 0 and #selects > 0 then
			table.insert(items, {})
		end

		table.move(selects, 1, #selects, #items + 1, items)

		return items
	end

	--[[
		@param instance Instance
		@param at Vector3 -- the pointer, in the widget
		Selects the row if it is not selected, then opens its menu there.
	]]
	local function openMenu(instance: Instance, at: Vector3)
		if not vide.untrack(selected)[instance] then
			selectRows({ instance })
			anchor = instance
		end

		menu(nil)
		menu({ Instance = instance, At = Vector2.new(at.X, at.Y) })
	end

	vide.cleanup(function()
		live = false

		if focusReleased then
			focusReleased:Disconnect()
		end
	end)

	-- a scan that finishes may show the followed selection's next level
	vide.effect(function()
		tree.Version()

		if #pending > 0 then
			task.defer(revealPass)
		end
	end)

	--[[
		@param instance Instance
		@return TextButton -- one row; its signals end with its vide scope
	]]
	local function row(instance: Instance): any
		local tick = vide.source(0)
		local hovered = vide.source(false)
		local connections: { RBXScriptConnection } = {}

		--[[ @param signal RBXScriptSignal -- redraws the row when it fires ]]
		local function watch(signal: RBXScriptSignal)
			table.insert(
				connections,
				signal:Connect(function()
					tick(vide.untrack(tick) + 1)
				end)
			)
		end

		watch(instance:GetPropertyChangedSignal("Name"))
		watch(instance:GetAttributeChangedSignal(Override.Attribute))
		pcall(function()
			watch((instance :: any):GetPropertyChangedSignal("ExplorerIconContent"))
		end)

		if instance:IsA("Folder") then
			pcall(function()
				watch(instance:GetPropertyChangedSignal("IconTint"))
			end)
		end

		vide.cleanup(function()
			for _, connection in connections do
				connection:Disconnect()
			end
		end)

		--[[ @return Row? -- the row's place in the list, nil while it is leaving ]]
		local function info(): Row?
			local slot = slots()[instance]

			return if slot then rows()[slot + 1] else nil
		end

		--[[ @return number -- where the arrow starts, indented by depth ]]
		local function left(): number
			local now = info()

			return Style.Space.S + (if now then now.Depth else 0) * INDENT
		end

		--[[ @return boolean ]]
		local function isSelected(): boolean
			return selected()[instance] == true
		end

		--[[ @return string -- "Auto", "Custom" or "Off" ]]
		local function kind(): string
			tick()

			return Override.Parse(instance:GetAttribute(Override.Attribute)).Kind
		end

		--[[ @return string -- the arrow's icon: loading, open or closed ]]
		local function arrow(): string
			local now = info()

			return if now and now.Loading
				then "Refresh"
				elseif now and now.Expanded then "ExpandMore"
				else "ChevronRight"
		end

		return Kit.Own(create("TextButton")({
			Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
			Position = function()
				return UDim2.fromOffset(0, (slots()[instance] or 0) * ROW_HEIGHT)
			end,
			BackgroundColor3 = function()
				return if isSelected() then Style.Selected else Style.Header
			end,
			BackgroundTransparency = function()
				return if isSelected() or hovered() then 0 else 1
			end,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			MouseEnter = function()
				hovered(true)
			end,
			MouseLeave = function()
				hovered(false)
			end,
			Activated = function(input: InputObject)
				click(instance, input)
			end,
			InputBegan = function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.MouseButton2 then
					openMenu(instance, input.Position)
				end
			end,
			create("Frame")({
				Size = UDim2.new(0, 2, 1, 0),
				BackgroundColor3 = Style.Accent,
				BorderSizePixel = 0,
				Visible = isSelected,
			}),
			Kit.Divider(),
			create("TextButton")({
				Size = UDim2.fromOffset(ARROW_WIDTH, ROW_HEIGHT),
				Position = function()
					return UDim2.fromOffset(left(), 0)
				end,
				BackgroundTransparency = 1,
				Text = "",
				Visible = function()
					local now = info()

					return now ~= nil and now.HasChildren and not searching()
				end,
				Activated = function()
					toggle(instance)
				end,
				Hint.On(function()
					local now = info()

					return if now and now.Loading then "Looking for folders and models..." else ""
				end),
				Icon(arrow, {
					Size = UDim2.fromOffset(Style.Icon.M, Style.Icon.M),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					ImageColor3 = function()
						return if arrow() == "Refresh" then Style.TextFaint else Style.TextDim
					end,
				}),
			}),
			create("ImageLabel")({
				Size = UDim2.fromOffset(Style.Icon.M, Style.Icon.M),
				AnchorPoint = Vector2.new(0, 0.5),
				Position = function()
					return UDim2.new(0, left() + ARROW_WIDTH, 0.5, 0)
				end,
				BackgroundTransparency = 1,
				Image = function()
					tick()

					return (iconOf(instance))
				end,
				ImageColor3 = function()
					tick()

					local _, tint = iconOf(instance)

					return tint
				end,
			}),
			create("TextLabel")({
				Size = function()
					return UDim2.new(1, -(left() + ARROW_WIDTH + Style.Icon.M + Style.Space.M * 2 + Style.Icon.S), 1, 0)
				end,
				Position = function()
					return UDim2.fromOffset(left() + ARROW_WIDTH + Style.Icon.M + Style.Space.M, 0)
				end,
				BackgroundTransparency = 1,
				RichText = true,
				Text = function()
					tick()

					local name = Text.Escape(instance.Name)

					if searching() then
						return `{name}  <font color="#{DIM_HEX}">{Text.Escape(pathOf(instance))}</font>`
					end

					local now = info()
					local path: { Instance } = if now then now.Node.Path else {}
					local names = {}

					for _, hidden in path do
						table.insert(names, Text.Escape(hidden.Name))
					end

					return if #names == 0
						then name
						else `<font color="#{DIM_HEX}">{Tree.PathLabel(names)} › </font>{name}`
				end,
				TextColor3 = Style.Text,
				TextSize = Style.Size.Row,
				Font = Enum.Font.BuilderSansMedium,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}),
			Icon(function()
				return GLYPHS[kind()] or "Close"
			end, {
				Size = UDim2.fromOffset(Style.Icon.S, Style.Icon.S),
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -Style.Space.M, 0.5, 0),
				ImageColor3 = Style.TextFaint,
				Visible = function()
					return kind() ~= "Auto"
				end,
				Hint.On(function()
					return GLYPH_HINTS[kind()] or ""
				end),
			}),
		}))
	end

	--[[ @return string -- under the search box: searching, nothing found, or the cap reached ]]
	local function status(): string
		local count = #hits()

		return if scanning()
			then "Searching..."
			elseif count == 0 then "No folders or models match"
			elseif count >= SEARCH_CAP then `First {SEARCH_CAP} shown; type more to narrow it`
			else `{count} found`
	end

	--[[ @return number -- where the list starts: under the search box and, while searching, the status ]]
	local function listTop(): number
		return SEARCH_HEIGHT + if searching() then STATUS_HEIGHT else 0
	end

	--[[ @param input InputObject -- Esc closes the menu ]]
	local function menuKey(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Escape then
			menu(nil)
		end
	end

	--[[
		@param open () -> { Instance: Instance, At: Vector2 }
		@return Frame -- a click catcher over the tree and the menu at the pointer, kept inside the tree
	]]
	local function menuView(open: () -> { Instance: Instance, At: Vector2 }): any
		local state = vide.untrack(open)
		local items = menuItems(state.Instance)
		local buttons: { any } = { Kit.List(0) }
		local height = Style.Space.S * 2
		local origin = if rootFrame then rootFrame.AbsolutePosition else Vector2.zero
		local area = if rootFrame then rootFrame.AbsoluteSize else Vector2.zero

		for order, item in items do
			local run = item.Run

			if not run then
				height += 1 + Style.Space.S * 2
				table.insert(
					buttons,
					create("Frame")({
						Size = UDim2.new(1, 0, 0, 1 + Style.Space.S * 2),
						BackgroundTransparency = 1,
						LayoutOrder = order,
						ZIndex = MENU_Z,
						create("Frame")({
							Size = UDim2.new(1, 0, 0, 1),
							Position = UDim2.fromOffset(0, Style.Space.S),
							BackgroundColor3 = Style.TooltipStroke,
							BorderSizePixel = 0,
							ZIndex = MENU_Z,
						}),
					})
				)

				continue
			end

			local hovered = vide.source(false)

			height += MENU_ROW
			table.insert(
				buttons,
				create("TextButton")({
					Size = UDim2.new(1, 0, 0, MENU_ROW),
					BackgroundColor3 = Style.InputStroke,
					BackgroundTransparency = function()
						return if hovered() then 0 else 1
					end,
					AutoButtonColor = false,
					Text = item.Text,
					TextColor3 = Style.Text,
					TextSize = Style.Size.Body,
					Font = Enum.Font.BuilderSansMedium,
					TextXAlignment = Enum.TextXAlignment.Left,
					LayoutOrder = order,
					ZIndex = MENU_Z,
					MouseEnter = function()
						hovered(true)
					end,
					MouseLeave = function()
						hovered(false)
					end,
					InputBegan = menuKey,
					Activated = function()
						menu(nil)
						run()
					end,
					Kit.Corner(Style.Radius.S),
					Kit.Padding(Style.Space.M, 0),
				})
			)
		end

		local at = state.At - origin
		local x = math.clamp(at.X, 0, math.max(area.X - MENU_WIDTH, 0))
		local y = math.clamp(at.Y, 0, math.max(area.Y - height, 0))

		return create("TextButton")({
			-- reaches past the tree over the property pane, so a click there closes the menu too
			Size = UDim2.new(1, 0, 1, MENU_REACH),
			BackgroundTransparency = 1,
			Text = "",
			ZIndex = MENU_Z,
			Activated = function()
				menu(nil)
			end,
			InputBegan = function(input: InputObject)
				menuKey(input)

				if input.UserInputType == Enum.UserInputType.MouseButton2 then
					menu(nil)
				end
			end,
			create("Frame")({
				Size = UDim2.fromOffset(MENU_WIDTH, height),
				Position = UDim2.fromOffset(x, y),
				BackgroundColor3 = Style.Tooltip,
				ZIndex = MENU_Z,
				Kit.Corner(Style.Radius.M),
				Kit.Stroke(Style.TooltipStroke),
				create("UIPadding")({
					PaddingTop = UDim.new(0, Style.Space.S),
					PaddingBottom = UDim.new(0, Style.Space.S),
					PaddingLeft = UDim.new(0, Style.Space.S),
					PaddingRight = UDim.new(0, Style.Space.S),
				}),
				table.unpack(buttons),
			}),
		})
	end

	return create("Frame")({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		vide.action(function(instance: Instance)
			rootFrame = instance :: GuiObject

			-- after it is parented; a menu closes when the dock widget loses focus (no widget in the harness)
			task.defer(function()
				local gui = instance:FindFirstAncestorWhichIsA("PluginGui")

				if live and gui then
					focusReleased = gui.WindowFocusReleased:Connect(function()
						menu(nil)
					end)
				end
			end)
		end),
		create("Frame")({
			Size = UDim2.new(1, 0, 0, SEARCH_HEIGHT),
			BackgroundTransparency = 1,
			Kit.Padding(Style.Space.M, Style.Space.M),
			Kit.SearchBox(query, "Search folders and models (2+ letters)"),
		}),
		create("TextLabel")({
			Size = UDim2.new(1, -Style.Space.M * 2, 0, STATUS_HEIGHT),
			Position = UDim2.fromOffset(Style.Space.M, SEARCH_HEIGHT - Style.Space.S),
			BackgroundTransparency = 1,
			Text = status,
			TextColor3 = Style.TextFaint,
			TextSize = Style.Size.Caption,
			Font = Enum.Font.BuilderSansMedium,
			TextXAlignment = Enum.TextXAlignment.Left,
			Visible = searching,
		}),
		create("ScrollingFrame")({
			Size = function()
				return UDim2.new(1, 0, 1, -listTop())
			end,
			Position = function()
				return UDim2.fromOffset(0, listTop())
			end,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = function()
				-- room under the last row so the toast never covers it
				return UDim2.fromOffset(0, #rows() * ROW_HEIGHT + Kit.ToastClearance)
			end,
			ScrollBarThickness = 4,
			ScrollBarImageColor3 = Style.ScrollBar,
			vide.action(function(instance: Instance)
				local frame = instance :: ScrollingFrame

				local function measure()
					viewTop(frame.CanvasPosition.Y)
					viewHeight(frame.AbsoluteSize.Y)
				end

				-- on the frame's own signals, so its Destroy ends them
				frame:GetPropertyChangedSignal("CanvasPosition"):Connect(measure)
				frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
				measure()
			end),
			vide.values(onScreen, row),
		}),
		vide.show(menu, menuView),
	})
end

return FolderTree
