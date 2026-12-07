--!strict
--# selene: allow(mixed_table)

--[=[
	The Folders page's properties pane, pinned under the tree while Studio's selection holds folders or
	models. Each row shows the current look and where it comes from; an edit overrides only that
	property on everything selected and still managed, as one undo step.

	@class OverridePane
]=]

local ColorWheel = require("./ColorWheel")
local Hex = require("../Pure/Hex")
local Hint = require("./Hint")
local Icon = require("./Icons")
local IconPicker = require("./IconPicker")
local Kit = require("./Kit")
local Library = require("../Pure/Library")
local Override = require("../Pure/Override")
local Rules = require("../Pure/Rules")
local Store = require("../State/Store")
local StudioIcons = require("../Pure/StudioIcons")
local Style = require("./Style")
local ThemeActions = require("../Services/ThemeActions")
local Themes = require("../Pure/Themes")
local vide = require("../Packages/vide")

local create = vide.create :: any

local FIELD = Style.Field
local DIM = Style.TextDim
local FAINT = Style.TextFaint
local ACCENT = Style.Accent
local MIN_SHARE = 0.15
local MAX_SHARE = 0.8
local GRIP = 6
local MIN_HEIGHT = 100
local LABEL_WIDTH = 84
local NO_TINT = "2A2C32"
local THEME = Override.THEME
local MIXED = "—"
local CHECK = Style.Icon.M

-- where a shown part comes from, and its value; Theme is the theme's value either way
type Part = { Source: string, Value: string?, Theme: string? }
type Look = { Instance: Instance, Managed: boolean, Icon: Part, Hex: Part }

local classIcons: { [string]: string } = {}

for _, set in StudioIcons.Sets do
	if set.Name == "Classes" then
		for _, entry in set.Icons do
			classIcons[entry.Name] = StudioIcons.Uri(set, entry)
		end
	end
end

local corner = Kit.Corner
local padding = Kit.Padding
local list = Kit.List

--[=[
	Builds the pane. It follows the Folders page selection at most once a frame and ends its connections
	with the current vide scope.

	@param store Store.Store
	@param actions ThemeActions.ThemeActions
	@param height vide.Source<number> -- gets the pane's height, 0 while it is hidden
	@param picked () -> { Instance } -- the Folders page's selection
	@return Frame -- anchored to the bottom of its parent
]=]
local function OverridePane(
	store: Store.Store,
	actions: ThemeActions.ThemeActions,
	height: any,
	picked: () -> { Instance }
): any
	local selected = vide.source({} :: { Instance })
	local skipped = vide.source(0)
	local width = vide.source(0)
	local pickingIcon = vide.source(false)
	local pickingColor = vide.source(false)

	--[[ Follows the selected folders and models, and their overrides, into `selected`. ]]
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

			for _, instance in vide.untrack(picked) do
				if instance.Parent and (instance:IsA("Folder") or instance:IsA("Model")) then
					table.insert(found, instance)
					table.insert(watched, instance:GetAttributeChangedSignal(Override.Attribute):Connect(queue))
					table.insert(watched, instance:GetPropertyChangedSignal("Name"):Connect(queue))
					table.insert(watched, instance.AncestryChanged:Connect(queue))
				end
			end

			skipped(#vide.untrack(picked) - #found)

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

		vide.effect(function()
			picked()
			moved = true
			queue()
		end)

		vide.cleanup(function()
			live = false

			for _, connection in watched do
				connection:Disconnect()
			end

			height(0)
		end)

		update()
	end

	--[[
		@param value string? -- the override's part, Override.THEME, or nil for none
		@param theme string? -- what the theme gives for it
		@param auto boolean -- whether the item has no custom look
		@return Part
	]]
	local function part(value: string?, theme: string?, auto: boolean): Part
		if auto or value == THEME then
			return { Source = "Theme", Value = theme, Theme = theme }
		end

		return { Source = if value then "Custom" else "None", Value = value, Theme = theme }
	end

	--[[ @return { Look } -- each selected item's current look, with the theme the place uses ]]
	local looks = vide.derive(function(): { Look }
		local library = Store.Library(store)
		local applied = store.Applied()
		local out = {}

		library.Active = if applied ~= "" then applied else "Default"

		for _, instance in selected() do
			local override = Override.Parse(instance:GetAttribute(Override.Attribute))
			local rule = Library.Match(library, instance.Name)
			local auto = override.Kind ~= "Custom"

			table.insert(out, {
				Instance = instance,
				Managed = override.Kind ~= "Off",
				Icon = part(override.Icon, rule and rule.Icon, auto),
				Hex = part(override.Hex, rule and rule.Hex, auto),
			})
		end

		return out
	end)

	--[[ @return { Look } -- the looks of the items an edit may change: the managed ones ]]
	local function editable(): { Look }
		local out = {}

		for _, look in looks() do
			if look.Managed then
				table.insert(out, look)
			end
		end

		return out
	end

	--[[
		@param key string -- "Icon" or "Hex"
		@return Part? -- the part every managed item shows, nil when there are none
		@return boolean -- true when they differ
	]]
	local function shared(key: string): (Part?, boolean)
		local all = editable()
		local first: Part? = if all[1] then (all[1] :: any)[key] else nil

		for _, look in all do
			local now: Part = (look :: any)[key]

			if first and (now.Source ~= first.Source or now.Value ~= first.Value) then
				return first, true
			end
		end

		return first, false
	end

	--[[ @return boolean -- whether no selected item is managed, which greys the icon and colour rows ]]
	local function unmanaged(): boolean
		return #editable() == 0
	end

	--[[ @return boolean -- whether a folder is selected; only folders take a tint ]]
	local function hasFolder(): boolean
		for _, instance in selected() do
			if instance:IsA("Folder") then
				return true
			end
		end

		return false
	end

	--[[ @return boolean -- whether the colour row is greyed ]]
	local function noTint(): boolean
		return unmanaged() or not hasFolder()
	end

	--[[ @return string -- the class icon of the first selected item ]]
	local function classIcon(): string
		local first = selected()[1]

		return if first then classIcons[first.ClassName] or classIcons.Folder else ""
	end

	--[[ Sets one part on every managed item selected; nil keeps that part, "" sets none. ]]
	local function setPart(icon: string?, hex: string?)
		local targets = {}

		for _, look in vide.untrack(editable) do
			table.insert(targets, look.Instance)
		end

		actions.SetOverride(targets, "Custom", icon, hex)
	end

	--[[ Commits a typed hex: a new colour writes it, "none" (or a blank, unless mixed) clears it. ]]
	local function commitHex(text: string)
		if vide.untrack(noTint) then
			return
		end

		local now, mixed = vide.untrack(function()
			return shared("Hex")
		end)
		local value = if now then now.Value else nil
		local parsed = Hex.Parse(text)
		local blank = string.match(text, "^%s*$") ~= nil
		local cleared = string.lower(text) == "none" or (blank and not mixed)

		-- focus leaving without a change writes nothing, so it adds no undo step
		if parsed and (parsed ~= value or mixed) then
			setPart(nil, parsed)
		elseif cleared and (value ~= nil or mixed) then
			setPart(nil, "")
		end
	end

	--[[
		@param key string -- "Icon" or "Hex"
		@return TextLabel -- where the part comes from: Theme, Custom, None or Mixed
	]]
	local function tag(key: string): any
		return create("TextLabel")({
			Size = UDim2.fromOffset(0, Style.Height.Inline),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Text = function()
				local now, mixed = shared(key)

				return if mixed then "Mixed" elseif now then now.Source else ""
			end,
			TextColor3 = FAINT,
			TextSize = Style.Size.Caption,
			Font = Enum.Font.BuilderSans,
			LayoutOrder = 3,
			Hint.On(function()
				local now, mixed = shared(key)
				local applied = store.Applied()

				if mixed then
					return "The selected items differ"
				elseif now and now.Source == "Custom" then
					return "Set here for this item; the arrow puts back the theme's"
				end

				return if applied == ""
					then "No theme is applied yet, so the theme gives nothing"
					else `From the applied theme, {Library.DisplayName(applied)}`
			end),
		})
	end

	--[[
		@param key string -- "Icon" or "Hex"
		@param describe (string?) -> string -- names the theme's value for the hint
		@return TextButton -- the arrow that puts the part back to the theme's, shown while one is custom
	]]
	local function reset(key: string, describe: (string?) -> string): any
		return create("TextButton")({
			Size = UDim2.fromOffset(Style.Height.Inline, Style.Height.Inline),
			BackgroundTransparency = 1,
			Text = "",
			LayoutOrder = 4,
			Visible = function()
				for _, look in editable() do
					if (look :: any)[key].Source ~= "Theme" then
						return true
					end
				end

				return false
			end,
			Activated = function()
				if key == "Icon" then
					setPart(THEME, nil)
				else
					setPart(nil, THEME)
				end
			end,
			Hint.On(function()
				local all = editable()
				local theme: string? = if all[1] then (all[1] :: any)[key].Theme else nil

				for _, look in all do
					if (look :: any)[key].Theme ~= theme then
						return "Back to theme"
					end
				end

				return `Back to theme ({describe(theme)})`
			end),
			Icon("Refresh", {
				Size = UDim2.fromOffset(Style.Icon.S, Style.Icon.S),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				ImageColor3 = DIM,
			}),
		})
	end

	--[[
		@param name string
		@param children { any }
		@param greyed () -> boolean
		@param hint (string | () -> string)?
		@return Frame -- one property row: its name in the label column, then its controls
		The row's hint sits on the name only, so each control keeps its own hint.
	]]
	local function property(name: string, children: { any }, greyed: () -> boolean, hint: any?): any
		table.insert(
			children,
			1,
			create("TextLabel")({
				Size = UDim2.fromOffset(LABEL_WIDTH, Style.Height.Inline),
				BackgroundTransparency = 1,
				Text = name,
				TextColor3 = function()
					return if greyed() then Style.Off else DIM
				end,
				TextSize = Style.Size.Body,
				Font = Enum.Font.BuilderSansMedium,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = 0,
				if hint then Hint.On(hint) else nil,
			})
		)
		table.insert(children, list(Style.Space.M, true))

		return create("Frame")({
			Size = UDim2.new(1, 0, 0, Style.Height.Inline),
			BackgroundTransparency = 1,
			LayoutOrder = Kit.NextOrder(),
			table.unpack(children),
		})
	end

	trackSelection()

	-- a greyed row keeps no picker open
	vide.effect(function()
		if unmanaged() then
			pickingIcon(false)
		end

		if noTint() then
			pickingColor(false)
		end
	end)

	--[[ @return string? -- the icon the picker outlines: the shown one, "" while they differ ]]
	local function shownIcon(): string?
		local now, mixed = shared("Icon")

		return if mixed then "" elseif now then now.Value else nil
	end

	--[[ @return Frame -- the icon row: preview, name, source and reset ]]
	local function iconRow(): any
		--[[ Opens or closes the picker. ]]
		local function open()
			if not vide.untrack(unmanaged) then
				pickingColor(false)
				pickingIcon(not pickingIcon())
			end
		end

		return property("Icon", {
			create("TextButton")({
				Size = UDim2.fromOffset(Style.Height.Inline, Style.Height.Inline),
				BackgroundColor3 = FIELD,
				Text = function()
					local _, mixed = shared("Icon")

					return if mixed and not unmanaged() then MIXED else ""
				end,
				TextColor3 = DIM,
				TextSize = Style.Size.Body,
				Font = Enum.Font.BuilderSansMedium,
				LayoutOrder = 1,
				Activated = open,
				Hint.On("Pick an icon"),
				corner(Style.Radius.S),
				Kit.Stroke(function()
					return if pickingIcon() then ACCENT else Style.InputStroke
				end),
				create("ImageLabel")({
					Size = UDim2.fromOffset(Style.Icon.M, Style.Icon.M),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					BackgroundTransparency = 1,
					ImageTransparency = function()
						return if unmanaged() then 0.5 else 0
					end,
					Image = function()
						local now, mixed = shared("Icon")

						if unmanaged() or not now or not now.Value then
							return if mixed then "" else classIcon()
						end

						return if mixed then "" else Rules.IconUri(now.Value)
					end,
				}),
			}),
			create("TextButton")({
				Size = UDim2.fromOffset(0, Style.Height.Inline),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				Text = function()
					local now, mixed = shared("Icon")
					return if mixed
						then MIXED
						elseif now and now.Value then Themes.IconName(now.Value)
						elseif #selected() > 0 then "Studio icon"
						else "None"
				end,
				TextColor3 = function()
					return if unmanaged() then Style.Off else Style.Text
				end,
				TextSize = Style.Size.Body,
				Font = Enum.Font.BuilderSans,
				LayoutOrder = 2,
				Activated = open,
			}),
			tag("Icon"),
			reset("Icon", function(theme: string?): string
				return if theme then Themes.IconName(theme) else "no icon"
			end),
		}, unmanaged)
	end

	--[[ @return string -- what the hex box shows: the shown tint, "none", or blank while they differ ]]
	local function hexText(): string
		local now, mixed = shared("Hex")

		return if mixed then "" elseif now and now.Value then "#" .. now.Value else "none"
	end

	--[[ @return Frame -- the colour row: swatch, hex box, source and reset ]]
	local function colorRow(): any
		return property(
			"Colour",
			{
				create("TextButton")({
					Size = UDim2.fromOffset(Style.Height.Inline, Style.Height.Inline),
					BackgroundColor3 = function()
						local now, mixed = shared("Hex")

						return Color3.fromRGB(Hex.ToRgb(if now and now.Value and not mixed then now.Value else NO_TINT))
					end,
					BackgroundTransparency = function()
						return if noTint() then 0.6 else 0
					end,
					Text = function()
						local _, mixed = shared("Hex")

						return if mixed and not noTint() then MIXED else ""
					end,
					TextColor3 = DIM,
					TextSize = Style.Size.Body,
					LayoutOrder = 1,
					Activated = function()
						if not noTint() then
							pickingIcon(false)
							pickingColor(not pickingColor())
						end
					end,
					corner(Style.Radius.S),
					Kit.Stroke(function()
						return if pickingColor() then ACCENT else Style.InputStroke
					end),
				}),
				create("TextBox")({
					Size = UDim2.fromOffset(Style.HexWidth, Style.Height.Inline),
					BackgroundColor3 = FIELD,
					Text = hexText,
					PlaceholderText = "mixed",
					PlaceholderColor3 = FAINT,
					TextColor3 = function()
						return if noTint() then Style.Off else Style.Text
					end,
					TextEditable = function()
						return not noTint()
					end,
					TextSize = Style.Size.Body,
					Font = Enum.Font.BuilderSans,
					ClearTextOnFocus = false,
					ClipsDescendants = true,
					LayoutOrder = 2,
					corner(Style.Radius.S),
					vide.action(function(instance: Instance)
						local box = instance :: TextBox
						local stroke = Instance.new("UIStroke")

						stroke.Color = Style.InputStroke
						stroke.Parent = box
						-- on the box's own signals, so Destroy of the box ends them
						box.Focused:Connect(function()
							stroke.Color = ACCENT
						end)
						box.FocusLost:Connect(function()
							stroke.Color = Style.InputStroke
							commitHex(box.Text)
							box.Text = vide.untrack(hexText)
						end)
					end),
				}),
				tag("Hex"),
				reset("Hex", function(theme: string?): string
					return if theme then "#" .. theme else "no tint"
				end),
			},
			noTint,
			function()
				return if hasFolder() then "" else "Only folders can be tinted"
			end
		)
	end

	--[[ @return string -- "On", "Off" or "Mixed": whether Apply may set the selected items ]]
	local function managedState(): string
		local on = #editable()

		return if on == #looks() then "On" elseif on == 0 then "Off" else "Mixed"
	end

	--[[ Ticks or unticks Managed: off opts everything out, on brings back the opted-out ones. ]]
	local function toggleManaged()
		if vide.untrack(managedState) == "On" then
			actions.SetOverride(vide.untrack(selected), "Off")

			return
		end

		local off = {}

		for _, look in vide.untrack(looks) do
			if not look.Managed then
				table.insert(off, look.Instance)
			end
		end

		actions.SetOverride(off, "Auto")
	end

	--[[ @return Frame -- the Managed row: a tri-state checkbox; the name and the box share one hint ]]
	local function managedRow(): any
		local hint = "Off: Apply leaves it with Studio's icon and keeps any custom look for later"

		return property("Styled", {
			create("TextButton")({
				Size = UDim2.fromOffset(CHECK, CHECK),
				BackgroundColor3 = function()
					return if managedState() == "On" then Style.AccentStrong else FIELD
				end,
				Text = function()
					return if managedState() == "Mixed" then MIXED else ""
				end,
				TextColor3 = Style.Text,
				TextSize = Style.Size.Caption,
				Font = Enum.Font.BuilderSansBold,
				AutoButtonColor = false,
				LayoutOrder = 1,
				Activated = toggleManaged,
				corner(Style.Radius.S),
				Kit.Stroke(function()
					return if managedState() == "On" then Style.AccentStrong else Style.InputStroke
				end),
				Icon("Check", {
					Size = UDim2.fromOffset(CHECK - 2, CHECK - 2),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					ImageColor3 = Style.White,
					Visible = function()
						return managedState() == "On"
					end,
				}),
				Hint.On(hint),
			}),
		}, function()
			return false
		end, hint)
	end

	local dragging = vide.source(false)
	local pane: GuiObject? = nil

	--[[ @param input InputObject -- sets the pane's share from the pointer's height ]]
	local function drag(input: InputObject)
		local page = if pane then pane.Parent :: GuiObject? else nil

		if not page or input.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end

		local bottom = page.AbsolutePosition.Y + page.AbsoluteSize.Y
		local share = (bottom - input.Position.Y) / math.max(page.AbsoluteSize.Y, 1)

		store.PaneShare(math.clamp(share, MIN_SHARE, MAX_SHARE))
	end

	--[[ @param press InputObject -- the mouse press on the grip; its release ends the drag and saves the size ]]
	local function startDrag(press: InputObject)
		local watch: RBXScriptConnection

		dragging(true)
		watch = press.Changed:Connect(function()
			if press.UserInputState == Enum.UserInputState.End then
				watch:Disconnect()
				dragging(false)
				Store.Save(store)
			end
		end)
	end

	return create("Frame")({
		Size = function()
			return UDim2.fromScale(1, store.PaneShare())
		end,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		BackgroundColor3 = Style.Card,
		BorderSizePixel = 0,
		Visible = function()
			return #selected() > 0
		end,
		create("UISizeConstraint")({ MinSize = Vector2.new(0, MIN_HEIGHT) }),
		vide.action(function(instance: Instance)
			local frame = instance :: GuiObject

			pane = frame

			local function update()
				width(frame.AbsoluteSize.X)
				height(if frame.Visible then frame.AbsoluteSize.Y else 0)
			end

			frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
			frame:GetPropertyChangedSignal("Visible"):Connect(update)
			update()
		end),
		create("Frame")({
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = function()
				return if dragging() then ACCENT else Style.Divider
			end,
			BorderSizePixel = 0,
		}),
		create("TextButton")({
			Size = UDim2.new(1, 0, 0, GRIP),
			Position = UDim2.fromOffset(0, -GRIP / 2),
			BackgroundTransparency = 1,
			Text = "",
			ZIndex = 2,
			InputBegan = function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.MouseButton1 then
					startDrag(input)
				end
			end,
			Hint.On("Drag to resize"),
		}),
		-- while dragging, a cover over the whole page keeps the pointer's moves coming here
		create("TextButton")({
			Size = UDim2.new(1, 0, 0, 10000),
			Position = UDim2.fromOffset(0, -5000),
			BackgroundTransparency = 1,
			Text = "",
			ZIndex = 3,
			Visible = dragging,
			InputChanged = drag,
		}),
		create("TextLabel")({
			Size = UDim2.new(1, -Style.Space.M * 2, 0, 28),
			Position = UDim2.fromOffset(Style.Space.M, 4),
			BackgroundTransparency = 1,
			Text = function()
				local all = selected()
				local models = false

				for _, instance in all do
					models = models or instance:IsA("Model")
				end

				local name = if #all == 1 then all[1].Name else `{#all} {if models then "items" else "folders"}`

				return if skipped() > 0 then `{name} · {skipped()} skipped` else name
			end,
			TextColor3 = Style.Text,
			TextSize = Style.Size.Row,
			Font = Enum.Font.BuilderSansBold,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Hint.On(function()
				return if skipped() > 0 then "Only folders and models take a look; services are skipped" else ""
			end),
		}),
		create("ScrollingFrame")({
			Size = UDim2.new(1, 0, 1, -34),
			Position = UDim2.fromOffset(0, 34),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.fromScale(0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 4,
			ScrollBarImageColor3 = Style.ScrollBar,
			padding(Style.Space.M, Style.Space.S),
			list(Style.Space.S),
			iconRow(),
			colorRow(),
			managedRow(),
			vide.show(pickingIcon, function()
				return Kit.Own(IconPicker(shownIcon, function(id: string?)
					setPart(id or "", nil)
					pickingIcon(false)
				end))
			end),
			vide.show(pickingColor, function()
				return Kit.Own(ColorWheel(
					function()
						local now, mixed = shared("Hex")

						return if now and now.Value and not mixed then now.Value else "FFFFFF"
					end,
					function(colour)
						setPart(nil, colour)
					end,
					Kit.NextOrder(),
					function()
						setPart(nil, "")
					end
				))
			end),
		}),
	})
end

return OverridePane
