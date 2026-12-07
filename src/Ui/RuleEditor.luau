--!strict
--# selene: allow(mixed_table)

--[=[
	One rule in a theme's list: its row (swatch, names, mode, move and delete) and, when open, its
	editor (icon, colour, match mode and the names it matches).

	@class RuleEditor
]=]

local ColorWheel = require("./ColorWheel")
local Controls = require("./Controls")
local Hex = require("../Pure/Hex")
local Hint = require("./Hint")
local Icon = require("./Icons")
local IconPicker = require("./IconPicker")
local Kit = require("./Kit")
local Library = require("../Pure/Library")
local Lists = require("../Pure/Lists")
local Rules = require("../Pure/Rules")
local Style = require("./Style")
local Text = require("../Pure/Text")
local vide = require("../Packages/vide")

local create = vide.create :: any

local CARD = Style.Card
local HEADER = Style.Header
local FIELD = Style.Field
local TEXT = Style.Text
local FAINT = Style.TextFaint
local DIM = Style.TextDim
local ACCENT = Style.Accent
local ROW_HEIGHT = Kit.RowHeight
local BUTTON_INSET = Style.ButtonInset
local TEXT_X = Kit.TextX
local MODE_NAMES = {
	Words = "Whole words",
	Contains = "Contains",
	StartsWith = "Starts with",
	EndsWith = "Ends with",
	Strict = "Exact name",
}

local corner = Kit.Corner
local stroke = Kit.Stroke
local divider = Kit.Divider
local padding = Kit.Padding
local list = Kit.List
local button = Kit.Button
local field = Kit.Field
local strip = Kit.Strip
local rowButton = Kit.RowButton
local preview = Kit.Preview
local packedX = Kit.PackedX
local fieldLabel = Kit.FieldLabel
local split = Text.Split
local summary = Text.Summary
local nextOrder = Kit.NextOrder

local RuleEditor = {}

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
				return Kit.Own(create("Frame")({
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
						Size = UDim2.fromOffset(Style.Icon.L, Style.Icon.L),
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
							Size = UDim2.fromOffset(Style.Icon.S, Style.Icon.S),
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							ImageColor3 = FAINT,
						}),
					}),
				}))
			end),
			create("TextBox")({
				Size = UDim2.fromOffset(Style.NameInputWidth, Style.Height.Inline),
				BackgroundTransparency = 1,
				Text = "",
				PlaceholderText = "+ add name",
				PlaceholderColor3 = DIM,
				TextColor3 = TEXT,
				TextSize = Style.Size.Body,
				Font = Enum.Font.BuilderSans,
				TextXAlignment = Enum.TextXAlignment.Left,
				ClearTextOnFocus = false,
				LayoutOrder = 100000,
				Kit.FocusStroke(true),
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

--[=[
	@interface RuleEditor
	@within RuleEditor
	.Rules () -> { Rules.Rule } -- read inside vide
	.Editable () -> boolean
	.Set ({ Rules.Rule }) -> () -- replaces the whole list
	.Locked (() -> ())? -- called when a read-only rule is clicked
]=]
export type RuleEditor = {
	Rules: () -> { Rules.Rule },
	Editable: () -> boolean,
	Set: ({ Rules.Rule }) -> (),
	Locked: (() -> ())?,
}

--[=[
	@within RuleEditor
	@param editor RuleEditor
	@param rule () -> Rules.Rule
	@param index number
	@param openKey vide.Source<number> -- the key of the one rule whose editor is open, 0 for none
	@param key number -- this row's key in the list
	@return Frame -- one rule: preview, text and mode, gear and delete; the gear opens its editor
]=]
local function ruleRow(editor: RuleEditor, rule: () -> Rules.Rule, index: number, openKey: any, key: number): any
	local hovered = vide.source(false)

	local function open(): boolean
		return openKey() == key and editor.Editable()
	end
	local picking = vide.source(false)
	local pickingIcon = vide.source(false)

	vide.effect(function()
		if not open() then
			-- a closed editor forgets its wheel and picker, so a rule that later takes this row starts clean
			picking(false)
			pickingIcon(false)
		end
	end)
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
			-- false clears a field
			updated[name] = if value == false then nil else value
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
				-- the editor moves with its rule
				openKey(key + step)
			end

			editor.Set(Lists.Move(rules, index, step))
		end
	end

	--[[ @return Color3? -- the rule's tint, or nil when it has none ]]
	local function swatch(): Color3?
		local hex = rule().Hex

		if not hex then
			return nil
		end

		local r, g, b = Hex.ToRgb(hex)

		return Color3.fromRGB(r, g, b)
	end

	--[[ @return string -- the mode and case, only when they differ from the defaults ]]
	local function detail(): string
		local parts = {}

		if open() then
			-- the open editor shows these itself
			return ""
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
		BackgroundColor3 = HEADER,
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
					return summary(rule().Text, Style.TextDim:ToHex())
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
				TextColor3 = DIM,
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
			return Kit.Own(create("Frame")({
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				LayoutOrder = 2,
				Kit.ScrollIntoView(),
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
							picking(false)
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
							Size = UDim2.fromOffset(Style.Icon.S, Style.Icon.S),
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							ImageColor3 = FAINT,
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
						BackgroundColor3 = function()
							return swatch() or FIELD
						end,
						BackgroundTransparency = function()
							return if swatch() then 0 else 1
						end,
						Text = "",
						LayoutOrder = nextOrder(),
						Activated = function()
							picking(not picking())
							pickingIcon(false)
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

							return if hex then "#" .. hex else "default"
						end,
						Style.HexWidth,
						function(text)
							local hex = Hex.Parse(text)

							if hex then
								change({ Hex = hex })
							elseif
								string.match(text, "^%s*$")
								or (string.lower(text) == "default" or string.lower(text) == "none")
							then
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
							return if rule().CaseSensitive then ACCENT else FAINT
						end,
						Activated = function()
							change({ CaseSensitive = if rule().CaseSensitive then false else true })
						end,
					}),
				}),
				Controls.Dropdown({
					Label = "Match",
					LabelWidth = Style.LabelWidth,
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
					return Kit.Own(IconPicker(function()
						return rule().Icon
					end, function(icon: string?)
						change({ Icon = icon or false })
						pickingIcon(false)
					end))
				end),
				vide.show(picking, function()
					return Kit.Own(ColorWheel(function()
						return rule().Hex or "FFFFFF"
					end, function(hex)
						change({ Hex = hex })
					end, nextOrder()))
				end),
			}))
		end),
	})
end

RuleEditor.Row = ruleRow

return RuleEditor
