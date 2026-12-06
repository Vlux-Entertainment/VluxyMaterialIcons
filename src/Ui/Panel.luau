--!strict
--# selene: allow(mixed_table)

--[=[
	The dock widget's contents: three tabs (Themes, Rules, Misc) over collapsible sections. Lists
	have a search box; each row shows a preview, and its gear opens the editor under it. Built-in
	themes are read-only; their Copy button makes an editable custom theme.

	@class Panel
]=]

local ColorWheel = require("./ColorWheel")
local Controls = require("./Controls")
local FolderTint = require("../Services/FolderTint")
local Hex = require("../Pure/Hex")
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

local BACKGROUND = Style.Background
local CARD = Style.Card
local HEADER = Style.Header
local FIELD = Style.Field
local STROKE = Style.Stroke
local TEXT = Style.Text
local MUTED = Style.Muted
local ACCENT = Style.Accent
local DANGER = Style.Danger
local ROW_HEIGHT = 40
local ROW_GAP = 4
local ROW_STEP = ROW_HEIGHT + ROW_GAP
local ROW_PADDING = 5
local TABS = { "Themes", "Settings" }
local BATCH_STOPS = { 100, 200, 400, 600, 800, 1000, 1500, 2000 }
local KEY_SPAN = 100000
local FOOTER = 44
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
	@param dim number -- how dark the bottom gets, 0 to 255
	@return UIGradient -- lightens the top of a surface so it reads as lit from above
]]
local function sheen(dim: number): any
	return create("UIGradient")({
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(dim, dim, dim)),
		Rotation = 90,
	})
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
		TextSize = 14,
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
		sheen(if props.Color == ACCENT then 190 else 225),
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
		ClipsDescendants = true,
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
	@param x number -- distance from the right edge
	@param color any -- Color3 or a source of one
	@param visible any -- boolean or a source of one
	@param activated () -> ()
	@return TextButton -- a square button on the right of a list row; Delete asks for a second click
]]
local function rowButton(icon: string, x: number, color: any, visible: any, activated: () -> ()): any
	local armed = vide.source(false)
	local confirm = icon == "Delete"

	return create("TextButton")({
		Size = UDim2.fromOffset(32, 32),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -x, 0.5, 0),
		BackgroundColor3 = function()
			return if armed() then DANGER elseif type(color) == "function" then color() else color
		end,
		Text = "",
		Visible = visible,
		Activated = function()
			if not confirm or armed() then
				armed(false)
				activated()
			else
				armed(true)
				task.delay(3, armed, false)
			end
		end,
		corner(4),
		Icon(icon, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ImageColor3 = TEXT,
		}),
	})
end

--[[
	@param color () -> Color3
	@param icon () -> string? -- an image asset id
	@return Frame -- the square at the left of a list row: the tint, with the icon over it
]]
local function preview(color: () -> Color3, icon: () -> string?): any
	return create("Frame")({
		Size = UDim2.fromOffset(32, 32),
		Position = UDim2.fromOffset(4, 4),
		BackgroundColor3 = color,
		corner(6),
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
	@param title string
	@param children { any }
	@param openSource vide.Source<boolean>? -- whether it is unfolded; made here when nil
	@return Frame -- a card with a header bar that folds the children away
]]
local function section(title: string, children: { any }, openSource: any?): any
	local open = openSource or vide.source(true)

	table.insert(children, list(4))
	table.insert(children, padding(6, 6))

	return create("Frame")({
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = CARD,
		LayoutOrder = nextOrder(),
		corner(8),
		stroke(),
		sheen(215),
		list(0),
		create("TextButton")({
			Size = UDim2.new(1, 0, 0, 32),
			BackgroundTransparency = 1,
			Text = "",
			LayoutOrder = 1,
			Activated = function()
				open(not open())
			end,
			padding(10, 0),
			create("TextLabel")({
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Text = title,
				TextColor3 = TEXT,
				TextSize = 15,
				Font = Enum.Font.BuilderSansBold,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			Icon(function()
				return if open() then "ExpandMore" else "ChevronRight"
			end, {
				Size = UDim2.fromOffset(20, 20),
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(1, 0.5),
				ImageColor3 = MUTED,
			}),
		}),
		create("Frame")({
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 2,
			Visible = open,
			table.unpack(children),
		}),
	})
end

--[[
	@param query vide.Source<string>
	@return TextBox -- writes what is typed into `query`
]]
local function searchBox(query: any): any
	return create("TextBox")({
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundColor3 = FIELD,
		Text = "",
		PlaceholderText = "Search...",
		PlaceholderColor3 = MUTED,
		TextColor3 = TEXT,
		TextSize = 13,
		Font = Enum.Font.BuilderSans,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		LayoutOrder = nextOrder(),
		corner(4),
		stroke(),
		create("UIPadding")({ PaddingLeft = UDim.new(0, 26), PaddingRight = UDim.new(0, 6) }),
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
	@param text string -- a rule's text, names split by commas
	@return string -- the first three names and how many more, so a long list fits one line
]]
local function summary(text: string): string
	local names = split(text)

	if #names == 0 then
		return "(empty)"
	end

	local shown = table.concat(names, ", ", 1, math.min(#names, 3))

	return if #names > 3 then `{shown} +{#names - 3}` else shown
end

--[[
	@param rule () -> Rules.Rule
	@param change (patch: { [string]: any }) -> ()
	@return Frame -- a folding "Names" list: one chip per name with a remove button, and a box to add more
]]
local function nameList(rule: () -> any, change: (patch: { [string]: any }) -> ()): any
	local open = vide.source(true)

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
		corner(4),
		stroke(),
		list(0),
		create("TextButton")({
			Size = UDim2.new(1, 0, 0, 26),
			BackgroundTransparency = 1,
			Text = "",
			LayoutOrder = 1,
			Activated = function()
				open(not open())
			end,
			padding(8, 0),
			create("TextLabel")({
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Text = function()
					return `Names ({#names()})`
				end,
				TextColor3 = TEXT,
				TextSize = 13,
				Font = Enum.Font.BuilderSansMedium,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			Icon(function()
				return if open() then "ExpandMore" else "ChevronRight"
			end, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(1, 0.5),
				ImageColor3 = MUTED,
			}),
		}),
		create("Frame")({
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 2,
			Visible = open,
			padding(6, 6),
			create("UIListLayout")({
				Padding = UDim.new(0, 4),
				FillDirection = Enum.FillDirection.Horizontal,
				Wraps = true,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			vide.indexes(names, function(name: () -> string, index: number)
				return create("Frame")({
					Size = UDim2.fromOffset(0, 24),
					AutomaticSize = Enum.AutomaticSize.X,
					BackgroundColor3 = HEADER,
					LayoutOrder = index,
					corner(12),
					create("UIPadding")({ PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 2) }),
					list(2, true),
					create("TextLabel")({
						Size = UDim2.fromScale(0, 1),
						AutomaticSize = Enum.AutomaticSize.X,
						BackgroundTransparency = 1,
						Text = name,
						TextColor3 = TEXT,
						TextSize = 13,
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
						Icon("Delete", {
							Size = UDim2.fromOffset(14, 14),
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							ImageColor3 = MUTED,
						}),
					}),
				})
			end),
			create("TextBox")({
				Size = UDim2.fromOffset(120, 24),
				BackgroundColor3 = BACKGROUND,
				Text = "",
				PlaceholderText = "+ add name",
				PlaceholderColor3 = MUTED,
				TextColor3 = TEXT,
				TextSize = 13,
				Font = Enum.Font.BuilderSans,
				ClearTextOnFocus = false,
				LayoutOrder = 100000,
				corner(12),
				vide.action(function(box: Instance)
					local input = box :: TextBox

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
	@within Panel
	.Rules () -> { Rules.Rule } -- read inside vide
	.Editable () -> boolean
	.Set ({ Rules.Rule }) -> () -- replaces the whole list
	.Tag string? -- shown on each row, such as "Yours"
]=]
type RuleEditor = { Rules: () -> { Rules.Rule }, Editable: () -> boolean, Set: ({ Rules.Rule }) -> (), Tag: string? }

--[[
	@param editor RuleEditor
	@param rule () -> Rules.Rule
	@param index number
	@param openKey vide.Source<number> -- the key of the one rule whose editor is open, 0 for none
	@param key number -- this row's key in the list
	@return Frame -- one rule: preview, text and mode, gear and delete; the gear opens its editor
]]
local function ruleRow(editor: RuleEditor, rule: () -> Rules.Rule, index: number, openKey: any, key: number): any
	local function open(): boolean
		return openKey() == key
	end
	local picking = vide.source(false)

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

		editor.Set(if step == 0 then Lists.Remove(editor.Rules(), index) else Lists.Move(editor.Rules(), index, step))
	end

	local function swatch(): Color3
		local r, g, b = Hex.ToRgb(rule().Hex or "2A2C32")

		return Color3.fromRGB(r, g, b)
	end

	return create("Frame")({
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = function()
			return if open() then HEADER else BACKGROUND
		end,
		corner(4),
		stroke(function()
			return if open() then ACCENT else STROKE
		end),
		list(4),
		create("Frame")({
			Size = UDim2.new(1, 0, 0, 40),
			BackgroundTransparency = 1,
			LayoutOrder = 1,
			preview(swatch, function()
				return rule().Icon
			end),
			create("TextLabel")({
				Size = UDim2.new(1, -124, 0, 20),
				Position = UDim2.fromOffset(44, 2),
				BackgroundTransparency = 1,
				Text = function()
					return summary(rule().Text)
				end,
				TextColor3 = TEXT,
				TextSize = 14,
				Font = Enum.Font.BuilderSansBold,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}),
			create("TextLabel")({
				Size = UDim2.new(1, -124, 0, 16),
				Position = UDim2.fromOffset(44, 21),
				BackgroundTransparency = 1,
				Text = function()
					return rule().Mode
						.. (if rule().CaseSensitive then " · Aa" else "")
						.. (if editor.Tag then ` · {editor.Tag}` else "")
				end,
				TextColor3 = MUTED,
				TextSize = 12,
				Font = Enum.Font.BuilderSans,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			rowButton(
				"Settings",
				40,
				function()
					return if open() then ACCENT else CARD
				end,
				editor.Editable,
				function()
					openKey(if open() then 0 else key)
				end
			),
			rowButton("Delete", 4, CARD, editor.Editable, function()
				shift(0)
			end),
		}),
		vide.show(function()
			return open() and editor.Editable()
		end, function()
			return create("Frame")({
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				LayoutOrder = 2,
				padding(6, 4),
				list(4),
				strip({
					create("TextButton")({
						Size = UDim2.fromOffset(24, 24),
						BackgroundColor3 = swatch,
						Text = "",
						LayoutOrder = nextOrder(),
						Activated = function()
							picking(not picking())
						end,
						corner(4),
						stroke(function()
							return if picking() then ACCENT else STROKE
						end),
					}),
					field(
						function()
							return rule().Hex or "none"
						end,
						70,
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
						Width = 28,
						Color = function()
							return if rule().CaseSensitive then ACCENT else FIELD
						end,
						Activated = function()
							change({ CaseSensitive = if rule().CaseSensitive then false else true })
						end,
					}),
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
				}),
				Controls.Dropdown({
					Label = "Match",
					Value = function(mode: string?): string?
						if mode then
							change({ Mode = mode })

							return nil
						end

						return rule().Mode
					end,
					Options = Library.Modes,
					Order = nextOrder(),
				}),
				nameList(rule, change),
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
							change({ Icon = Rules.CleanIcon(text) or false })
						end
					),
				}),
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
	@return { any } -- a search box and the rules; only the rows on screen are built
]]
local function ruleList(editors: { RuleEditor }, openKey: any): { any }
	local query = vide.source("")
	local openExtra = vide.source(0)
	local viewTop = vide.source(0)
	local viewHeight = vide.source(600)

	--[[ @return { number } -- the keys of the rules that match the search, in order ]]
	local function matching(): { number }
		local out = {}

		for at, editor in editors do
			for index, rule in editor.Rules() do
				if found(rule.Text, query()) then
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

		return slot * ROW_STEP + if at and slot > at then openExtra() else 0
	end

	--[[ @return { number } -- the rules on screen plus a few each side; only these are built ]]
	local function shown(): { number }
		local hits = matching()
		local at = openSlot()
		local function slotAt(y: number): number
			if at and y > top(at) + ROW_STEP then
				y -= openExtra()
			end

			return math.floor(y / ROW_STEP)
		end
		local first = math.max(slotAt(viewTop()) - ROW_PADDING, 0)
		local last = math.min(slotAt(viewTop() + viewHeight()) + ROW_PADDING, #hits - 1)

		return table.move(hits, first + 1, last + 1, 1, {})
	end

	return {
		searchBox(query),
		label("No rules yet", MUTED, function()
			return #matching() == 0
		end),
		create("Frame")({
			Size = function()
				local count = #matching()

				return UDim2.new(1, 0, 0, if count == 0 then 0 else top(count) - ROW_GAP)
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
	@param place PlaceConfig.PlaceConfig -- to save presets into the place
	@param widget DockWidgetPluginGui
	@return () -> () -- unmounts it
]=]
local function Panel(
	store: Store.Store,
	tint: FolderTint.FolderTint,
	place: PlaceConfig.PlaceConfig,
	widget: DockWidgetPluginGui
): () -> ()
	local tab = vide.source("Themes")

	--[[ @return Library.Library -- the current values, read reactively ]]
	local function current(): Library.Library
		return { Active = store.Active(), Custom = store.Custom(), Mine = store.Mine(), Place = store.Place() }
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

	--[[ Picks the theme the Apply button will use. ]]
	local function pick(name: string)
		store.Active(name)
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

	--[[ Deletes the custom theme called `name`, and turns it off if it was on. ]]
	local function deleteCustom(name: string)
		local kept = {}

		for _, theme in store.Custom() do
			if theme.Name ~= name then
				table.insert(kept, theme)
			end
		end

		store.Custom(kept)

		if store.Active() == name then
			store.Active("")
		end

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

	--[[ Saves the settings to the plugin. ]]
	local function save()
		Store.Save(store)
	end

	local chosen = vide.source({} :: { [string]: boolean })

	for _, theme in vide.untrack(store.Place) do
		chosen()[(string.gsub(theme.Name, " %(place%)$", ""))] = true
	end

	--[[ Writes the ticked custom themes into the place, or removes the config when none are ticked. ]]
	local function saveToPlace()
		local themes = {}

		for _, theme in store.Custom() do
			if chosen()[theme.Name] then
				table.insert(themes, theme)
			end
		end

		if #themes == 0 then
			place.Remove()
		else
			place.Save(themes)
		end
	end

	local mineEditor: RuleEditor = {
		Rules = store.Mine,
		Editable = function()
			return true
		end,
		Set = function(rules)
			store.Mine(rules)
			Store.Save(store)
		end,
		Tag = "Yours",
	}

	local rulesOpen = vide.source(true)
	local openKey = vide.source(0)
	local scroller: ScrollingFrame? = nil
	local rulesBody: GuiObject? = nil

	--[[ Adds a rule to the custom theme that is picked, opens its editor and scrolls up to the rules. ]]
	local function addRule()
		local rules = Lists.Add(themeEditor.Rules(), Library.NewRule())

		themeEditor.Set(rules)
		openKey(2 * KEY_SPAN + #rules)

		if scroller and rulesBody then
			local y = rulesBody.AbsolutePosition.Y - scroller.AbsolutePosition.Y + scroller.CanvasPosition.Y

			scroller.CanvasPosition = Vector2.new(0, math.max(y, 0))
		end
	end

	--[[ @return boolean -- whether the sticky Add rule bar shows: only for an editable theme ]]
	local function footerOn(): boolean
		return tab() == "Themes" and rulesOpen() and customOn()
	end

	--[[
		@param name () -> string
		@param index number
		@param query () -> string
		@return TextButton -- one theme; click turns it on or off, the cross deletes a custom one
	]]
	local function themeRow(name: () -> string, index: number, query: () -> string): any
		local applied = vide.source(false)

		local function builtin(): boolean
			local _, isBuiltin = Library.Find(current(), name())

			return isBuiltin
		end

		local function on(): boolean
			return store.Active() == name()
		end

		local function first(): Rules.Rule?
			local theme = Library.Find(current(), name())

			return if theme then theme.Rules[1] else nil
		end

		--[[ @return string -- how many rules it has, and whether it is built in ]]
		local function detail(): string
			local theme = Library.Find(current(), name())
			local count = if theme then #theme.Rules else 0

			return `{count} rules · {Library.Kind(current(), name())}`
		end

		return create("TextButton")({
			Size = UDim2.new(1, 0, 0, 40),
			BackgroundColor3 = function()
				return if on() then HEADER else BACKGROUND
			end,
			Text = "",
			LayoutOrder = index,
			Visible = function()
				return found(name(), query())
			end,
			Activated = function()
				pick(name())
			end,
			corner(4),
			stroke(function()
				return if on() then ACCENT else STROKE
			end),
			preview(function()
				local rule = first()
				local r, g, b = Hex.ToRgb(if rule and rule.Hex then rule.Hex else "A090B9")

				return Color3.fromRGB(r, g, b)
			end, function()
				local rule = first()

				return if rule then rule.Icon else nil
			end),
			create("TextLabel")({
				Size = UDim2.new(1, -124, 0, 16),
				Position = UDim2.fromOffset(44, 21),
				BackgroundTransparency = 1,
				Text = detail,
				TextColor3 = MUTED,
				TextSize = 12,
				Font = Enum.Font.BuilderSans,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			create("TextLabel")({
				Size = UDim2.new(1, -124, 0, 20),
				Position = UDim2.fromOffset(44, 2),
				BackgroundTransparency = 1,
				Text = name,
				TextColor3 = TEXT,
				TextSize = 14,
				Font = Enum.Font.BuilderSansBold,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}),
			rowButton("Delete", 4, CARD, function()
				return not builtin()
			end, function()
				deleteCustom(name())
			end),
			rowButton("Copy", 4, CARD, builtin, function()
				pick(name())
				makeCustom(true)
			end),
			create("TextButton")({
				Size = UDim2.fromOffset(64, 32),
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -40, 0.5, 0),
				BackgroundColor3 = ACCENT,
				Text = function()
					return if applied() then "Applied" else "Apply"
				end,
				TextColor3 = TEXT,
				TextSize = 13,
				Font = Enum.Font.BuilderSansBold,
				Activated = function()
					pick(name())
					tint.Apply()
					applied(true)
					task.delay(2, applied, false)
				end,
				corner(4),
				sheen(190),
			}),
		})
	end

	--[[ @return { any } -- a search box, the themes, and the New theme button ]]
	local function themeList(): { any }
		local query = vide.source("")

		return {
			searchBox(query),
			create("Frame")({
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				LayoutOrder = nextOrder(),
				list(4),
				vide.indexes(names, function(name: () -> string, index: number)
					return themeRow(name, index, query)
				end),
			}),
			strip({
				button({
					Text = "New theme",
					Color = ACCENT,
					Activated = function()
						makeCustom(false)
					end,
				}),
			}),
		}
	end

	--[[
		@param name string
		@param children { any }
		@return Frame -- one tab's contents, shown while that tab is picked
	]]
	local function page(name: string, children: { any }): any
		table.insert(children, list(6))

		return create("Frame")({
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			Visible = function()
				return tab() == name
			end,
			table.unpack(children),
		})
	end

	--[[ @return Frame -- the tab buttons, with an accent line under the picked one ]]
	local function tabBar(): any
		local buttons: { any } = { list(0, true) }

		for index, name in TABS do
			table.insert(
				buttons,
				create("TextButton")({
					Size = UDim2.fromScale(1 / #TABS, 1),
					BackgroundColor3 = function()
						return if tab() == name then BACKGROUND else FIELD
					end,
					BorderSizePixel = 0,
					Text = name,
					TextColor3 = function()
						return if tab() == name then TEXT else MUTED
					end,
					TextSize = 15,
					Font = Enum.Font.BuilderSansBold,
					LayoutOrder = index,
					Activated = function()
						tab(name)
					end,
					create("Frame")({
						Size = UDim2.new(1, 0, 0, 3),
						Position = UDim2.new(0, 0, 1, -3),
						BackgroundColor3 = ACCENT,
						BorderSizePixel = 0,
						Visible = function()
							return tab() == name
						end,
					}),
				})
			)
		end

		return create("Frame")({
			Size = UDim2.new(1, 0, 0, 34),
			BackgroundColor3 = FIELD,
			BorderSizePixel = 0,
			table.unpack(buttons),
		})
	end

	local function ui(): any
		return create("Frame")({
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = BACKGROUND,
			BorderSizePixel = 0,
			tabBar(),
			create("TextButton")({
				Size = UDim2.new(1, -12, 0, FOOTER - 12),
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -6),
				BackgroundColor3 = ACCENT,
				Text = "+ Add rule",
				TextColor3 = TEXT,
				TextSize = 14,
				Font = Enum.Font.BuilderSansBold,
				Visible = footerOn,
				ZIndex = 5,
				Activated = addRule,
				corner(6),
				sheen(190),
			}),
			create("ScrollingFrame")({
				vide.action(function(instance: Instance)
					scroller = instance :: ScrollingFrame
				end),
				Size = function()
					return UDim2.new(1, 0, 1, -34 - (if footerOn() then FOOTER else 0))
				end,
				Position = UDim2.fromOffset(0, 34),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				CanvasSize = UDim2.fromScale(0, 0),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				ScrollBarThickness = 6,
				ScrollBarImageColor3 = ACCENT,
				padding(6, 6),
				list(0),

				page("Themes", {
					section("Themes", themeList()),
					section("Theme rules", {
						vide.action(function(instance: Instance)
							rulesBody = instance :: GuiObject
						end),
						label(function()
							local theme = activeTheme()

							if not theme then
								return "No theme picked"
							end

							return if customOn()
								then theme.Name
								else `{theme.Name} is read-only: Copy it to add or change rules`
						end, MUTED),
						table.unpack(ruleList({ mineEditor, themeEditor }, openKey)),
					}, rulesOpen),
				}),

				page("Settings", {
					section("General", {
						Controls.Toggle({
							Label = "Style inside packages",
							Value = store.Packages,
							Changed = save,
							Order = nextOrder(),
						}),
						label("Off skips Wally Packages / _Index folders and Roblox packages", MUTED),
					}),
					section("Apply", {
						Controls.Slider({
							Label = "Apply speed",
							Value = store.Batch,
							Stops = BATCH_STOPS,
							Color = function(value: number): Color3
								local at = table.find(BATCH_STOPS, value) or 1

								return ACCENT:Lerp(DANGER, math.clamp((at - 3) / (#BATCH_STOPS - 3), 0, 1))
							end,
							Changed = save,
							Order = nextOrder(),
						}),
					}),
					section("Place presets", {
						label(function()
							local count = #store.Place()

							return if count == 0
								then "This place has no presets"
								else `This place shares {count} preset{if count == 1 then "" else "s"}`
						end, MUTED),
						label("Pick your themes to share with everyone who opens this place", MUTED),
						create("Frame")({
							Size = UDim2.fromScale(1, 0),
							AutomaticSize = Enum.AutomaticSize.Y,
							BackgroundTransparency = 1,
							LayoutOrder = nextOrder(),
							list(0),
							vide.indexes(store.Custom, function(theme: () -> Themes.Theme, index: number)
								local name = vide.untrack(theme).Name

								return Controls.Toggle({
									Label = name,
									Value = function(on: boolean?): boolean?
										if on == nil then
											return chosen()[name] == true
										end

										local updated = table.clone(chosen())
										updated[name] = on
										chosen(updated)

										return nil
									end,
									Order = index,
								})
							end),
						}),
						label("No custom themes yet: copy one first", MUTED, function()
							return #store.Custom() == 0
						end),
						strip({
							button({
								Text = "Save to place",
								Color = ACCENT,
								Activated = saveToPlace,
							}),
							button({
								Text = "Remove from place",
								Color = DANGER,
								Visible = function()
									return #store.Place() > 0
								end,
								Activated = place.Remove,
							}),
						}),
					}),
				}),
			}),
		})
	end

	return vide.mount(ui, widget)
end

return Panel
