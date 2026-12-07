--!strict
--# selene: allow(mixed_table)

--[=[
	The dock widget's contents: a top bar (Themes | Folders, new theme, settings), the theme list, and
	the picked theme's rules, or the Folders page's tree. Click a theme to see its rules; Apply on the picked row styles the place. Built-in
	and shared themes are read-only (Copy to edit). The Folders page sets one folder's or model's own
	look. Explanations live in hover hints.

	@class Panel
]=]

local FolderTree = require("./FolderTree")
local Hint = require("./Hint")
local Icon = require("./Icons")
local Kit = require("./Kit")
local Library = require("../Pure/Library")
local OverridePane = require("./OverridePane")
local PlaceTree = require("../Services/PlaceTree")
local RuleEditor = require("./RuleEditor")
local RuleList = require("./RuleList")
local SettingsPage = require("./SettingsPage")
local Store = require("../State/Store")
local Style = require("./Style")
local Text = require("../Pure/Text")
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
local PAGES = { "Themes", "Folders" }
local PAGE_TAB_WIDTH = 72
local KEY_SPAN = RuleList.KEY_SPAN

local corner = Kit.Corner
local divider = Kit.Divider
local padding = Kit.Padding
local list = Kit.List
local rowButton = Kit.RowButton
local titleLine = Kit.TitleLine
local escape = Text.Escape

type RuleEditor = RuleEditor.RuleEditor

--[=[
	Builds the panel and mounts it into the widget.

	@param store Store.Store
	@param actions ThemeActions.ThemeActions -- what the buttons do; the panel sets its Say and Picked
	@param widget DockWidgetPluginGui
	@return () -> () -- unmounts it
]=]
local function Panel(store: Store.Store, actions: ThemeActions.ThemeActions, widget: DockWidgetPluginGui): () -> ()
	local openKey = vide.source(0)
	local toast = vide.source("")
	local page = vide.source(PAGES[1])
	local lastPage = PAGES[1]
	local paneHeight = vide.source(0)
	local scroller: ScrollingFrame? = nil

	--[[ @return boolean -- whether the Themes page shows ]]
	local function themesOn(): boolean
		return page() == "Themes"
	end

	--[[ @return Themes.Theme?, boolean -- the picked theme, and whether it is read-only ]]
	local function activeTheme(): (Themes.Theme?, boolean)
		return Library.Find(Store.Library(store), store.Active())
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
	local function say(text: string, renamed: boolean)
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

	actions.Say = say
	actions.Picked = function()
		-- a pick shows the new theme's rules closed and scrolled to the top
		local frame = scroller

		if frame then
			frame.CanvasPosition = Vector2.zero
		end

		openKey(0)
	end

	local themeEditor: RuleEditor = {
		Rules = function()
			local theme = activeTheme()

			return if theme then theme.Rules else {}
		end,
		Editable = customOn,
		Locked = function()
			say("Copy the theme to edit it", false)
		end,
		Set = actions.SetRules,
	}

	--[[ Adds a rule at the top of the picked custom theme, where it wins, and opens its editor. ]]
	local function addRule()
		local rules = table.clone(themeEditor.Rules())

		-- an empty new rule on top is reused, not stacked
		if not (rules[1] and rules[1].Text == "") then
			table.insert(rules, 1, Library.NewRule())
			themeEditor.Set(rules)
		end

		-- close first, so the new rule opens fresh (no wheel or picker carried over)
		openKey(0)
		task.defer(openKey, KEY_SPAN + 1)

		local frame = scroller

		if frame then
			-- the new rule is first
			frame.CanvasPosition = Vector2.zero
		end
	end

	--[[
		@param name string
		@param order number
		@return TextButton -- one segment of the page toggle; the open one is filled and underlined
	]]
	local function pageTab(name: string, order: number): any
		local function chosen(): boolean
			return page() == name
		end

		return create("TextButton")({
			Size = UDim2.new(0, PAGE_TAB_WIDTH, 1, 0),
			BackgroundColor3 = HEADER,
			BackgroundTransparency = function()
				return if chosen() then 0 else 1
			end,
			AutoButtonColor = false,
			Text = name,
			TextColor3 = function()
				return if chosen() then TEXT else FAINT
			end,
			TextSize = Style.Size.Body,
			Font = Enum.Font.BuilderSansMedium,
			LayoutOrder = order,
			Activated = function()
				page(name)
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

	--[[ @return Frame -- the top bar: the page toggle, new theme and settings ]]
	local function header(): any
		return create("Frame")({
			Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
			BackgroundColor3 = FIELD,
			BorderSizePixel = 0,
			padding(Style.Space.M, 0),
			divider(),
			titleLine({
				create("Frame")({
					Size = UDim2.new(0, PAGE_TAB_WIDTH * #PAGES, 1, 0),
					BackgroundTransparency = 1,
					list(0, true),
					pageTab(PAGES[1], 1),
					pageTab(PAGES[2], 2),
				}),
				rowButton("Add", BUTTON_INSET + BUTTON + BUTTON_GAP, themesOn, function()
					actions.MakeCustom(false)
				end, "New empty theme (to build on one, Copy it instead)"),
				rowButton(
					"Settings",
					BUTTON_INSET,
					function()
						return true
					end,
					function()
						if vide.untrack(page) == "Settings" then
							page(lastPage)
						else
							lastPage = vide.untrack(page)
							page("Settings")
						end
					end,
					"Settings",
					function()
						return if page() == "Settings" then ACCENT else TEXT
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
			Visible = themesOn,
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

	--[[ @return Frame -- the whole panel: top bar, themes, rules header, rules and the message toast ]]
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
				Visible = themesOn,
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
				table.unpack(ThemeList(
					store,
					actions,
					vide.derive(function()
						return Store.Library(store)
					end),
					vide.derive(actions.Shared)
				)),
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
				Visible = themesOn,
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
			vide.show(function()
				return page() == "Settings"
			end, function()
				return Kit.Own(create("Frame")({
					Size = UDim2.new(1, 0, 1, -HEADER_HEIGHT),
					Position = UDim2.fromOffset(0, HEADER_HEIGHT),
					BackgroundTransparency = 1,
					SettingsPage(store),
				}))
			end),
			vide.show(function()
				return page() == "Folders"
			end, function()
				local tree = PlaceTree.new()
				local picked = vide.source({} :: { Instance })

				vide.cleanup(tree.Destroy)

				return Kit.Own(create("Frame")({
					Size = UDim2.new(1, 0, 1, -HEADER_HEIGHT),
					Position = UDim2.fromOffset(0, HEADER_HEIGHT),
					BackgroundTransparency = 1,
					create("Frame")({
						Size = function()
							return UDim2.new(1, 0, 1, -paneHeight())
						end,
						BackgroundTransparency = 1,
						FolderTree(tree, function(text: string)
							say(text, false)
						end, picked),
					}),
					OverridePane(store, actions, paneHeight, picked),
				}))
			end),
			create("TextLabel")({
				Size = UDim2.new(1, -Style.Space.M * 2, 0, Style.Height.Inline),
				AnchorPoint = Vector2.new(0.5, 1),
				Position = function()
					return UDim2.new(0.5, 0, 1, -Style.Space.M - (if page() == "Folders" then paneHeight() else 0))
				end,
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

	return vide.mount(ui, widget)
end

return Panel
