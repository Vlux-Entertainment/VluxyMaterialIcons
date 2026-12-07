--!strict
--# selene: allow(mixed_table)

--[=[
	The theme list at the top of the panel: one row per theme, with Apply, share, copy and delete on
	the picked or hovered row and a search box once there are many.

	@class ThemeList
]=]

local Hex = require("../Pure/Hex")
local Hint = require("./Hint")
local Icon = require("./Icons")
local Kit = require("./Kit")
local Library = require("../Pure/Library")
local Rules = require("../Pure/Rules")
local Store = require("../State/Store")
local Style = require("./Style")
local Text = require("../Pure/Text")
local ThemeActions = require("../Services/ThemeActions")
local vide = require("../Packages/vide")

local create = vide.create :: any

local CARD = Style.Card
local HEADER = Style.Header
local TEXT = Style.Text
local FAINT = Style.TextFaint
local DIM = Style.TextDim
local ACCENT = Style.Accent
local BUTTON_GAP = Kit.ButtonGap
local BUTTON_INSET = Style.ButtonInset
local SWATCH = Style.Swatch
local TEXT_X = Kit.TextX
local SEARCH_AFTER = Kit.SearchAfter
local APPLY_WIDTH = Style.ApplyWidth
local KIND_HINTS = {
	MaterialIcons = "Material folder icons by name",
	StandardColored = "Colours only, no icons",
	StudioClasses = "Studio class icons by name",
	StudioGlyphs = "Studio tool glyphs by purpose",
	Default = "Removes the icons and tints this plugin set",
}

local corner = Kit.Corner
local stroke = Kit.Stroke
local divider = Kit.Divider
local list = Kit.List
local rowButton = Kit.RowButton
local preview = Kit.Preview
local packedX = Kit.PackedX
local found = Text.Found
local searchBox = Kit.SearchBox
local nextOrder = Kit.NextOrder
local displayName = Library.DisplayName

--[=[
	@within ThemeList
	@param store Store.Store
	@param actions ThemeActions.ThemeActions
	@param current () -> Library.Library -- the current values, read reactively
	@param shared () -> { [string]: boolean } -- the names of the user's themes shared in the place
	@return { any } -- the theme list, with a search box once there are many themes
]=]
local function ThemeList(
	store: Store.Store,
	actions: ThemeActions.ThemeActions,
	current: () -> Library.Library,
	shared: () -> { [string]: boolean }
): { any }
	local changed = actions.Changed
	local renameNext = vide.source("")

	local function names(): { string }
		return Library.Names(current())
	end

	--[[
		@param name () -> string
		@param index number
		@param query vide.Source<string>
		@return TextButton -- one theme: click picks it; Apply, share, copy and delete sit on the right
	]]
	local function themeRow(name: () -> string, index: number, query: vide.Source<string>): any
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

		local nameBox: TextBox? = nil
		local nameWidth = vide.source(0)
		local boxWidth = vide.source(0)
		local editing = vide.source(false)
		local penHovered = vide.source(false)

		--[[ Puts the cursor in the name box with the whole name selected. ]]
		local function focusName(box: TextBox)
			box:CaptureFocus()
			box.SelectionStart = 1
			box.CursorPosition = #box.Text + 1
		end

		return Kit.Own(create("TextButton")({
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
				actions.Pick(name())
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
				ImageColor3 = FAINT,
				ZIndex = 2,
				Visible = none,
			}),
			preview(function()
				local rule = first()

				if not (rule and rule.Hex) then
					return nil
				end

				local r, g, b = Hex.ToRgb(rule.Hex)

				return Color3.fromRGB(r, g, b)
			end, function()
				local rule = first()

				return if rule then rule.Icon else nil
			end),
			create("TextBox")({
				Size = function()
					-- the name stops before the rename pencil
					return textWidth(20) - UDim2.fromOffset(Style.Icon.S + Style.Space.S, 0)
				end,
				Position = UDim2.fromOffset(TEXT_X, 2),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Visible = function()
					return on() and not readOnly()
				end,
				create("UISizeConstraint")({ MinSize = Vector2.new(Style.Swatch * 2, 0) }),
				Text = name,
				TextColor3 = TEXT,
				TextSize = Style.Size.Row,
				Font = Enum.Font.BuilderSansBold,
				TextXAlignment = Enum.TextXAlignment.Left,
				ClearTextOnFocus = false,
				Hint.On("Click to rename"),
				Kit.FocusStroke(true),
				vide.action(function(instance: Instance)
					local box = instance :: TextBox

					nameBox = box
					nameWidth(box.TextBounds.X)
					boxWidth(box.AbsoluteSize.X)

					vide.effect(function()
						if renameNext() == name() then
							task.defer(function()
								renameNext("")
								focusName(box)
							end)
						end
					end)

					box:GetPropertyChangedSignal("TextBounds"):Connect(function()
						nameWidth(box.TextBounds.X)
					end)
					box:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
						boxWidth(box.AbsoluteSize.X)
					end)
					box.Focused:Connect(function()
						editing(true)
					end)
					box.FocusLost:Connect(function(_, input)
						editing(false)

						if input and input.KeyCode == Enum.KeyCode.Escape then
							box.Text = vide.untrack(name)

							return
						end

						actions.Rename(vide.untrack(name), box.Text)
						box.Text = vide.untrack(name)
					end)
				end),
			}),
			create("TextButton")({
				Size = UDim2.fromOffset(Style.Icon.S, Style.Icon.S),
				Position = function()
					local x = math.min(nameWidth() + Style.Space.S, boxWidth() + Style.Space.S)

					return UDim2.fromOffset(TEXT_X + x, 2 + (20 - Style.Icon.S) / 2)
				end,
				BackgroundTransparency = 1,
				Text = "",
				AutoButtonColor = false,
				ZIndex = 2,
				Visible = function()
					return on() and not readOnly() and not editing()
				end,
				Activated = function()
					local box = nameBox

					if box then
						focusName(box)
					end
				end,
				MouseEnter = function()
					penHovered(true)
				end,
				MouseLeave = function()
					penHovered(false)
				end,
				Hint.On("Rename"),
				Icon("Edit", {
					Size = UDim2.fromScale(1, 1),
					ImageColor3 = function()
						return if penHovered() then ACCENT else FAINT
					end,
				}),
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
				TextColor3 = DIM,
				TextSize = Style.Size.Caption,
				Font = Enum.Font.BuilderSans,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			rowButton("Delete", BUTTON_INSET, editable, function()
				actions.DeleteCustom(name())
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
					actions.ToggleShare(name())
				end,
				function()
					return if shared()[name()]
						then "Shared: edits reach your team as you make them. Click to stop"
						else "Share with this place"
				end,
				function()
					return if shared()[name()] then ACCENT else TEXT
				end
			),
			rowButton("Copy", BUTTON_INSET, copyable, function()
				actions.Pick(name())
				actions.MakeCustom(true)
				query("")
				renameNext(vide.untrack(store.Active))
			end, "Duplicate to edit"),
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
					return if none() then "Clear" elseif applied() then "Reapply" else "Apply"
				end,
				TextColor3 = function()
					return if quiet() then ACCENT else Style.White
				end,
				MouseEnter = function()
					applyHovered(true)
				end,
				MouseLeave = function()
					applyHovered(false)
				end,
				TextSize = Style.Size.Body,
				Font = Enum.Font.BuilderSansBold,
				Activated = actions.Apply,
				Hint.On(function()
					if none() then
						return "Clear all icons this plugin set. Ctrl+Z undoes it"
					elseif applied() and changed() then
						return "Changed: Reapply to update the place"
					end

					return "Style every folder and model by name. Ctrl+Z undoes it."
				end),
				corner(Style.Radius.M),
				create("UIStroke")({
					Color = ACCENT,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Enabled = quiet,
				}),
			}),
		}))
	end

	local query = vide.source("")

	return {
		create("Frame")({
			Size = UDim2.new(1, 0, 0, Style.Height.Inline),
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			Visible = function()
				return #names() > SEARCH_AFTER or query() ~= ""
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
			vide.indexes(names, function(name: () -> string, index: number)
				return themeRow(name, index, query)
			end),
		}),
		Kit.TextAction("+ New theme", function()
			actions.MakeCustom(false)
			query("")
			renameNext(vide.untrack(store.Active))
		end, nil, "An empty theme. To start from one you like, copy it instead"),
	}
end

return ThemeList
