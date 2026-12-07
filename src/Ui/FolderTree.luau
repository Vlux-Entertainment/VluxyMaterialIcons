--!strict
--# selene: allow(mixed_table)

--[=[
	The Folders page's tree: the place's folders and models under the roots Apply sweeps, with a
	search over all of them. Only the rows on screen are built. Studio's Selection is the only
	selection: clicks set it, and changes made in the Explorer show and scroll here.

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
local Selection = game:GetService("Selection")

type Row = Tree.Row<Instance>

local ROW_HEIGHT = Kit.RowHeight
local ROW_PADDING = Style.RowPadding
local INDENT = 16
local ARROW_WIDTH = Style.Icon.M + Style.Space.S
local SEARCH_MIN = 2
local SEARCH_CAP = 500
local STATUS_HEIGHT = 18
local YIELD_BUDGET = 0.008
local TREE_CHANGE_WINDOW = 0.2
local BLACK = Color3.new(0, 0, 0)
local DIM_HEX = Style.TextFaint:ToHex()
local SEARCH_HEIGHT = Style.Height.Inline + Style.Space.M * 2
local GLYPHS = { Custom = "Edit", Off = "Block" }
local GLYPH_HINTS = {
	Custom = "Custom: its own icon or colour",
	Off = "Opted out: Apply never changes it",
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

--[=[
	@within FolderTree
	@param tree PlaceTree.PlaceTree -- owned by the caller, which destroys it
	@return Frame -- a search box and the windowed tree; its connections end with the current vide scope
]=]
local function FolderTree(tree: PlaceTree.PlaceTree): any
	local query = vide.source("")
	local hits = vide.source({} :: { Row })
	local scanning = vide.source(false)
	local selected = vide.source({} :: { [Instance]: boolean })
	local viewTop = vide.source(0)
	local viewHeight = vide.source(600)
	local scroller: ScrollingFrame? = nil
	local live = true
	local searchId = 0
	local anchor: Instance? = nil
	local treeChangeAt = -math.huge
	local pending: { Instance } = {}
	local scrollTo: Instance? = nil

	--[[ @return boolean -- whether the search shows hits instead of the tree ]]
	local function searching(): boolean
		return #query() >= SEARCH_MIN
	end

	--[[ @return { Row } -- the rows shown, top to bottom: the search's hits or the open tree ]]
	local rows = vide.derive(function(): { Row }
		if searching() then
			return hits()
		end

		tree.Version()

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

	--[[ @return { Instance } -- Studio's selection, also written into `selected` for the highlights ]]
	local function readSelection(): { Instance }
		local list = Selection:Get()
		local set = {}

		for _, instance in list do
			set[instance] = true
		end

		selected(set)

		return list
	end

	--[[
		@param instance Instance
		@return boolean -- whether its row is in the list; scrolls to it when it is off screen
	]]
	local function scrollToRow(instance: Instance): boolean
		local slot = vide.untrack(slots)[instance]
		local frame = scroller

		if slot == nil or not frame then
			return false
		end

		local top = slot * ROW_HEIGHT
		local y = frame.CanvasPosition.Y
		local height = frame.AbsoluteSize.Y

		if top < y or top + ROW_HEIGHT > y + height then
			frame.CanvasPosition = Vector2.new(0, math.max(top - height / 2, 0))
		end

		return true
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

	--[[ Opens the nodes above the followed selection, and scrolls to its first row once it shows. ]]
	local function revealPass()
		if not live then
			return
		end

		for index = #pending, 1, -1 do
			if reveal(pending[index]) then
				table.remove(pending, index)
			end
		end

		local target = scrollTo

		if target and (scrollToRow(target) or #pending == 0) then
			scrollTo = nil
		end
	end

	--[[ Highlights Studio's selection; one not made in the tree is also opened and scrolled to. ]]
	local function follow()
		local list = readSelection()

		if os.clock() - treeChangeAt < TREE_CHANGE_WINDOW then
			return
		end

		pending = {}

		for _, instance in list do
			if isShown(instance) then
				table.insert(pending, instance)
			end
		end

		scrollTo = pending[1]
		revealPass()
	end

	--[[
		@param instance Instance
		@param input InputObject -- Shift picks the range from the last click, Ctrl adds or removes one
	]]
	local function click(instance: Instance, input: InputObject)
		treeChangeAt = os.clock()

		if input:IsModifierKeyDown(Enum.ModifierKey.Shift) then
			Selection:Set(Tree.RangeBetween(vide.untrack(rows), anchor or instance, instance))

			return
		end

		if input:IsModifierKeyDown(Enum.ModifierKey.Ctrl) then
			local list = Selection:Get()
			local at = table.find(list, instance)

			if at then
				table.remove(list, at)
			else
				table.insert(list, instance)
			end

			Selection:Set(list)
		else
			Selection:Set({ instance })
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

	local changed = Selection.SelectionChanged:Connect(follow)

	vide.cleanup(function()
		live = false
		changed:Disconnect()
	end)

	-- a scan that finishes may show the followed selection's next level
	vide.effect(function()
		tree.Version()

		if #pending > 0 or scrollTo then
			task.defer(revealPass)
		end
	end)

	task.defer(follow)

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
				return if isSelected() then Style.Selected else Style.Card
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

	return create("Frame")({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		create("Frame")({
			Size = UDim2.new(1, 0, 0, SEARCH_HEIGHT),
			BackgroundTransparency = 1,
			Kit.Padding(Style.Space.M, Style.Space.M),
			Hint.On("Find folders and models by name (2 letters or more)"),
			Kit.SearchBox(function(text: string)
				query(text)
				search(text)
			end, "Search folders and models"),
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

				scroller = frame
				-- on the frame's own signals, so its Destroy ends them
				frame:GetPropertyChangedSignal("CanvasPosition"):Connect(measure)
				frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
				measure()
			end),
			vide.values(onScreen, row),
		}),
	})
end

return FolderTree
