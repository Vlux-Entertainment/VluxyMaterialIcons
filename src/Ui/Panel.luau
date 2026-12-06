--!strict
--# selene: allow(mixed_table)

--[=[
	The dock widget's contents: a row of theme buttons, the rules of the theme that is on, and the
	user's own rules. Built-in themes show their rules read-only; "Duplicate to edit" copies one into
	a custom theme. A color is edited as RRGGBB text with a swatch beside it. Experimental.

	@class Panel
]=]

local Hex = require("../Pure/Hex")
local Library = require("../Pure/Library")
local Lists = require("../Pure/Lists")
local Rules = require("../Pure/Rules")
local Store = require("../State/Store")
local Themes = require("../Pure/Themes")
local vide = require("../Packages/vide")

local create = vide.create :: any

local BACKGROUND = Color3.fromRGB(28, 24, 38)
local CARD = Color3.fromRGB(42, 35, 58)
local FIELD = Color3.fromRGB(22, 18, 31)
local TEXT = Color3.fromRGB(235, 236, 240)
local MUTED = Color3.fromRGB(160, 150, 185)
local ACCENT = Color3.fromRGB(150, 90, 255)
local DANGER = Color3.fromRGB(235, 80, 80)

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
	@return TextLabel
]]
local function label(text: any, color: Color3?): any
	return create("TextLabel")({
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = color or TEXT,
		TextSize = 14,
		Font = Enum.Font.BuilderSansMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = nextOrder(),
	})
end

--[[
	@param props { [string]: any } -- Text, Color, Width, Visible and Activated, all optional but Activated
	@return TextButton
]]
local function button(props: { [string]: any }): any
	return create("TextButton")({
		Size = UDim2.fromOffset(props.Width or 0, 24),
		AutomaticSize = if props.Width then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
		BackgroundColor3 = props.Color or CARD,
		Text = props.Text,
		TextColor3 = TEXT,
		TextSize = 13,
		Font = Enum.Font.BuilderSansMedium,
		Visible = if props.Visible == nil then true else props.Visible,
		LayoutOrder = props.Order or nextOrder(),
		Activated = props.Activated,
		corner(5),
		if props.Width then nil else padding(8, 0),
	})
end

--[[
	@param text () -> string
	@param width number
	@param commit (text: string) -> ()
	@return TextBox -- shows `text`, and calls `commit` with what was typed when focus leaves
]]
local function field(text: () -> string, width: number, commit: (string) -> ()): any
	return create("TextBox")({
		Size = UDim2.fromOffset(width, 24),
		BackgroundColor3 = FIELD,
		Text = text,
		TextColor3 = TEXT,
		TextSize = 13,
		Font = Enum.Font.BuilderSans,
		ClearTextOnFocus = false,
		LayoutOrder = nextOrder(),
		corner(5),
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
	table.insert(children, list(4, true))

	return create("Frame")({
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		table.unpack(children),
	})
end

--[=[
	@interface RuleEditor
	@within Panel
	.Rules () -> { Rules.Rule } -- read inside vide
	.Editable () -> boolean
	.Set ({ Rules.Rule }) -> () -- replaces the whole list
]=]
type RuleEditor = { Rules: () -> { Rules.Rule }, Editable: () -> boolean, Set: ({ Rules.Rule }) -> () }

--[[
	@param editor RuleEditor
	@param rule () -> Rules.Rule
	@param index number
	@return Frame -- three lines for one rule: color and mode, the text and its reorder buttons, the icon
]]
local function ruleRow(editor: RuleEditor, rule: () -> Rules.Rule, index: number): any
	--[[ Edits one field of this rule, when the list can be edited. ]]
	local function change(patch: { [string]: any })
		if not editor.Editable() then
			return
		end

		local updated = table.clone(rule() :: any)

		for key, value in patch do
			updated[key] = if value == false then nil else value -- false clears a field
		end

		editor.Set(Lists.Replace(editor.Rules(), index, updated))
	end

	--[[ Moves this rule, or removes it when `step` is 0. ]]
	local function shift(step: number)
		if not editor.Editable() then
			return
		end

		editor.Set(if step == 0 then Lists.Remove(editor.Rules(), index) else Lists.Move(editor.Rules(), index, step))
	end

	local function swatch(): Color3
		local r, g, b = Hex.ToRgb(rule().Hex)

		return Color3.fromRGB(r, g, b)
	end

	local function nextMode(): string
		local modes = Library.Modes
		local at = table.find(modes, rule().Mode) or 1

		return modes[at % #modes + 1]
	end

	return create("Frame")({
		Size = UDim2.new(1, 0, 0, 90),
		BackgroundColor3 = CARD,
		LayoutOrder = index,
		corner(6),
		padding(6, 5),
		list(4),
		strip({
			create("Frame")({
				Size = UDim2.fromOffset(24, 24),
				BackgroundColor3 = swatch,
				LayoutOrder = nextOrder(),
				corner(5),
			}),
			field(
				function()
					return rule().Hex
				end,
				70,
				function(text)
					local hex = Hex.Parse(text)

					if hex then
						change({ Hex = hex })
					end
				end
			),
			button({
				Text = function()
					return rule().Mode
				end,
				Width = 84,
				Color = FIELD,
				Activated = function()
					change({ Mode = nextMode() })
				end,
			}),
			button({
				Text = "Aa",
				Width = 28,
				Color = function()
					return if rule().CaseSensitive then ACCENT else FIELD
				end,
				Activated = function()
					change({ CaseSensitive = if rule().CaseSensitive then false else true })
				end,
			}),
		}),
		strip({
			field(
				function()
					return rule().Text
				end,
				150,
				function(text)
					change({ Text = text })
				end
			),
			button({
				Text = "▲",
				Width = 24,
				Color = FIELD,
				Activated = function()
					shift(-1)
				end,
			}),
			button({
				Text = "▼",
				Width = 24,
				Color = FIELD,
				Activated = function()
					shift(1)
				end,
			}),
			button({
				Text = "✕",
				Width = 24,
				Color = DANGER,
				Activated = function()
					shift(0)
				end,
			}),
		}),
		strip({
			create("TextLabel")({
				Size = UDim2.fromOffset(52, 24),
				BackgroundTransparency = 1,
				Text = "Icon id",
				TextColor3 = MUTED,
				TextSize = 14,
				Font = Enum.Font.BuilderSansMedium,
				LayoutOrder = nextOrder(),
			}),
			field(
				function()
					return rule().Icon or ""
				end,
				150,
				function(text)
					change({ Icon = string.match(text, "%d+") or false })
				end
			),
		}),
	})
end

--[[
	@param editor RuleEditor
	@return Frame -- the rules of one list, with an "Add rule" button while it can be edited
]]
local function ruleList(editor: RuleEditor): any
	return create("Frame")({
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		list(4),
		vide.indexes(editor.Rules, function(rule: () -> Rules.Rule, index: number)
			return ruleRow(editor, rule, index)
		end),
		button({
			Text = "Add rule",
			Color = ACCENT,
			Order = 100000,
			Visible = editor.Editable,
			Activated = function()
				editor.Set(Lists.Add(editor.Rules(), Library.NewRule()))
			end,
		}),
	})
end

--[=[
	Builds the panel and mounts it into the widget.

	@param store Store.Store
	@param widget DockWidgetPluginGui
	@return () -> () -- unmounts it
]=]
local function Panel(store: Store.Store, widget: DockWidgetPluginGui): () -> ()
	--[[ @return Library.Library -- the current values, read reactively ]]
	local function current(): Library.Library
		return { Active = store.Active(), Custom = store.Custom(), Mine = store.Mine() }
	end

	--[[ @return Themes.Theme?, boolean -- the theme that is on, and whether it is built in ]]
	local function activeTheme(): (Themes.Theme?, boolean)
		return Library.Find(current(), store.Active())
	end

	--[[ @return boolean -- whether a custom theme is on, so its rules can be edited ]]
	local function customOn(): boolean
		local theme, builtin = activeTheme()

		return theme ~= nil and not builtin
	end

	local function names(): { string }
		return Library.Names(current())
	end

	--[[ Turns the theme off when it is already on, otherwise on. ]]
	local function pick(name: string)
		store.Active(if store.Active() == name then "" else name)
		Store.Save(store)
	end

	--[[ Copies the theme that is on, or starts an empty one, as a custom theme and turns it on. ]]
	local function makeCustom(copy: boolean)
		local theme = if copy then activeTheme() else nil
		local name = Lists.UniqueName(names(), if theme then theme.Name .. " copy" else "My theme")
		local rules = if theme then table.clone(theme.Rules) else {}

		store.Custom(Lists.Add(store.Custom(), { Name = name, Rules = rules }))
		store.Active(name)
		Store.Save(store)
	end

	--[[ Deletes the custom theme that is on. ]]
	local function deleteCustom()
		local active = store.Active()
		local kept = {}

		for _, theme in store.Custom() do
			if theme.Name ~= active then
				table.insert(kept, theme)
			end
		end

		store.Custom(kept)
		store.Active("")
		Store.Save(store)
	end

	local themeEditor: RuleEditor = {
		Rules = function()
			local theme = activeTheme()

			return if theme then theme.Rules else {}
		end,
		Editable = customOn,
		Set = function(rules)
			local active = store.Active()
			local updated = {}

			for _, theme in store.Custom() do
				table.insert(updated, if theme.Name == active then { Name = theme.Name, Rules = rules } else theme)
			end

			store.Custom(updated)
			Store.Save(store)
		end,
	}

	local mineEditor: RuleEditor = {
		Rules = store.Mine,
		Editable = function()
			return true
		end,
		Set = function(rules)
			store.Mine(rules)
			Store.Save(store)
		end,
	}

	local function ui(): any
		return create("ScrollingFrame")({
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = BACKGROUND,
			BorderSizePixel = 0,
			CanvasSize = UDim2.fromScale(0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 6,
			padding(8, 8),
			list(6),

			label("Theme", MUTED),
			create("Frame")({
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				LayoutOrder = nextOrder(),
				create("UIListLayout")({
					Padding = UDim.new(0, 4),
					FillDirection = Enum.FillDirection.Horizontal,
					Wraps = true,
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				vide.indexes(names, function(name: () -> string, index: number)
					return button({
						Text = name,
						Order = index,
						Color = function()
							return if store.Active() == name() then ACCENT else CARD
						end,
						Activated = function()
							pick(name())
						end,
					})
				end),
				button({
					Text = "+ New theme",
					Color = FIELD,
					Order = 100000,
					Activated = function()
						makeCustom(false)
					end,
				}),
			}),

			label(function()
				local theme, builtin = activeTheme()

				if not theme then
					return "No theme is on"
				end

				return if builtin then `{theme.Name} (built in, read only)` else `{theme.Name} (custom)`
			end, MUTED),
			strip({
				button({
					Text = "Duplicate to edit",
					Order = 1,
					Visible = function()
						return activeTheme() ~= nil
					end,
					Activated = function()
						makeCustom(true)
					end,
				}),
				button({
					Text = "Delete theme",
					Color = DANGER,
					Order = 2,
					Visible = customOn,
					Activated = deleteCustom,
				}),
			}),
			ruleList(themeEditor),

			label("My rules (always above the theme)", MUTED),
			ruleList(mineEditor),
		})
	end

	return vide.mount(ui, widget)
end

return Panel
