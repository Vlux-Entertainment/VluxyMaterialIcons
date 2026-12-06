--!strict
--# selene: allow(mixed_table)

--[=[
	The dock widget's contents: a top bar (new theme, settings), the theme list, and the picked
	theme's rules. Click a theme to see its rules; Apply on the picked row styles the place. Built-in
	and shared themes are read-only (Copy to edit). Explanations live in hover hints.

	@class Panel
]=]

local ColorWheel = require("./ColorWheel")
local Controls = require("./Controls")
local FolderTint = require("../Services/FolderTint")
local Hex = require("../Pure/Hex")
local Hint = require("./Hint")
local Icon = require("./Icons")
local Library = require("../Pure/Library")
local Lists = require("../Pure/Lists")
local PlaceConfig = require("../Services/PlaceConfig")
local Rules = require("../Pure/Rules")
local Store = require("../State/Store")
local Style = require("./Style")
local Themes = require("../Pure/Themes")
local vide = require("../Packages/vide")

local create = vide.create :: any
local RunService = game:GetService("RunService")

local BACKGROUND = Style.Background
local CARD = Style.Card
local HEADER = Style.Header
local FIELD = Style.Field
local STROKE = Style.Stroke
local TEXT = Style.Text
local MUTED = Style.Muted
local SUBTLE = Style.Subtle
local ACCENT = Style.Accent
local DANGER = Style.Danger
local ROW_HEIGHT = Style.Height.Action
local ROW_PADDING = 5
local TOAST_CLEARANCE = Style.Height.Inline + Style.Space.M
local BUTTON = 28
local BUTTON_GAP = Style.Space.S
local BUTTON_INSET = 6
local SWATCH = 20
local TEXT_X = Style.Space.M + SWATCH + Style.Space.M
local HEADER_HEIGHT = Style.Space.L + BUTTON + Style.Space.S
local SEARCH_AFTER = 8
local APPLY_WIDTH = 72
local SHOWN_NAMES: { [string]: string } =
	{ Default = "None", MaterialIcons = "Material Icons", StandardColored = "Standard Colored" }
local KIND_HINTS = {
	MaterialIcons = "Material folder icons by name",
	StandardColored = "Colours only, no icons",
	Default = "Removes the icons and tints this plugin set",
}
local MODE_NAMES = {
	Words = "Whole words",
	Contains = "Contains",
	StartsWith = "Starts with",
	EndsWith = "Ends with",
	Strict = "Exact name",
}
local KEY_SPAN = 100000
local EMPTY_RULE = { Text = "", Mode = "Words" }

local order = 0

--[[
	@return number -- the next LayoutOrder, so blocks show in the order they were built
]]
local function nextOrder(): number
	order += 1

	return order
end

--[[
	@param radius number
	@return UICorner
]]
local function corner(radius: number): any
	return create("UICorner")({ CornerRadius = UDim.new(0, radius) })
end

--[[
	@param color any -- Color3 or a source of one; STROKE when nil
	@return UIStroke -- a 1 px border
]]
local function stroke(color: any?): any
	return create("UIStroke")({
		Color = color or STROKE,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

--[[
	@param visible (() -> boolean)? -- always shown when nil
	@return Frame -- a 1 px divider line along the bottom of its parent
]]
local function divider(visible: (() -> boolean)?): any
	return create("Frame")({
		Size = UDim2.new(1, 0, 0, 1),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		BackgroundColor3 = Style.Divider,
		BorderSizePixel = 0,
		Visible = visible or true,
	})
end

--[[
	@param children { any }
	@return Frame -- a section header's title line: Space.L above it, Space.S between it and the divider
]]
local function titleLine(children: { any }): any
	return create("Frame")({
		Size = UDim2.new(1, 0, 0, BUTTON),
		Position = UDim2.fromOffset(0, Style.Space.L),
		BackgroundTransparency = 1,
		table.unpack(children),
	})
end

--[[
	@param shown { () -> boolean } -- whether each button of a row shows, rightmost first
	@param index number
	@return number -- button `index`'s distance from the right edge, packed past the visible ones before it
]]
local function packedX(shown: { () -> boolean }, index: number): number
	local x = BUTTON_INSET

	for at = 1, index - 1 do
		if shown[at]() then
			x += BUTTON + BUTTON_GAP
		end
	end

	return x
end

--[[
	@param x number
	@param y number
	@return UIPadding
]]
local function padding(x: number, y: number): any
	return create("UIPadding")({
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
	})
end

--[[
	@param gap number
	@param horizontal boolean?
	@return UIListLayout
]]
local function list(gap: number, horizontal: boolean?): any
	return create("UIListLayout")({
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
	})
end

--[[
	@param text string | () -> string
	@param color Color3?
	@param visible (() -> boolean)?
	@return TextLabel
]]
local function label(text: any, color: Color3?, visible: (() -> boolean)?): any
	return create("TextLabel")({
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = color or TEXT,
		TextSize = Style.Size.Row,
		Font = Enum.Font.BuilderSansMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = visible or true,
		LayoutOrder = nextOrder(),
	})
end

--[[
	@param props { [string]: any } -- Text, Color, Width, Visible and Activated, all optional but Activated
	@return TextButton
]]
local function button(props: { [string]: any }): any
	return create("TextButton")({
		Size = UDim2.fromOffset(props.Width or 0, Style.Height.Inline),
		AutomaticSize = if props.Width then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
		BackgroundColor3 = props.Color or CARD,
		BackgroundTransparency = if props.Color == CARD then 1 else 0,
		Text = props.Text,
		TextColor3 = props.TextColor or TEXT,
		TextSize = Style.Size.Body,
		Font = Enum.Font.BuilderSansMedium,
		Visible = if props.Visible == nil then true else props.Visible,
		LayoutOrder = props.Order or nextOrder(),
		Activated = props.Activated,
		corner(Style.Radius.M),
		Hint.On(props.Hint or ""),
		if props.Color == CARD then stroke() else nil,
		if props.Width then nil else padding(Style.Space.M, 0),
	})
end

--[[
	@param text () -> string
	@param width number
	@param commit (text: string) -> ()
	@return TextBox -- shows `text`, and calls `commit` with what was typed when focus leaves
]]
local function field(
	text: () -> string,
	width: number,
	commit: (string) -> (),
	placeholder: string?,
	hint: string?
): any
	return create("TextBox")({
		Size = UDim2.fromOffset(width, Style.Height.Inline),
		BackgroundColor3 = FIELD,
		Text = text,
		PlaceholderText = placeholder or "",
		PlaceholderColor3 = MUTED,
		TextColor3 = TEXT,
		TextSize = Style.Size.Body,
		Font = Enum.Font.BuilderSans,
		ClearTextOnFocus = false,
		ClipsDescendants = true,
		LayoutOrder = nextOrder(),
		Hint.On(hint or ""),
		corner(Style.Radius.S),
		stroke(Style.InputStroke),
		vide.action(function(box: Instance)
			local input = box :: TextBox

			input.FocusLost:Connect(function()
				commit(input.Text)
				input.Text = text()
			end)
		end),
	})
end

--[[
	@param children { any }
	@return Frame -- a horizontal strip of controls
]]
local function strip(children: { any }): any
	table.insert(children, list(Style.Space.M, true))

	return create("Frame")({
		Size = UDim2.new(1, 0, 0, Style.Height.Inline),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		table.unpack(children),
	})
end

--[[
	@param text string
	@param query string
	@return boolean -- whether `text` holds `query`, ignoring case; an empty query matches all
]]
local function found(text: string, query: string): boolean
	return query == "" or string.find(string.lower(text), string.lower(query), 1, true) ~= nil
end

--[[
	@param icon string -- an Icons name
	@param x number | () -> number -- distance from the right edge
	@param visible any -- boolean or a source of one
	@param activated () -> ()
	@param hint (string | () -> string)? -- shown on hover
	@param iconColor any? -- Color3 or a source of one; the text colour when nil
	@return TextButton -- a clear square button on the right of a row, filled on hover; Delete asks for a second click
]]
local function rowButton(
	icon: string,
	x: number | () -> number,
	visible: any,
	activated: () -> (),
	hint: any?,
	iconColor: any?
): any
	local armed = vide.source(false)
	local hovered = vide.source(false)
	local confirm = icon == "Delete"

	return create("TextButton")({
		Size = UDim2.fromOffset(BUTTON, BUTTON),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = function()
			return UDim2.new(1, -(if type(x) == "function" then x() else x), 0.5, 0)
		end,
		BackgroundColor3 = function()
			return if armed() then DANGER else Style.InputStroke
		end,
		BackgroundTransparency = function()
			return if armed() or hovered() then 0 else 1
		end,
		AutoButtonColor = false,
		Text = "",
		Visible = visible,
		MouseEnter = function()
			hovered(true)
		end,
		MouseLeave = function()
			hovered(false)
		end,
		Activated = function()
			if not confirm or armed() then
				armed(false)
				activated()
			else
				armed(true)
				task.delay(3, armed, false)
			end
		end,
		corner(Style.Radius.M),
		Hint.On(hint or (if confirm then "Delete (click twice)" else icon)),
		Icon(icon, {
			Size = UDim2.fromOffset(16, 16),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ImageColor3 = iconColor or TEXT,
		}),
	})
end

--[[
	@param color () -> Color3
	@param icon () -> string? -- an image asset id
	@return Frame -- the swatch at the left of a list row, centred: the tint, with the icon over it
]]
local function preview(color: () -> Color3, icon: () -> string?): any
	return create("Frame")({
		Size = UDim2.fromOffset(SWATCH, SWATCH),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, Style.Space.M, 0.5, 0),
		BackgroundColor3 = color,
		corner(Style.Radius.S),
		create("ImageLabel")({
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = function()
				local id = icon()

				return if id then Rules.IconUri(id) else ""
			end,
		}),
	})
end

--[[
	@param query vide.Source<string>
	@return TextBox -- writes what is typed into `query`
]]
local function searchBox(query: any, placeholder: string?): any
	return create("TextBox")({
		Size = UDim2.new(1, 0, 0, Style.Height.Inline),
		BackgroundColor3 = FIELD,
		Text = "",
		PlaceholderText = placeholder or "Search...",
		PlaceholderColor3 = MUTED,
		TextColor3 = TEXT,
		TextSize = Style.Size.Body,
		Font = Enum.Font.BuilderSans,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		LayoutOrder = nextOrder(),
		corner(Style.Radius.S),
		stroke(Style.InputStroke),
		create("UIPadding")({ PaddingLeft = UDim.new(0, 26), PaddingRight = UDim.new(0, Style.Space.M) }),
		Icon("Search", {
			Size = UDim2.fromOffset(16, 16),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, -21, 0.5, 0),
			ImageColor3 = MUTED,
		}),
		vide.action(function(box: Instance)
			local input = box :: TextBox

			input:GetPropertyChangedSignal("Text"):Connect(function()
				query(input.Text)
			end)
		end),
	})
end

--[[
	@param text string -- names split by commas
	@return { string } -- the names, trimmed, without empty ones
]]
local function split(text: string): { string }
	local names = {}

	for name in string.gmatch(text, "[^,]+") do
		local trimmed = string.gsub(name, "^%s*(.-)%s*$", "%1")

		if trimmed ~= "" then
			table.insert(names, trimmed)
		end
	end

	return names
end

--[[
	@param text string
	@return string -- `text` safe to show in a RichText label
]]
local function escape(text: string): string
	return (string.gsub(text, "[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" }))
end

--[[
	@param text string -- a rule's text, names split by commas
	@param rich boolean? -- RichText, with the "+N" part in SUBTLE
	@return string -- the first three names and how many more, so a long list fits one line
]]
local function summary(text: string, rich: boolean?): string
	local names = split(text)

	if #names == 0 then
		return "New rule"
	end

	local shown = table.concat(names, ", ", 1, math.min(#names, 3))

	if #names <= 3 then
		return if rich then escape(shown) else shown
	end

	return if rich
		then `{escape(shown)} <font color="#{SUBTLE:ToHex()}">+{#names - 3}</font>`
		else `{shown} +{#names - 3}`
end

--[[
	@param text string
	@return TextLabel -- an editor row's label, in a 48 px column
]]
local function fieldLabel(text: string): any
	return create("TextLabel")({
		Size = UDim2.fromOffset(48, Style.Height.Inline),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = SUBTLE,
		TextSize = Style.Size.Body,
		Font = Enum.Font.BuilderSansMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = nextOrder(),
	})
end

--[[
	@param rule () -> Rules.Rule
	@param change (patch: { [string]: any }) -> ()
	@return Frame -- one chip per name with a remove button, and a box to add more
]]
local function nameList(rule: () -> any, change: (patch: { [string]: any }) -> ()): any
	local function names(): { string }
		return split(rule().Text)
	end

	local function set(updated: { string })
		change({ Text = table.concat(updated, ", ") })
	end

	return create("Frame")({
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = FIELD,
		LayoutOrder = nextOrder(),
		corner(Style.Radius.S),
		stroke(Style.InputStroke),
		list(0),
		Hint.On("Folder and model names this rule matches"),
		create("Frame")({
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 2,
			padding(Style.Space.M, Style.Space.M),
			create("UIListLayout")({
				Padding = UDim.new(0, Style.Space.S),
				FillDirection = Enum.FillDirection.Horizontal,
				Wraps = true,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			vide.indexes(names, function(name: () -> string, index: number)
				return create("Frame")({
					Size = UDim2.fromOffset(0, Style.Height.Inline),
					AutomaticSize = Enum.AutomaticSize.X,
					BackgroundColor3 = HEADER,
					LayoutOrder = index,
					corner(Style.Height.Inline / 2),
					create("UIPadding")({
						PaddingLeft = UDim.new(0, Style.Space.M),
						PaddingRight = UDim.new(0, Style.Space.S),
					}),
					list(Style.Space.M, true),
					create("TextLabel")({
						Size = UDim2.fromScale(0, 1),
						AutomaticSize = Enum.AutomaticSize.X,
						BackgroundTransparency = 1,
						Text = name,
						TextColor3 = TEXT,
						TextSize = Style.Size.Body,
						Font = Enum.Font.BuilderSans,
						LayoutOrder = 1,
					}),
					create("TextButton")({
						Size = UDim2.fromOffset(20, 20),
						BackgroundTransparency = 1,
						Text = "",
						LayoutOrder = 2,
						Activated = function()
							local kept = names()
							table.remove(kept, index)
							set(kept)
						end,
						Hint.On("Remove"),
						Icon("Close", {
							Size = UDim2.fromOffset(14, 14),
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							ImageColor3 = MUTED,
						}),
					}),
				})
			end),
			create("TextBox")({
				Size = UDim2.fromOffset(120, Style.Height.Inline),
				BackgroundTransparency = 1,
				Text = "",
				PlaceholderText = "+ add name",
				PlaceholderColor3 = SUBTLE,
				TextColor3 = TEXT,
				TextSize = Style.Size.Body,
				Font = Enum.Font.BuilderSans,
				TextXAlignment = Enum.TextXAlignment.Left,
				ClearTextOnFocus = false,
				LayoutOrder = 100000,
				vide.action(function(box: Instance)
					local input = box :: TextBox

					-- a rule with no names yet is a new one: start typing its first name
					if vide.untrack(rule).Text == "" then
						task.defer(function()
							if input.Parent then
								input:CaptureFocus()
							end
						end)
					end

					input.FocusLost:Connect(function()
						local added = split(input.Text)

						if #added > 0 then
							local all = names()
							table.move(added, 1, #added, #all + 1, all)
							set(all)
						end

						input.Text = ""
					end)
				end),
			}),
		}),
	})
end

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

			-- once layout and the canvas have settled (10 frames at most), scroll just enough to show the cell
			task.spawn(function()
				for _ = 1, 10 do
					RunService.Heartbeat:Wait()

					local scroller = cell:FindFirstAncestorWhichIsA("ScrollingFrame")

					if not scroller or cell.AbsolutePosition == Vector2.zero then
						continue
					end

					local top = cell.AbsolutePosition.Y - scroller.AbsolutePosition.Y
					local bottom = top + cell.AbsoluteSize.Y + Style.Space.L - scroller.AbsoluteWindowSize.Y

					if scroller.AbsoluteCanvasSize.Y < scroller.CanvasPosition.Y + top + cell.AbsoluteSize.Y then
						continue
					end

					if bottom > 0 then
						-- never past the open rule's header row: the rule list's rows sit two levels under the scroller
						local row: Instance = cell

						while row.Parent and row.Parent.Parent ~= scroller do
							row = row.Parent :: Instance
						end

						local rowTop = if row:IsA("GuiObject")
							then row.AbsolutePosition.Y - scroller.AbsolutePosition.Y
							else bottom

						scroller.CanvasPosition += Vector2.new(0, math.min(bottom, math.max(rowTop, 0)))
					elseif top < 0 then
						scroller.CanvasPosition += Vector2.new(0, top - Style.Space.M)
					end

					return
				end
			end)
		end)
	)

	return create("TextButton")(props)
end

--[[
	@param current () -> string? -- the icon the rule has now, outlined in the grid
	@param pick (icon: string?) -> () -- called with the picked icon, or nil for "no icon"
	@return Frame -- a searchable grid of the built-in icons
]]
local function iconGrid(current: () -> string?, pick: (string?) -> ()): any
	local query = vide.source("")
	local cells: { any } = {}

	table.insert(
		cells,
		gridCell(function()
			return current() == nil
		end, {
			LayoutOrder = 0,
			Activated = function()
				pick(nil)
			end,
			Hint.On("No icon"),
			Icon("Close", {
				Size = UDim2.fromOffset(20, 20),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				ImageColor3 = MUTED,
			}),
		})
	)

	for position, entry in themeIcons() do
		table.insert(
			cells,
			gridCell(function()
				return current() == entry.Icon
			end, {
				LayoutOrder = position,
				Visible = function()
					return found(entry.Text, query())
						or Rules.Match(query(), { { Text = entry.Text, Mode = "Words" } }) ~= nil
				end,
				Activated = function()
					pick(entry.Icon)
				end,
				Hint.On(summary(entry.Text)),
				create("ImageLabel")({
					Size = UDim2.fromOffset(20, 20),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					BackgroundTransparency = 1,
					Image = Rules.IconUri(entry.Icon),
				}),
			})
		)
	end

	table.insert(
		cells,
		create("UIGridLayout")({
			CellSize = UDim2.fromOffset(Style.Height.Action, Style.Height.Action),
			CellPadding = UDim2.fromOffset(Style.Space.M, Style.Space.M),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		})
	)

	return create("Frame")({
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = FIELD,
		LayoutOrder = nextOrder(),
		corner(Style.Radius.S),
		stroke(),
		padding(Style.Space.M, Style.Space.M),
		list(Style.Space.M),
		searchBox(query, "Search icons or paste an image id"),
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
			Visible = function()
				local id = Rules.CleanIcon(query())

				return id ~= nil and (#id >= 5 or string.sub(id, 1, 11) == "rbxasset://")
			end,
			Activated = function()
				pick(Rules.CleanIcon(query()))
			end,
			corner(Style.Radius.M),
			stroke(ACCENT),
		}),
		create("Frame")({
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			table.unpack(cells),
		}),
	})
end

--[=[
	@interface RuleEditor
	@within Panel
	.Rules () -> { Rules.Rule } -- read inside vide
	.Editable () -> boolean
	.Set ({ Rules.Rule }) -> () -- replaces the whole list
	.Locked (() -> ())? -- called when a read-only rule is clicked
]=]
type RuleEditor = {
	Rules: () -> { Rules.Rule },
	Editable: () -> boolean,
	Set: ({ Rules.Rule }) -> (),
	Locked: (() -> ())?,
}

--[[
	@param editor RuleEditor
	@param rule () -> Rules.Rule
	@param index number
	@param openKey vide.Source<number> -- the key of the one rule whose editor is open, 0 for none
	@param key number -- this row's key in the list
	@return Frame -- one rule: preview, text and mode, gear and delete; the gear opens its editor
]]
local function ruleRow(editor: RuleEditor, rule: () -> Rules.Rule, index: number, openKey: any, key: number): any
	local hovered = vide.source(false)

	local function open(): boolean
		return openKey() == key and editor.Editable()
	end
	local picking = vide.source(false)
	local pickingIcon = vide.source(false)
	local tagWidth = vide.source(0)

	--[[ @return boolean -- whether the move and delete buttons show ]]
	local function buttonsShown(): boolean
		return editor.Editable() and (hovered() or open())
	end

	local buttonSlots = {
		buttonsShown,
		function()
			return buttonsShown() and index < #editor.Rules()
		end,
		function()
			return buttonsShown() and index > 1
		end,
	}

	--[[ Edits one field of this rule, when the list can be edited. ]]
	local function change(patch: { [string]: any })
		if not editor.Editable() then
			return
		end

		local updated = table.clone(rule() :: any)

		for name, value in patch do
			updated[name] = if value == false then nil else value -- false clears a field
		end

		editor.Set(Lists.Replace(editor.Rules(), index, updated))
	end

	--[[ Moves this rule, or removes it when `step` is 0. ]]
	local function shift(step: number)
		if not editor.Editable() then
			return
		end

		local rules = editor.Rules()
		local target = index + step

		if step == 0 then
			openKey(0)
			editor.Set(Lists.Remove(rules, index))
		elseif target >= 1 and target <= #rules then
			if open() then
				openKey(key + step) -- the editor moves with its rule
			end

			editor.Set(Lists.Move(rules, index, step))
		end
	end

	local function swatch(): Color3
		local r, g, b = Hex.ToRgb(rule().Hex or "2A2C32")

		return Color3.fromRGB(r, g, b)
	end

	--[[ @return string -- the mode and case, only when they differ from the defaults ]]
	local function detail(): string
		local parts = {}

		if open() then
			return "" -- the open editor shows these itself
		end

		if rule().Mode ~= "Words" then
			table.insert(parts, MODE_NAMES[rule().Mode] or rule().Mode)
		end

		if rule().CaseSensitive then
			table.insert(parts, "Match case")
		end

		return table.concat(parts, " · ")
	end

	return create("Frame")({
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = function()
			return if open() then HEADER else CARD
		end,
		BackgroundTransparency = function()
			return if open() or hovered() then 0 else 1
		end,
		MouseEnter = function()
			hovered(true)
		end,
		MouseLeave = function()
			hovered(false)
		end,
		corner(Style.Radius.M),
		create("UIStroke")({
			Color = ACCENT,
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Enabled = open,
		}),
		list(Style.Space.S),
		create("TextButton")({
			Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = 1,
			Activated = function()
				if editor.Editable() then
					openKey(if open() then 0 else key)
				elseif editor.Locked then
					editor.Locked()
				end
			end,
			Hint.On(function()
				return if open() then "Click to close" else ""
			end),
			preview(swatch, function()
				return rule().Icon
			end),
			divider(function()
				return not open()
			end),
			create("TextLabel")({
				Size = function()
					local reserve = if buttonsShown()
						then packedX(buttonSlots, 4)
						elseif detail() ~= "" then tagWidth() + Style.Space.M * 2
						else Style.Space.M

					return UDim2.new(1, -(TEXT_X + reserve), 0, ROW_HEIGHT)
				end,
				Position = UDim2.fromOffset(TEXT_X, 0),
				BackgroundTransparency = 1,
				RichText = true,
				Text = function()
					return summary(rule().Text, true)
				end,
				Hint.On(function()
					return rule().Text
				end),
				TextColor3 = TEXT,
				TextSize = Style.Size.Row,
				Font = Enum.Font.BuilderSansBold,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}),
			create("TextLabel")({
				Size = UDim2.fromOffset(0, ROW_HEIGHT),
				AutomaticSize = Enum.AutomaticSize.X,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -Style.Space.M, 0, 0),
				BackgroundTransparency = 1,
				Visible = function()
					return not buttonsShown()
				end,
				Text = detail,
				TextColor3 = SUBTLE,
				TextSize = Style.Size.Caption,
				Font = Enum.Font.BuilderSans,
				TextXAlignment = Enum.TextXAlignment.Right,
				vide.action(function(instance: Instance)
					local tag = instance :: GuiObject

					tag:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
						tagWidth(tag.AbsoluteSize.X)
					end)
					tagWidth(tag.AbsoluteSize.X)
				end),
			}),
			rowButton("Delete", BUTTON_INSET, buttonSlots[1], function()
				shift(0)
			end),
			rowButton(
				"ArrowDown",
				function()
					return packedX(buttonSlots, 2)
				end,
				buttonSlots[2],
				function()
					shift(1)
				end,
				"Move down"
			),
			rowButton(
				"ArrowUp",
				function()
					return packedX(buttonSlots, 3)
				end,
				buttonSlots[3],
				function()
					shift(-1)
				end,
				"Move up: higher rules win"
			),
		}),
		vide.show(function()
			return open() and editor.Editable()
		end, function()
			return create("Frame")({
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				LayoutOrder = 2,
				padding(Style.Space.M, Style.Space.M),
				list(Style.Space.M),
				strip({
					fieldLabel("Icon"),
					create("TextButton")({
						Size = UDim2.fromOffset(Style.Height.Inline, Style.Height.Inline),
						BackgroundColor3 = FIELD,
						Text = "",
						LayoutOrder = nextOrder(),
						Activated = function()
							pickingIcon(not pickingIcon())
						end,
						corner(Style.Radius.S),
						stroke(function()
							return if pickingIcon() then ACCENT else Style.InputStroke
						end),
						Hint.On(function()
							return if rule().Icon
								then "Change the icon"
								else "No icon: tint only. Click to pick one or paste an id"
						end),
						Icon("Add", {
							Size = UDim2.fromOffset(14, 14),
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							ImageColor3 = MUTED,
							ImageTransparency = 0.2,
							Visible = function()
								return rule().Icon == nil
							end,
						}),
						create("ImageLabel")({
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							Image = function()
								local icon = rule().Icon

								return if icon then Rules.IconUri(icon) else ""
							end,
						}),
					}),
				}),
				strip({
					fieldLabel("Colour"),
					create("TextButton")({
						Size = UDim2.fromOffset(Style.Height.Inline, Style.Height.Inline),
						BackgroundColor3 = swatch,
						Text = "",
						LayoutOrder = nextOrder(),
						Activated = function()
							picking(not picking())
						end,
						Hint.On("Pick a colour"),
						corner(Style.Radius.S),
						stroke(function()
							return if picking() then ACCENT else Style.InputStroke
						end),
					}),
					field(
						function()
							local hex = rule().Hex

							return if hex then "#" .. hex else "none"
						end,
						88,
						function(text)
							local hex = Hex.Parse(text)

							if hex then
								change({ Hex = hex })
							elseif string.match(text, "^%s*$") or string.lower(text) == "none" then
								change({ Hex = false })
							end
						end
					),
					button({
						Text = "Aa",
						Hint = "Match case",
						Width = Style.Height.Inline,
						Color = CARD,
						TextColor = function()
							return if rule().CaseSensitive then ACCENT else MUTED
						end,
						Activated = function()
							change({ CaseSensitive = if rule().CaseSensitive then false else true })
						end,
					}),
				}),
				Controls.Dropdown({
					Label = "Match",
					LabelWidth = 48,
					Hint = "How names match: whole words, part of the name, start, end or the exact name",
					Value = function(mode: string?): string?
						if mode then
							change({ Mode = mode })

							return nil
						end

						return rule().Mode
					end,
					Options = Library.Modes,
					Names = MODE_NAMES,
					Order = nextOrder(),
				}),
				nameList(rule, change),
				vide.show(pickingIcon, function()
					return iconGrid(function()
						return rule().Icon
					end, function(icon: string?)
						change({ Icon = icon or false })
						pickingIcon(false)
					end)
				end),
				vide.show(picking, function()
					return ColorWheel(function()
						return rule().Hex or "FFFFFF"
					end, function(hex)
						change({ Hex = hex })
					end, nextOrder())
				end),
			})
		end),
	})
end

--[[
	@param editors { RuleEditor } -- shown one after another in one list, such as yours then the theme's
	@param openKey vide.Source<number> -- the key of the open rule; a key is editor * KEY_SPAN + index
	@param quiet () -> boolean -- true hides "No rules yet", for a theme that has no rules by design
	@return { any } -- a search box and the rules; only the rows on screen are built
]]
local function ruleList(editors: { RuleEditor }, openKey: any, quiet: () -> boolean): { any }
	local query = vide.source("")
	local openExtra = vide.source(0)
	local viewTop = vide.source(0)
	local viewHeight = vide.source(600)

	--[[ @return { number } -- the keys of the rules that match the search, in order ]]
	local function matching(): { number }
		local out = {}

		for at, editor in editors do
			for index, rule in editor.Rules() do
				-- a search finds rules by their names, or the rule that would win for a folder name
				if found(rule.Text, query()) or Rules.Match(query(), { rule }) then
					table.insert(out, at * KEY_SPAN + index)
				end
			end
		end

		return out
	end

	--[[ @return { [number]: number } -- each matching rule's slot in the list, from 0 ]]
	local function slots(): { [number]: number }
		local out = {}

		for slot, key in matching() do
			out[key] = slot - 1
		end

		return out
	end

	--[[ @return number? -- the slot of the open rule, or nil when it is closed or filtered out ]]
	local function openSlot(): number?
		return slots()[openKey()]
	end

	--[[ @return number -- the top of a slot, counting the open editor's height above it ]]
	local function top(slot: number): number
		local at = openSlot()

		return slot * ROW_HEIGHT + if at and slot > at then openExtra() else 0
	end

	--[[ @return { number } -- the rules on screen plus a few each side; only these are built ]]
	local function shown(): { number }
		local hits = matching()
		local at = openSlot()
		local function slotAt(y: number): number
			if at and y > top(at) + ROW_HEIGHT then
				if y <= top(at) + ROW_HEIGHT + openExtra() then
					return at -- inside the open rule's editor
				end

				y -= openExtra()
			end

			return math.floor(y / ROW_HEIGHT)
		end
		local first = math.max(slotAt(viewTop()) - ROW_PADDING, 0)
		local last = math.min(slotAt(viewTop() + viewHeight()) + ROW_PADDING, #hits - 1)

		return table.move(hits, first + 1, last + 1, 1, {})
	end

	--[[ @return number -- how many rules there are, searched or not ]]
	local function total(): number
		local count = 0

		for _, editor in editors do
			count += #editor.Rules()
		end

		return count
	end

	return {
		create("Frame")({
			Size = UDim2.new(1, 0, 0, Style.Height.Inline),
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			Visible = function()
				return total() > SEARCH_AFTER
			end,
			create("UIListLayout")({}),
			create("UIPadding")({
				PaddingLeft = UDim.new(0, Style.Space.M),
				PaddingRight = UDim.new(0, Style.Space.M),
			}),
			Hint.On("Search names, or type a folder name to find its rule"),
			searchBox(query, "Search or type a folder name"),
		}),
		label("No rules yet", MUTED, function()
			return #matching() == 0 and not quiet()
		end),
		create("Frame")({
			Size = function()
				local count = #matching()

				-- room under the last rule so the toast never covers it
				return UDim2.new(1, 0, 0, if count == 0 then 0 else top(count) + TOAST_CLEARANCE)
			end,
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			vide.action(function(instance: Instance)
				local container = instance :: GuiObject

				task.defer(function()
					local scroller = container:FindFirstAncestorWhichIsA("ScrollingFrame")

					if not scroller then
						return
					end

					local function measure()
						viewTop(scroller.AbsolutePosition.Y - container.AbsolutePosition.Y)
						viewHeight(scroller.AbsoluteSize.Y)
					end

					container:GetPropertyChangedSignal("AbsolutePosition"):Connect(measure)
					scroller:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
					measure()
				end)
			end),
			vide.values(shown, function(key: number)
				local editor = editors[key // KEY_SPAN]
				local index = key % KEY_SPAN

				return create("Frame")({
					Size = UDim2.fromScale(1, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					Position = function()
						local slot = slots()[key]

						return UDim2.fromOffset(0, if slot then top(slot) else 0)
					end,
					vide.action(function(instance: Instance)
						local holder = instance :: GuiObject

						holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
							if vide.untrack(openKey) == key then
								openExtra(holder.AbsoluteSize.Y - ROW_HEIGHT)
							end
						end)
					end),
					ruleRow(editor, function()
						return editor.Rules()[index] or EMPTY_RULE
					end, index, openKey, key),
				})
			end),
		}),
	}
end

--[=[
	Builds the panel and mounts it into the widget.

	@param store Store.Store
	@param tint FolderTint.FolderTint -- for the Apply button
	@param place PlaceConfig.PlaceConfig -- to share custom themes with the place
	@param widget DockWidgetPluginGui
	@return () -> () -- unmounts it
]=]
local function Panel(
	store: Store.Store,
	tint: FolderTint.FolderTint,
	place: PlaceConfig.PlaceConfig,
	widget: DockWidgetPluginGui
): () -> ()
	local settingsOpen = vide.source(false)
	local changed = vide.source(false)
	local openKey = vide.source(0)
	local toast = vide.source("")
	local scroller: ScrollingFrame? = nil

	--[[ @return Library.Library -- the current values, read reactively ]]
	local function current(): Library.Library
		return { Active = store.Active(), Custom = store.Custom(), Place = store.Place(), Me = store.Me }
	end

	--[[ @return string -- a theme's name as shown: "None" for Default, place themes without " (place)" ]]
	local function displayName(name: string): string
		return SHOWN_NAMES[name] or (string.gsub(name, " %(place%)$", ""))
	end

	--[[ @return Themes.Theme?, boolean -- the picked theme, and whether it is read-only ]]
	local function activeTheme(): (Themes.Theme?, boolean)
		return Library.Find(current(), store.Active())
	end

	--[[ @return boolean -- whether the picked theme is a custom one, so its rules can be edited ]]
	local function customOn(): boolean
		local theme, readOnly = activeTheme()

		return theme ~= nil and not readOnly
	end

	--[[ @return boolean -- whether "None" (the Default theme) is picked; it has no rules to show ]]
	local function noneOn(): boolean
		return store.Active() == "Default"
	end

	local function names(): { string }
		return Library.Names(current())
	end

	local renamedAt = -math.huge

	--[[ Shows a short message at the bottom for at least 3 s; one right after a rename joins it. ]]
	local function say(text: string)
		local renamed = string.sub(text, 1, 11) == "Renamed to "

		if os.clock() - renamedAt < 1.5 then
			text = `{vide.untrack(toast)} · {text}`
		end

		renamedAt = if renamed then os.clock() else -math.huge
		toast(text)
		task.delay(3, function()
			if vide.untrack(toast) == text then
				toast("")
			end
		end)
	end

	--[[ Picks the theme the panel shows and Apply uses, with its rules closed and scrolled to the top. ]]
	local function pick(name: string)
		local frame = scroller

		if frame then
			frame.CanvasPosition = Vector2.zero
		end

		openKey(0)
		store.Active(name)
		Store.Save(store)
	end

	--[[ Copies the picked theme, or starts an empty one, as a custom theme and picks it. ]]
	local function makeCustom(copy: boolean)
		local theme = if copy then activeTheme() else nil
		local base = if theme then displayName(theme.Name) .. " copy" else "My theme"
		local name = Lists.UniqueName(names(), base)
		local rules = if theme then table.clone(theme.Rules) else {}

		store.Custom(Lists.Add(store.Custom(), { Name = name, Rules = rules }))
		pick(name)
	end

	--[[ @return { [string]: boolean } -- the names of the themes shared in the place, without " (place)" ]]
	local function shared(): { [string]: boolean }
		local out = {}

		for _, theme in store.Place() do
			if theme.Owner == store.Me then -- a teammate's theme of the same name is not yours
				out[(string.gsub(theme.Name, " %(place%)$", ""))] = true
			end
		end

		return out
	end

	--[[
		Writes the place's shared themes with `name` in or out; other shared themes stay as they are.
		@param name string -- one of the user's custom themes
		@param include boolean
	]]
	local function writeShared(name: string, include: boolean)
		local themes = {}

		for _, theme in store.Place() do
			local original = string.gsub(theme.Name, " %(place%)$", "")

			if original ~= name or theme.Owner ~= store.Me then -- only your own entry is replaced
				table.insert(themes, { Name = original, Rules = theme.Rules, Owner = theme.Owner })
			end
		end

		if include then
			for _, theme in store.Custom() do
				if theme.Name == name then
					table.insert(themes, { Name = theme.Name, Rules = theme.Rules, Owner = store.Me })
				end
			end
		end

		if #themes == 0 then
			place.Remove()
		else
			place.Save(themes)
		end
	end

	--[[
		Gives a custom theme a name no teammate shares in the place, renaming it first when needed, so
		the place never holds two themes of one name.
		@return string -- the theme's name, new or not
	]]
	local function claimName(name: string): string
		if not Library.PlaceTaken(current(), name) then
			return name
		end

		local taken = names()

		for _, theme in store.Place() do
			table.insert(taken, (string.gsub(theme.Name, " %(place%)$", "")))
		end

		local new = Lists.UniqueName(taken, name)
		local updated = {}

		for _, theme in store.Custom() do
			table.insert(updated, if theme.Name == name then { Name = new, Rules = theme.Rules } else theme)
		end

		store.Custom(updated)

		if store.Active() == name then
			store.Active(new)
		end

		Store.Save(store)
		say(`Renamed to "{new}": a teammate shares "{name}"`)

		return new
	end

	--[[ Shares one custom theme with the place, or stops sharing it. ]]
	local function toggleShare(name: string)
		local wasShared = shared()[name]

		if not wasShared then
			name = claimName(name)
		end

		writeShared(name, not wasShared)
		say(if wasShared then "No longer shared" else "Shared with this place")
	end

	--[[ Deletes the custom theme called `name`; the panel falls back to MaterialIcons. ]]
	local function deleteCustom(name: string)
		local kept = {}

		for _, theme in store.Custom() do
			if theme.Name ~= name then
				table.insert(kept, theme)
			end
		end

		if shared()[name] then
			writeShared(name, false)
		end

		if store.Applied() == name then
			store.Applied("") -- the theme is gone, so nothing names it as applied any more
			place.SetApplied("", 0)
		end

		store.Custom(kept)

		if store.Active() == name then
			pick(Themes.Builtin[1].Name)
		end

		Store.Save(store)
	end

	--[[ Applies the picked theme to the place and reports how many folders and models it styled. ]]
	local function apply()
		local name = store.Active()

		local _, readOnly = Library.Find(current(), name)

		if not readOnly and not shared()[name] then
			name = claimName(name)
			writeShared(name, true) -- teammates can only see and reapply what the place holds
		end

		store.Applied(name)
		changed(false)
		Store.Save(store)
		local picked = Library.Find(current(), name)

		place.SetApplied(
			(string.gsub(name, " %(place%)$", "")),
			if picked and picked.Owner then picked.Owner elseif readOnly then 0 else store.Me
		)
		say("Applying...")
		tint.Apply(function(styled)
			say(`Styled {styled} item{if styled == 1 then "" else "s"}`)
		end)
	end

	--[[ Renames a custom theme; the picked, applied and shared records follow the new name. ]]
	local function rename(old: string, typed: string)
		local new = string.gsub(typed, "^%s*(.-)%s*$", "%1")

		local taken = table.find(names(), new) ~= nil

		for _, shown in SHOWN_NAMES do
			taken = taken or string.lower(shown) == string.lower(new)
		end

		if new == "" or new == old or taken or Library.PlaceTaken(current(), new) or string.find(new, "%(place%)$") then
			return
		end

		local wasShared = shared()[old]

		if wasShared then
			writeShared(old, false)
		end

		local updated = {}

		for _, theme in store.Custom() do
			table.insert(updated, if theme.Name == old then { Name = new, Rules = theme.Rules } else theme)
		end

		store.Custom(updated)

		if store.Active() == old then
			store.Active(new)
		end

		if store.Applied() == old then
			store.Applied(new)
			place.SetApplied(new, store.Me)
		end

		Store.Save(store)

		if wasShared then
			writeShared(new, true)
		end
	end

	local themeEditor: RuleEditor = {
		Rules = function()
			local theme = activeTheme()

			return if theme then theme.Rules else {}
		end,
		Editable = customOn,
		Locked = function()
			say("Copy the theme to edit it")
		end,
		Set = function(rules)
			local active = store.Active()
			local updated = {}

			for _, theme in store.Custom() do
				table.insert(updated, if theme.Name == active then { Name = theme.Name, Rules = rules } else theme)
			end

			store.Custom(updated)
			Store.Save(store)

			if active == store.Applied() then
				changed(true)
			end

			if shared()[active] then
				writeShared(active, true) -- the place copy follows every edit
			end
		end,
	}

	--[[ Adds a rule at the top of the picked custom theme, where it wins, and opens its editor. ]]
	local function addRule()
		local rules = table.clone(themeEditor.Rules())

		if not (rules[1] and rules[1].Text == "") then -- an empty new rule on top is reused, not stacked
			table.insert(rules, 1, Library.NewRule())
			themeEditor.Set(rules)
		end

		openKey(KEY_SPAN + 1)

		local frame = scroller

		if frame then
			frame.CanvasPosition = Vector2.zero -- the new rule is first
		end
	end

	--[[
		@param name () -> string
		@param index number
		@param query () -> string
		@return TextButton -- one theme: click picks it; Apply, share, copy and delete sit on the right
	]]
	local function themeRow(name: () -> string, index: number, query: () -> string): any
		local hovered = vide.source(false)

		local function on(): boolean
			return store.Active() == name()
		end

		--[[ @return boolean -- whether the row's icon buttons show: on the picked or hovered row ]]
		local function active(): boolean
			return on() or hovered()
		end

		local function readOnly(): boolean
			local _, isReadOnly = Library.Find(current(), name())

			return isReadOnly
		end

		local function none(): boolean
			return name() == "Default"
		end

		local function applied(): boolean
			return store.Applied() == name()
		end

		--[[ @return Rules.Rule? -- the oldest rule, so the swatch stays put as new rules go on top ]]
		local function first(): Rules.Rule?
			local theme = Library.Find(current(), name())

			return if theme then theme.Rules[#theme.Rules] else nil
		end

		--[[ @return boolean -- whether Apply has nothing new to do: the place already has this theme as it is ]]
		local function quiet(): boolean
			return applied() and not changed()
		end

		--[[ @return boolean -- whether delete and share show: on the picked or hovered custom theme ]]
		local function editable(): boolean
			return active() and not readOnly()
		end

		--[[ @return boolean -- whether Copy shows: on the picked or hovered read-only theme ]]
		local function copyable(): boolean
			return active() and readOnly() and not none()
		end

		local buttonSlots = {
			function()
				return editable() or copyable()
			end,
			editable,
		}
		local applyHovered = vide.source(false)

		--[[ @return UDim2 -- a text line's width: the row less the swatch and only the buttons showing ]]
		local function textWidth(height: number): UDim2
			local reserve = packedX(buttonSlots, 3) + (if on() then APPLY_WIDTH + BUTTON_GAP else 0)

			return UDim2.new(1, -(TEXT_X + reserve), 0, height)
		end

		return create("TextButton")({
			Size = UDim2.new(1, 0, 0, 40),
			BackgroundColor3 = function()
				return if on() then Style.Selected else HEADER
			end,
			BackgroundTransparency = function()
				return if on() or hovered() then 0 else 1
			end,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = index,
			Visible = function()
				return found(name(), query())
			end,
			Activated = function()
				pick(name())
			end,
			MouseEnter = function()
				hovered(true)
			end,
			MouseLeave = function()
				hovered(false)
			end,
			create("Frame")({
				Size = UDim2.new(0, 2, 1, 0),
				BackgroundColor3 = ACCENT,
				BorderSizePixel = 0,
				Visible = on,
			}),
			divider(),
			Icon("Close", {
				Size = UDim2.fromOffset(SWATCH, SWATCH),
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, Style.Space.M, 0.5, 0),
				ImageColor3 = MUTED,
				ZIndex = 2,
				Visible = none,
			}),
			preview(function()
				local rule = first()
				local r, g, b = Hex.ToRgb(if rule and rule.Hex then rule.Hex else "2A2C32")

				return Color3.fromRGB(r, g, b)
			end, function()
				local rule = first()

				return if rule then rule.Icon else nil
			end),
			create("TextBox")({
				Size = function()
					return textWidth(20)
				end,
				Position = UDim2.fromOffset(TEXT_X, 2),
				BackgroundTransparency = 1,
				Visible = function()
					return on() and not readOnly()
				end,
				Text = name,
				TextColor3 = TEXT,
				TextSize = Style.Size.Row,
				Font = Enum.Font.BuilderSansBold,
				TextXAlignment = Enum.TextXAlignment.Left,
				ClearTextOnFocus = false,
				Hint.On("Click to rename"),
				vide.action(function(instance: Instance)
					local box = instance :: TextBox

					box.FocusLost:Connect(function()
						rename(vide.untrack(name), box.Text)
						box.Text = vide.untrack(name)
					end)
				end),
			}),
			create("TextLabel")({
				Size = function()
					return textWidth(20)
				end,
				Position = function()
					return UDim2.fromOffset(TEXT_X, if none() then 10 else 2)
				end,
				BackgroundTransparency = 1,
				Visible = function()
					return not (on() and not readOnly())
				end,
				Text = function()
					return displayName(name())
				end,
				TextColor3 = TEXT,
				TextSize = Style.Size.Row,
				Font = Enum.Font.BuilderSansBold,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Hint.On(function()
					return KIND_HINTS[name()]
						or (
							if Library.Kind(current(), name()) == "Place"
								then "Shared in this place (read-only)"
								else ""
						)
				end),
			}),
			create("TextLabel")({
				Size = function()
					return textWidth(16)
				end,
				Position = UDim2.fromOffset(TEXT_X, 21),
				TextTruncate = Enum.TextTruncate.AtEnd,
				BackgroundTransparency = 1,
				Visible = function()
					return not none()
				end,
				RichText = true,
				Text = function()
					local theme = Library.Find(current(), name())
					local count = if theme then #theme.Rules else 0
					local rules = `{count} rule{if count == 1 then "" else "s"}`

					local text = if applied()
						then `{rules}   <font color="#{ACCENT:ToHex()}"><b>● Applied</b></font>`
						else rules

					if Library.Kind(current(), name()) == "Place" then
						text ..= "   · From place"
					end

					return if shared()[name()] then `{text}   · Shared` else text
				end,
				TextColor3 = SUBTLE,
				TextSize = Style.Size.Caption,
				Font = Enum.Font.BuilderSans,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			rowButton("Delete", BUTTON_INSET, editable, function()
				deleteCustom(name())
			end, function()
				return if shared()[name()]
					then "Delete (click twice). Also stops sharing it"
					else "Delete (click twice)"
			end),
			rowButton(
				"Share",
				function()
					return packedX(buttonSlots, 2)
				end,
				editable,
				function()
					toggleShare(name())
				end,
				function()
					return if shared()[name()]
						then "Shared with this place (click to stop)"
						else "Share with this place"
				end,
				function()
					return if shared()[name()] then ACCENT else TEXT
				end
			),
			rowButton("Copy", BUTTON_INSET, copyable, function()
				pick(name())
				makeCustom(true)
			end, "Copy to edit"),
			create("TextButton")({
				Size = UDim2.fromOffset(APPLY_WIDTH, Style.Height.Inline),
				AnchorPoint = Vector2.new(1, 0.5),
				Position = function()
					return UDim2.new(1, -packedX(buttonSlots, 3), 0.5, 0)
				end,
				Visible = on,
				BackgroundColor3 = function()
					return if quiet() then CARD elseif applyHovered() then ACCENT else Style.AccentStrong
				end,
				AutoButtonColor = false,
				Text = function()
					return if applied() then "Reapply" else "Apply"
				end,
				TextColor3 = function()
					return if quiet() then ACCENT else Color3.new(1, 1, 1)
				end,
				MouseEnter = function()
					applyHovered(true)
				end,
				MouseLeave = function()
					applyHovered(false)
				end,
				TextSize = Style.Size.Body,
				Font = Enum.Font.BuilderSansBold,
				Activated = apply,
				Hint.On(function()
					return if applied() and changed()
						then "Changed: Reapply to update the place"
						else "Style every folder and model now, including ones added or renamed since the last Apply"
				end),
				corner(Style.Radius.M),
				create("UIStroke")({
					Color = ACCENT,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Enabled = quiet,
				}),
			}),
		})
	end

	--[[ @return { any } -- the theme list, with a search box once there are many themes ]]
	local function themeList(): { any }
		local query = vide.source("")

		return {
			create("Frame")({
				Size = UDim2.new(1, 0, 0, Style.Height.Inline),
				BackgroundTransparency = 1,
				LayoutOrder = nextOrder(),
				Visible = function()
					return #names() > SEARCH_AFTER
				end,
				create("UIListLayout")({}),
				searchBox(query),
			}),
			create("Frame")({
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = CARD,
				ClipsDescendants = true,
				LayoutOrder = nextOrder(),
				corner(Style.Radius.L),
				stroke(),
				list(0),
				create("Frame")({
					Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
					BackgroundTransparency = 1,
					LayoutOrder = 0,
					Visible = settingsOpen,
					divider(),
					create("Frame")({
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						padding(Style.Space.M, 0),
						Controls.Toggle({
							Label = "Style inside packages",
							Hint = "Off skips Wally Packages, _Index and Roblox packages",
							Value = store.Packages,
							Changed = function()
								Store.Save(store)
							end,
						}),
					}),
				}),
				vide.indexes(names, function(name: () -> string, index: number)
					return themeRow(name, index, query)
				end),
			}),
		}
	end

	--[[ @return Frame -- the top bar: title, new theme and settings ]]
	local function header(): any
		return create("Frame")({
			Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
			BackgroundColor3 = FIELD,
			BorderSizePixel = 0,
			padding(Style.Space.M, 0),
			divider(),
			titleLine({
				create("TextLabel")({
					Size = UDim2.new(1, -80, 1, 0),
					BackgroundTransparency = 1,
					Text = "Themes",
					TextColor3 = TEXT,
					TextSize = Style.Size.Title,
					Font = Enum.Font.BuilderSansBold,
					TextXAlignment = Enum.TextXAlignment.Left,
				}),
				rowButton("Add", BUTTON_INSET + BUTTON + BUTTON_GAP, true, function()
					makeCustom(false)
				end, "New empty theme (to build on one, Copy it instead)"),
				rowButton(
					"Settings",
					BUTTON_INSET,
					true,
					function()
						settingsOpen(not settingsOpen())
					end,
					"Settings",
					function()
						return if settingsOpen() then ACCENT else TEXT
					end
				),
			}),
		})
	end

	--[[ @return Frame -- the rules of the picked theme, named in the header, with a lock when read-only ]]
	local rootHeight = vide.source(600)
	local topContent = vide.source(0)
	local headHeight = vide.source(0)

	--[[ @return number -- the theme area's height: its content, capped so the rules always get room ]]
	local function topHeight(): number
		return math.min(topContent() + Style.Space.M * 2, math.max(rootHeight() * 0.42, 140))
	end

	--[[ @return number -- where the rules header starts: under the top bar and the themes ]]
	local function rulesTop(): number
		return HEADER_HEIGHT + topHeight()
	end

	--[[ @return number -- where the rules scroller starts: under the rules header ]]
	local function listTop(): number
		return rulesTop() + headHeight()
	end

	--[[
		@param target vide.Source<number>
		@return any -- a vide action that writes a UIListLayout's content height into `target`
	]]
	local function measured(target: any): any
		return vide.action(function(instance: Instance)
			local layout = instance :: UIListLayout

			local function update()
				target(layout.AbsoluteContentSize.Y)
			end

			layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(update)
			update()
		end)
	end

	--[[ @return Frame -- the rules header: whose rules, a lock when read-only, Add rule and search ]]
	local function rulesHeader(parts: { any }): any
		local addHovered = vide.source(false)

		return create("Frame")({
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = function()
				return UDim2.fromOffset(0, rulesTop())
			end,
			BackgroundTransparency = 1,
			padding(Style.Space.M, 0),
			create("UIListLayout")({
				Padding = UDim.new(0, Style.Space.M),
				SortOrder = Enum.SortOrder.LayoutOrder,
				measured(headHeight),
			}),
			create("Frame")({
				Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
				BackgroundTransparency = 1,
				LayoutOrder = 1,
				divider(),
				titleLine({
					create("TextLabel")({
						Size = UDim2.new(1, -24, 1, 0),
						BackgroundTransparency = 1,
						RichText = true,
						Text = function()
							local theme = activeTheme()

							return if theme
								then `Rules <font color="#{SUBTLE:ToHex()}">· {escape(displayName(theme.Name))}</font>`
								else "Rules"
						end,
						TextColor3 = TEXT,
						TextSize = Style.Size.Title,
						Font = Enum.Font.BuilderSansBold,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTruncate = Enum.TextTruncate.AtEnd,
					}),
					Icon("Lock", {
						Size = UDim2.fromOffset(16, 16),
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.fromScale(1, 0.5),
						ImageColor3 = MUTED,
						Visible = function()
							return not customOn() and not noneOn()
						end,
						Hint.On("Read-only. Copy the theme to edit it."),
					}),
				}),
			}),
			create("TextButton")({
				Size = UDim2.fromOffset(0, Style.Height.Inline),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = HEADER,
				BackgroundTransparency = function()
					return if addHovered() then 0 else 1
				end,
				AutoButtonColor = false,
				Text = "+ Add rule",
				TextColor3 = function()
					return if addHovered() then ACCENT else MUTED
				end,
				TextSize = Style.Size.Body,
				Font = Enum.Font.BuilderSansMedium,
				LayoutOrder = 2,
				Visible = customOn,
				Activated = addRule,
				MouseEnter = function()
					addHovered(true)
				end,
				MouseLeave = function()
					addHovered(false)
				end,
				Hint.On("New rules go first, so they win"),
				corner(Style.Radius.M),
				padding(Style.Space.M, 0),
			}),
			table.unpack(parts),
		})
	end

	local function ui(): any
		local listParts = ruleList({ themeEditor }, openKey, noneOn)
		local search = table.remove(listParts, 1)

		return create("Frame")({
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = BACKGROUND,
			BorderSizePixel = 0,
			vide.action(function(instance: Instance)
				local root = instance :: GuiObject

				local function update()
					rootHeight(root.AbsoluteSize.Y)
				end

				root:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
				update()
			end),
			header(),
			create("ScrollingFrame")({
				Size = function()
					return UDim2.new(1, 0, 0, topHeight())
				end,
				Position = UDim2.fromOffset(0, HEADER_HEIGHT),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				CanvasSize = UDim2.fromScale(0, 0),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				ScrollBarThickness = 4,
				ScrollBarImageColor3 = Style.ScrollBar,
				padding(Style.Space.M, Style.Space.M),
				create("UIListLayout")({
					Padding = UDim.new(0, Style.Space.S),
					SortOrder = Enum.SortOrder.LayoutOrder,
					measured(topContent),
				}),
				table.unpack(themeList()),
			}),
			rulesHeader({ search }),
			create("ScrollingFrame")({
				vide.action(function(instance: Instance)
					scroller = instance :: ScrollingFrame
				end),
				Size = function()
					return UDim2.new(1, 0, 1, -listTop())
				end,
				Position = function()
					return UDim2.fromOffset(0, listTop())
				end,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				CanvasSize = UDim2.fromScale(0, 0),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				ScrollBarThickness = 4,
				ScrollBarImageColor3 = Style.ScrollBar,
				create("UIPadding")({
					PaddingLeft = UDim.new(0, Style.Space.M),
					PaddingRight = UDim.new(0, Style.Space.M),
					PaddingTop = UDim.new(0, Style.Space.M),
					PaddingBottom = UDim.new(0, Style.Space.M),
				}),
				list(Style.Space.S),
				table.unpack(listParts),
			}),
			create("TextLabel")({
				Size = UDim2.new(1, -Style.Space.M * 2, 0, Style.Height.Inline),
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -Style.Space.M),
				Visible = function()
					return toast() ~= ""
				end,
				BackgroundColor3 = Style.Tooltip,
				Text = toast,
				TextColor3 = TEXT,
				TextSize = Style.Size.Body,
				Font = Enum.Font.BuilderSansMedium,
				ZIndex = 5,
				corner(Style.Radius.M),
				create("UIStroke")({ Color = Style.TooltipStroke }),
			}),
			Hint.Layer(),
		})
	end

	return vide.mount(ui, widget)
end

return Panel
