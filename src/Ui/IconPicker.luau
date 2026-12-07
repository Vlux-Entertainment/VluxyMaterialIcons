--!strict
--# selene: allow(mixed_table)

--[=[
	The icon picker in a rule's editor: tabs of icons (the built-in themes' Material icons, Studio's
	own icon sets, and images already in the place), a search box, a "no icon" cell, and a button to
	use a pasted image id. The grid scrolls on its own.

	@class IconPicker
]=]

local FolderTint = require("../Services/FolderTint")
local Hint = require("./Hint")
local Icon = require("./Icons")
local Kit = require("./Kit")
local PlaceImages = require("../Pure/PlaceImages")
local Rules = require("../Pure/Rules")
local StudioIcons = require("../Pure/StudioIcons")
local Style = require("./Style")
local Text = require("../Pure/Text")
local Themes = require("../Pure/Themes")
local vide = require("../Packages/vide")

local create = vide.create :: any
local RunService = game:GetService("RunService")

local HEADER = Style.Header
local FIELD = Style.Field
local CARD = Style.Card
local ACCENT = Style.Accent
local corner = Kit.Corner
local stroke = Kit.Stroke
local padding = Kit.Padding
local list = Kit.List
local nextOrder = Kit.NextOrder

local IN_PLACE = "In place"
local TABS = { "Material", "Classes", "Studio", "Widgets", IN_PLACE }
local GRID_ROWS = 7
local GRID_HEIGHT = GRID_ROWS * (Style.Height.Action + Style.Space.M) - Style.Space.M + 2 * Style.Space.S
local SCAN_CAP = 300
local SCAN_BUDGET = 0.008

type Entry = { Icon: string, Text: string, Rule: { Rules.Rule }?, Names: { string }? }

-- session state, shared by every picker: the last tab, each tab's entries, and the place scan
local lastTab = TABS[1]
local tabEntries: { [string]: { Entry } } = {}
local placeEntries: { [PlaceImages.Image]: Entry } = {}
local placeImages: vide.Source<{ PlaceImages.Image }> = vide.source({})
local scanning: vide.Source<boolean> = vide.source(false)
local scanned = false

--[[
	@return { { Icon: string, Text: string } } -- every icon the built-in themes use, once each
]]
local function themeIcons(): { { Icon: string, Text: string } }
	local out, seen = {}, {}

	for _, theme in Themes.Builtin do
		for _, rule in theme.Rules do
			if rule.Icon and not seen[rule.Icon] then
				seen[rule.Icon] = true
				table.insert(out, { Icon = rule.Icon, Text = rule.Text })
			end
		end
	end

	return out
end

--[[
	@param found PlaceImages.Found
	@param instance Instance
	@return boolean -- false once the collection is full

	Adds the instance's own image and its Explorer icon; the Explorer icon is not on every Studio.
]]
local function scanOne(found: PlaceImages.Found, instance: Instance): boolean
	local image = if instance:IsA("Decal")
		then instance.Texture
		elseif instance:IsA("ImageLabel") or instance:IsA("ImageButton") then instance.Image
		else nil

	if image and not PlaceImages.Add(found, image, instance.Name) then
		return false
	end

	local ok, uri = pcall(function(): string?
		return ((instance :: any).ExplorerIconContent :: Content).Uri
	end)

	return not (ok and uri) or PlaceImages.Add(found, uri, instance.Name)
end

--[[
	Scans the place for the images it uses, a few milliseconds a frame so Studio stays responsive.
]]
local function scanPlace()
	if vide.untrack(scanning) then
		return
	end

	scanned = true
	scanning(true)
	table.clear(placeEntries)
	placeImages({})

	task.spawn(function()
		local skip = {}

		for _, entry in themeIcons() do
			skip[entry.Icon] = true
		end

		local found = PlaceImages.New(skip, SCAN_CAP)
		local started = os.clock()

		local full = false

		for _, name in FolderTint.Roots do
			local root = (game :: any):FindService(name) :: Instance?

			local descendants: { Instance } = if root and not full then root:GetDescendants() else {}

			for _, instance in descendants do
				if os.clock() - started > SCAN_BUDGET then
					placeImages(table.clone(found.List))
					task.wait()
					started = os.clock()
				end

				local ok, more = pcall(scanOne, found, instance)

				if ok and not more then
					full = true
					break
				end
			end
		end

		placeImages(table.clone(found.List))
		scanning(false)
	end)
end

--[[
	@param name string -- a tab
	@return { Entry } -- the tab's icons; the same tables each time, so their cells are kept
]]
local function entriesOf(name: string): { Entry }
	if name == IN_PLACE then
		local out = {}

		for _, image in placeImages() do
			local entry = placeEntries[image]

			if not entry then
				entry = { Icon = image.Icon, Text = image.Icon, Names = image.Names }
				placeEntries[image] = entry
			end

			table.insert(out, entry :: Entry)
		end

		return out
	end

	local cached = tabEntries[name]

	if cached then
		return cached
	end

	local out: { Entry } = {}

	if name == TABS[1] then
		for _, icon in themeIcons() do
			table.insert(out, { Icon = icon.Icon, Text = icon.Text, Rule = { { Text = icon.Text, Mode = "Words" } } })
		end
	else
		for _, set in StudioIcons.Sets do
			if set.Name == name then
				for _, icon in set.Icons do
					table.insert(out, { Icon = StudioIcons.Uri(set, icon), Text = icon.Name })
				end
			end
		end
	end

	tabEntries[name] = out

	return out
end

--[[
	@param entry Entry
	@param typed string -- the search
	@param words { string } -- the search's words, for the Material tab's rule match
	@return boolean -- whether the search finds the entry
]]
local function shows(entry: Entry, typed: string, words: { string }): boolean
	if typed == "" then
		return true
	elseif entry.Rule then
		return Text.Found(entry.Text, typed) or Rules.Match(typed, entry.Rule, words) ~= nil
	end

	local lower = string.lower(typed)

	if string.find(string.lower(entry.Text), lower, 1, true) then
		return true
	end

	local names: { string } = entry.Names or {}

	for _, name in names do
		if string.find(string.lower(name), lower, 1, true) then
			return true
		end
	end

	return false
end

--[[
	@param selected () -> boolean -- whether this cell is the rule's icon
	@param props { [string]: any } -- the cell's own properties and children
	@return TextButton -- a grid cell: clear at rest, filled on hover, outlined when selected
]]
local function gridCell(selected: () -> boolean, props: { [any]: any }): any
	local hovered = vide.source(false)

	props.BackgroundColor3 = function()
		return if selected() then Style.Selected else HEADER
	end
	props.BackgroundTransparency = function()
		return if selected() or hovered() then 0 else 1
	end
	props.AutoButtonColor = false
	props.Text = ""
	props.MouseEnter = function()
		hovered(true)
	end
	props.MouseLeave = function()
		hovered(false)
	end
	table.insert(props, corner(Style.Radius.S))
	table.insert(
		props,
		create("UIStroke")({
			Color = ACCENT,
			Thickness = 1.5,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Enabled = selected,
		})
	)
	table.insert(
		props,
		vide.action(function(instance: Instance)
			local cell = instance :: GuiObject

			if not vide.untrack(selected) then
				return
			end

			-- once layout and the canvas have settled (10 frames at most), scroll the grid just enough to show the cell
			task.spawn(function()
				for _ = 1, 10 do
					RunService.Heartbeat:Wait()

					local scroller = cell:FindFirstAncestorWhichIsA("ScrollingFrame")

					if not scroller or cell.AbsolutePosition == Vector2.zero then
						continue
					end

					local top = cell.AbsolutePosition.Y - scroller.AbsolutePosition.Y
					local bottom = top + cell.AbsoluteSize.Y + Style.Space.S - scroller.AbsoluteWindowSize.Y

					if scroller.AbsoluteCanvasSize.Y < scroller.CanvasPosition.Y + top + cell.AbsoluteSize.Y then
						continue
					end

					if bottom > 0 then
						scroller.CanvasPosition += Vector2.new(0, bottom)
					elseif top < 0 then
						scroller.CanvasPosition += Vector2.new(0, top - Style.Space.S)
					end

					return
				end
			end)
		end)
	)

	return create("TextButton")(props)
end

--[[
	@param name string
	@param order number
	@param tab () -> string -- the open tab
	@param open (name: string) -> ()
	@return TextButton -- one segment of the tabs row; the open one is filled and underlined
]]
local function tabButton(name: string, order: number, tab: () -> string, open: (string) -> ()): any
	local function chosen(): boolean
		return tab() == name
	end

	return create("TextButton")({
		Size = UDim2.fromScale(1 / #TABS, 1),
		BackgroundColor3 = HEADER,
		BackgroundTransparency = function()
			return if chosen() then 0 else 1
		end,
		AutoButtonColor = false,
		Text = name,
		TextColor3 = function()
			return if chosen() then Style.Text else Style.TextFaint
		end,
		TextSize = Style.Size.Caption,
		Font = Enum.Font.BuilderSansMedium,
		LayoutOrder = order,
		Activated = function()
			open(name)
		end,
		corner(Style.Radius.S),
		create("Frame")({
			Size = UDim2.new(1, -2 * Style.Space.M, 0, 2),
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			BackgroundColor3 = ACCENT,
			BorderSizePixel = 0,
			Visible = chosen,
		}),
	})
end

--[=[
	@within IconPicker
	@param current () -> string? -- the icon the rule has now, outlined in the grid
	@param pick (icon: string?) -> () -- called with the picked icon, or nil for "no icon"
	@return Frame -- tabs, a search box and a scrolling grid of icons
]=]
local function iconGrid(current: () -> string?, pick: (string?) -> ()): any
	local query = vide.source("")
	local tab = vide.source(lastTab)
	local grid: ScrollingFrame? = nil

	--[[ @return boolean -- whether the search box holds an image id to use as it is ]]
	local function pasted(): boolean
		local id = Rules.CleanIcon(query())

		return id ~= nil and (#id >= 5 or string.sub(id, 1, 11) == "rbxasset://")
	end

	--[[ Opens a tab; "In place" scans the place the first time. ]]
	local function openTab(name: string)
		lastTab = name

		if grid then
			grid.CanvasPosition = Vector2.zero
		end

		tab(name)

		if name == IN_PLACE and not scanned then
			scanPlace()
		end
	end

	local words = vide.derive(function()
		return Rules.Words(query())
	end)
	local entries = vide.derive(function()
		return entriesOf(tab())
	end)

	--[[ @return boolean -- whether the search is not an image id and no icon on this tab passes it ]]
	local noMatch = vide.derive(function(): boolean
		local typed = query()

		if typed == "" or Rules.CleanIcon(typed) ~= nil then
			return false
		end

		local typedWords = words()

		for _, entry in entries() do
			if shows(entry, typed, typedWords) then
				return false
			end
		end

		return true
	end)
	local tabs: { any } = { list(0, true) }

	for order, name in TABS do
		table.insert(tabs, tabButton(name, order, tab, openTab))
	end

	if lastTab == IN_PLACE and not scanned then
		scanPlace()
	end

	return create("Frame")({
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = FIELD,
		LayoutOrder = nextOrder(),
		corner(Style.Radius.S),
		stroke(),
		padding(Style.Space.M, Style.Space.M),
		list(Style.Space.M),
		create("Frame")({
			Size = UDim2.new(1, 0, 0, Style.Height.Inline),
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			table.unpack(tabs),
		}),
		Kit.SearchBox(query, "Search icons or paste an image id", function()
			if pasted() then
				pick(Rules.CleanIcon(query()))
			end
		end),
		create("TextButton")({
			Size = UDim2.new(1, 0, 0, Style.Height.Inline),
			BackgroundColor3 = CARD,
			Text = function()
				return `Use image {Rules.CleanIcon(query()) or ""}`
			end,
			TextColor3 = ACCENT,
			TextSize = Style.Size.Body,
			Font = Enum.Font.BuilderSansMedium,
			LayoutOrder = nextOrder(),
			Visible = pasted,
			Activated = function()
				pick(Rules.CleanIcon(query()))
			end,
			corner(Style.Radius.M),
			stroke(ACCENT),
		}),
		create("Frame")({
			Size = UDim2.new(1, 0, 0, Style.Height.Inline),
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			Visible = function()
				return tab() == IN_PLACE
			end,
			create("TextLabel")({
				Size = UDim2.new(1, -Style.Height.Inline, 1, 0),
				BackgroundTransparency = 1,
				Text = function()
					local count = #placeImages()

					return if scanning()
						then "Scanning..."
						elseif count == 0 then "No images found"
						else `{count} images in the place`
				end,
				TextColor3 = Style.TextFaint,
				TextSize = Style.Size.Caption,
				Font = Enum.Font.BuilderSans,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			create("TextButton")({
				Size = UDim2.fromOffset(Style.Height.Inline, Style.Height.Inline),
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				BackgroundTransparency = 1,
				Text = "",
				Activated = scanPlace,
				Hint.On("Scan the place again"),
				Icon("Refresh", {
					Size = UDim2.fromOffset(Style.Icon.M, Style.Icon.M),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					ImageColor3 = Style.TextFaint,
				}),
			}),
		}),
		create("TextLabel")({
			Size = UDim2.new(1, 0, 0, Style.Height.Inline),
			BackgroundTransparency = 1,
			Text = function()
				return `No icons match "{query()}". Try another tab, or paste an image id.`
			end,
			TextColor3 = Style.TextFaint,
			TextSize = Style.Size.Caption,
			Font = Enum.Font.BuilderSans,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = nextOrder(),
			Visible = noMatch,
		}),
		create("ScrollingFrame")({
			Size = UDim2.new(1, 0, 0, GRID_HEIGHT),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.fromScale(0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = 4,
			ScrollBarImageColor3 = Style.ScrollBar,
			LayoutOrder = nextOrder(),
			vide.action(function(instance: Instance)
				grid = instance :: ScrollingFrame
			end),
			create("UIPadding")({
				PaddingTop = UDim.new(0, Style.Space.S),
				PaddingBottom = UDim.new(0, Style.Space.S),
			}),
			create("UIGridLayout")({
				CellSize = UDim2.fromOffset(Style.Height.Action, Style.Height.Action),
				CellPadding = UDim2.fromOffset(Style.Space.M, Style.Space.M),
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			gridCell(function()
				return current() == nil
			end, {
				LayoutOrder = 0,
				Activated = function()
					pick(nil)
				end,
				Hint.On("No icon"),
				Icon("Close", {
					Size = UDim2.fromOffset(Style.Icon.L, Style.Icon.L),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					ImageColor3 = Style.TextFaint,
				}),
			}),
			vide.values(entries, function(entry: Entry, index: () -> number)
				local names = entry.Names

				return gridCell(function()
					return current() == entry.Icon
				end, {
					LayoutOrder = index,
					Visible = function()
						return shows(entry, query(), words())
					end,
					Activated = function()
						pick(entry.Icon)
					end,
					Hint.On(
						if entry.Rule
							then Text.Summary(entry.Text)
							elseif names then `{entry.Text}, on {table.concat(names, ", ")}`
							else entry.Text
					),
					create("ImageLabel")({
						Size = UDim2.fromOffset(Style.Icon.L, Style.Icon.L),
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						BackgroundTransparency = 1,
						Image = Rules.IconUri(entry.Icon),
					}),
				})
			end),
		}),
	})
end

return iconGrid
