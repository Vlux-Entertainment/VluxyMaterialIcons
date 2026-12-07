--!strict
--# selene: allow(mixed_table)

--[=[
	The dock widget's contents: a top bar (Themes | Folders, new theme, settings), the theme list, and
	the picked theme's rules, or the Folders page's tree. Click a theme to see its rules; Apply on the picked row styles the place. Built-in
	and shared themes are read-only (Copy to edit). Folders and models selected in the Explorer get a
	bar at the bottom to opt them out or give them a custom look. Explanations live in hover hints.

	@class Panel
]=]

local ColorWheel = require("./ColorWheel")
local FolderTree = require("./FolderTree")
local Hex = require("../Pure/Hex")
local Hint = require("./Hint")
local Icon = require("./Icons")
local IconPicker = require("./IconPicker")
local Kit = require("./Kit")
local Library = require("../Pure/Library")
local Override = require("../Pure/Override")
local PlaceTree = require("../Services/PlaceTree")
local RuleEditor = require("./RuleEditor")
local RuleList = require("./RuleList")
local Rules = require("../Pure/Rules")
local Store = require("../State/Store")
local Style = require("./Style")
local Text = require("../Pure/Text")
local ThemeActions = require("../Services/ThemeActions")
local ThemeList = require("./ThemeList")
local Themes = require("../Pure/Themes")
local vide = require("../Packages/vide")

local create = vide.create :: any
local Selection = game:GetService("Selection")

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
	local settingsOpen = vide.source(false)
	local openKey = vide.source(0)
	local toast = vide.source("")
	local page = vide.source(PAGES[1])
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
					themesOn,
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

	local selected = vide.source({} :: { Instance })
	local barHeight = vide.source(0)
	local pickingIcon = vide.source(false)
	local pickingColor = vide.source(false)

	--[[ @return number -- the height the selection bar takes at the bottom, 0 when it is hidden ]]
	local function barSpace(): number
		return if #selected() > 0 and themesOn() then barHeight() else 0
	end

	--[[
		Follows the folders and models selected in the Explorer, and their overrides, into `selected`,
		at most once a frame. Its connections end with the current vide scope.
	]]
	local function trackSelection()
		local watched: { RBXScriptConnection } = {}
		local queued = false
		local moved = false
		local live = true
		local queue: () -> ()

		--[[ Reads the selection again and watches each folder's and model's override. ]]
		local function update()
			queued = false

			if not live then
				return
			end

			for _, connection in watched do
				connection:Disconnect()
			end

			table.clear(watched)

			local found = {}

			for _, instance in Selection:Get() do
				if instance:IsA("Folder") or instance:IsA("Model") then
					table.insert(found, instance)
					table.insert(watched, instance:GetAttributeChangedSignal(Override.Attribute):Connect(queue))
				end
			end

			if moved then
				-- a new selection starts with the picker and the wheel closed
				moved = false
				pickingIcon(false)
				pickingColor(false)
			end

			selected(found)
		end

		--[[ Asks for one update on the next frame, however many changes come in before it. ]]
		function queue()
			if not queued then
				queued = true
				task.delay(0, update)
			end
		end

		local changed = Selection.SelectionChanged:Connect(function()
			moved = true
			queue()
		end)

		vide.cleanup(function()
			live = false
			changed:Disconnect()

			for _, connection in watched do
				connection:Disconnect()
			end
		end)

		update()
	end

	--[[ @return Override.Override? -- the selection's common override; nil when they differ in kind ]]
	local function common(): Override.Override?
		local first: Override.Override? = nil

		for _, instance in selected() do
			local override = Override.Parse(instance:GetAttribute(Override.Attribute))

			if not first then
				first = override
			elseif override.Kind ~= first.Kind then
				return nil
			end
		end

		return first
	end

	--[[ Sets the override of everything selected. ]]
	local function setOverride(kind: string, icon: string?, hex: string?)
		actions.SetOverride(vide.untrack(selected), kind, icon, hex)
	end

	--[[ @return Frame -- the selection bar: how many are selected, Auto / Custom / Opt out, and the custom look ]]
	local function selectionBar(): any
		--[[ @return TextButton -- one segment of the Auto / Custom / Opt out control ]]
		local function segment(kind: string, text: string, hint: string): any
			local function on(): boolean
				local now = common()

				return now ~= nil and now.Kind == kind
			end

			return Kit.Button({
				Text = text,
				Hint = hint,
				Width = Style.ApplyWidth,
				Color = function()
					return if on() then Style.AccentStrong else HEADER
				end,
				TextColor = function()
					return if on() then Style.White else DIM
				end,
				Activated = function()
					setOverride(kind)
				end,
			})
		end

		--[[ @return string? -- the common custom icon shown in the bar ]]
		local function icon(): string?
			local now = common()

			return if now then now.Icon else nil
		end

		--[[ @return string? -- the common custom tint shown in the bar ]]
		local function hex(): string?
			local now = common()

			return if now then now.Hex else nil
		end

		return create("Frame")({
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			BackgroundColor3 = Style.Card,
			BorderSizePixel = 0,
			Visible = function()
				return #selected() > 0 and themesOn()
			end,
			vide.action(function(instance: Instance)
				local bar = instance :: GuiObject

				local function update()
					barHeight(bar.AbsoluteSize.Y)
				end

				bar:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
				update()
			end),
			create("Frame")({
				Size = UDim2.new(1, 0, 0, 1),
				BackgroundColor3 = Style.Divider,
				BorderSizePixel = 0,
			}),
			create("Frame")({
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				padding(Style.Space.M, Style.Space.M),
				list(Style.Space.S),
				create("TextLabel")({
					Size = UDim2.new(1, 0, 0, 18),
					BackgroundTransparency = 1,
					Text = function()
						local count = 0
						local models = false

						for _, instance in selected() do
							count += 1
							models = models or instance:IsA("Model")
						end

						return `{count} {if models then "item" else "folder"}{if count == 1 then "" else "s"} selected`
					end,
					TextColor3 = DIM,
					TextSize = Style.Size.Body,
					Font = Enum.Font.BuilderSansMedium,
					TextXAlignment = Enum.TextXAlignment.Left,
					LayoutOrder = Kit.NextOrder(),
				}),
				Kit.Strip({
					segment("Auto", "Auto", "Use the theme"),
					segment("Custom", "Custom", "Give these their own icon or colour"),
					segment("Off", "Opt out", "Apply never changes these"),
				}),
				vide.show(function()
					local now = common()

					return now ~= nil and now.Kind == "Custom"
				end, function()
					return Kit.Own(create("Frame")({
						Size = UDim2.fromScale(1, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						BackgroundTransparency = 1,
						LayoutOrder = Kit.NextOrder(),
						list(Style.Space.S),
						Kit.Strip({
							Kit.FieldLabel("Icon"),
							create("TextButton")({
								Size = UDim2.fromOffset(Style.Height.Inline, Style.Height.Inline),
								BackgroundColor3 = FIELD,
								Text = "",
								LayoutOrder = Kit.NextOrder(),
								Activated = function()
									pickingColor(false)
									pickingIcon(not pickingIcon())
								end,
								Hint.On("Pick an icon for these"),
								corner(Style.Radius.S),
								Kit.Stroke(function()
									return if pickingIcon() then ACCENT else Style.InputStroke
								end),
								create("ImageLabel")({
									Size = UDim2.fromScale(1, 1),
									BackgroundTransparency = 1,
									Image = function()
										local id = icon()

										return if id then Rules.IconUri(id) else ""
									end,
								}),
							}),
							Kit.FieldLabel("Colour"),
							create("TextButton")({
								Size = UDim2.fromOffset(Style.Height.Inline, Style.Height.Inline),
								BackgroundColor3 = function()
									return Color3.fromRGB(Hex.ToRgb(hex() or "2A2C32"))
								end,
								Text = "",
								LayoutOrder = Kit.NextOrder(),
								Activated = function()
									pickingIcon(false)
									pickingColor(not pickingColor())
								end,
								Hint.On("Pick a colour for these"),
								corner(Style.Radius.S),
								Kit.Stroke(function()
									return if pickingColor() then ACCENT else Style.InputStroke
								end),
							}),
							Kit.Field(
								function()
									local now = hex()

									return if now then "#" .. now else "none"
								end,
								Style.HexWidth,
								function(text)
									local parsed = Hex.Parse(text)
									local cleared = string.match(text, "^%s*$") ~= nil or string.lower(text) == "none"

									-- focus leaving without a change writes nothing, so it adds no undo step
									if parsed and parsed ~= vide.untrack(hex) then
										setOverride("Custom", nil, parsed)
									elseif cleared and vide.untrack(hex) ~= nil then
										setOverride("Custom", nil, "")
									end
								end
							),
						}),
						vide.show(pickingIcon, function()
							return Kit.Own(IconPicker(icon, function(id: string?)
								setOverride("Custom", id or "")
								pickingIcon(false)
							end))
						end),
						vide.show(pickingColor, function()
							return Kit.Own(ColorWheel(function()
								return hex() or "FFFFFF"
							end, function(picked)
								setOverride("Custom", nil, picked)
							end, Kit.NextOrder()))
						end),
					}))
				end),
			}),
		})
	end

	--[[ @return Frame -- the whole panel: top bar, themes, rules header, rules and the message toast ]]
	local function ui(): any
		local listParts = RuleList.Build({ themeEditor }, openKey, noneOn)
		local search = table.remove(listParts, 1)

		trackSelection()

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
					vide.derive(actions.Shared),
					settingsOpen
				)),
			}),
			rulesHeader({ search }),
			create("ScrollingFrame")({
				vide.action(function(instance: Instance)
					scroller = instance :: ScrollingFrame
				end),
				Size = function()
					return UDim2.new(1, 0, 1, -listTop() - barSpace())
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
				return page() == "Folders"
			end, function()
				local tree = PlaceTree.new()

				vide.cleanup(tree.Destroy)

				return Kit.Own(create("Frame")({
					Size = UDim2.new(1, 0, 1, -HEADER_HEIGHT),
					Position = UDim2.fromOffset(0, HEADER_HEIGHT),
					BackgroundTransparency = 1,
					FolderTree(tree),
				}))
			end),
			create("TextLabel")({
				Size = UDim2.new(1, -Style.Space.M * 2, 0, Style.Height.Inline),
				AnchorPoint = Vector2.new(0.5, 1),
				Position = function()
					return UDim2.new(0.5, 0, 1, -Style.Space.M - barSpace())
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
			selectionBar(),
			Hint.Layer(),
		}))
	end

	return vide.mount(ui, widget)
end

return Panel
