--!strict
--# selene: allow(mixed_table)

--[=[
	The dock widget's contents: a top bar (new theme, settings), the theme list, and the picked
	theme's rules. Click a theme to see its rules; Apply on the picked row styles the place. Built-in
	and shared themes are read-only (Copy to edit). Explanations live in hover hints.

	@class Panel
]=]

local FolderTint = require("../Services/FolderTint")
local Hint = require("./Hint")
local Icon = require("./Icons")
local Kit = require("./Kit")
local Library = require("../Pure/Library")
local PlaceConfig = require("../Services/PlaceConfig")
local RuleEditor = require("./RuleEditor")
local RuleList = require("./RuleList")
local Store = require("../State/Store")
local Style = require("./Style")
local ThemeActions = require("../Services/ThemeActions")
local ThemeList = require("./ThemeList")
local Themes = require("../Pure/Themes")
local vide = require("../Packages/vide")

local create = vide.create :: any

local BACKGROUND = Style.Background
local HEADER = Style.Header
local FIELD = Style.Field
local TEXT = Style.Text
local FAINT = Style.TextFaint
local DIM = Style.TextDim
local ACCENT = Style.Accent
local BUTTON = Style.Button
local BUTTON_GAP = Kit.ButtonGap
local BUTTON_INSET = Style.ButtonInset
local HEADER_HEIGHT = Kit.HeaderHeight
local KEY_SPAN = RuleList.KEY_SPAN

local corner = Kit.Corner
local divider = Kit.Divider
local padding = Kit.Padding
local list = Kit.List
local rowButton = Kit.RowButton
local titleLine = Kit.TitleLine
local escape = Kit.Escape

type RuleEditor = RuleEditor.RuleEditor

--[=[
	Builds the panel and mounts it into the widget.

	@param store Store.Store
	@param tint FolderTint.FolderTint -- for the Apply button
	@param place PlaceConfig.PlaceConfig -- to share custom themes with the place
	@param widget DockWidgetPluginGui
	@return () -> () -- unmounts it, after writing any rule edits still waiting for the place
	@return ThemeActions.ThemeActions -- the actions it uses, for the toolbar's Apply
]=]
local function Panel(
	store: Store.Store,
	tint: FolderTint.FolderTint,
	place: PlaceConfig.PlaceConfig,
	widget: DockWidgetPluginGui
): (() -> (), ThemeActions.ThemeActions)
	local settingsOpen = vide.source(false)
	local openKey = vide.source(0)
	local toast = vide.source("")
	local scroller: ScrollingFrame? = nil

	--[[ @return Library.Library -- the current values, read reactively ]]
	local function current(): Library.Library
		return { Active = store.Active(), Custom = store.Custom(), Place = store.Place(), Me = store.Me }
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

	local actions = ThemeActions.new(store, place, tint, say, function()
		-- a pick shows the new theme's rules closed and scrolled to the top
		local frame = scroller

		if frame then
			frame.CanvasPosition = Vector2.zero
		end

		openKey(0)
	end)

	local themeEditor: RuleEditor = {
		Rules = function()
			local theme = activeTheme()

			return if theme then theme.Rules else {}
		end,
		Editable = customOn,
		Locked = function()
			say("Copy the theme to edit it")
		end,
		Set = actions.SetRules,
	}

	--[[ Adds a rule at the top of the picked custom theme, where it wins, and opens its editor. ]]
	local function addRule()
		local rules = table.clone(themeEditor.Rules())

		if not (rules[1] and rules[1].Text == "") then -- an empty new rule on top is reused, not stacked
			table.insert(rules, 1, Library.NewRule())
			themeEditor.Set(rules)
		end

		-- close first, so the new rule opens fresh (no wheel or picker carried over)
		openKey(0)
		task.defer(openKey, KEY_SPAN + 1)

		local frame = scroller

		if frame then
			frame.CanvasPosition = Vector2.zero -- the new rule is first
		end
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
					actions.MakeCustom(false)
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
								then `Rules <font color="#{DIM:ToHex()}">· {escape(Library.DisplayName(theme.Name))}</font>`
								else "Rules"
						end,
						TextColor3 = TEXT,
						TextSize = Style.Size.Title,
						Font = Enum.Font.BuilderSansBold,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTruncate = Enum.TextTruncate.AtEnd,
					}),
					Icon("Lock", {
						Size = UDim2.fromOffset(Style.Icon.M, Style.Icon.M),
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.fromScale(1, 0.5),
						ImageColor3 = FAINT,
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
					return if addHovered() then ACCENT else FAINT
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
		local listParts = RuleList.Build({ themeEditor }, openKey, noneOn)
		local search = table.remove(listParts, 1)

		return Kit.Own(create("Frame")({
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
				table.unpack(
					ThemeList(store, actions, vide.derive(current), vide.derive(actions.Shared), settingsOpen)
				),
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
		}))
	end

	local unmount = vide.mount(ui, widget)

	return function()
		actions.Destroy()
		unmount()
	end, actions
end

return Panel
