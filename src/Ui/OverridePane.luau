--!strict
--# selene: allow(mixed_table)

--[=[
	The Folders page's properties pane, pinned under the tree while Studio's selection holds folders or
	models: Auto / Custom / Off, a custom icon and colour, and what the theme would give. A change
	writes only its own part to everything selected, as one undo step.

	@class OverridePane
]=]

local ColorWheel = require("./ColorWheel")
local Hex = require("../Pure/Hex")
local Hint = require("./Hint")
local IconPicker = require("./IconPicker")
local Kit = require("./Kit")
local Library = require("../Pure/Library")
local Override = require("../Pure/Override")
local Rules = require("../Pure/Rules")
local Store = require("../State/Store")
local Style = require("./Style")
local ThemeActions = require("../Services/ThemeActions")
local vide = require("../Packages/vide")

local create = vide.create :: any
local Selection = game:GetService("Selection")

local FIELD = Style.Field
local HEADER = Style.Header
local DIM = Style.TextDim
local FAINT = Style.TextFaint
local ACCENT = Style.Accent
local SHARE = 0.25
local MIN_HEIGHT = 170
local LABEL_WIDTH = 84
local NO_TINT = "2A2C32"

local corner = Kit.Corner
local padding = Kit.Padding
local list = Kit.List

--[=[
	Builds the pane. It follows Studio's selection at most once a frame and ends its connections
	with the current vide scope.

	@param store Store.Store
	@param actions ThemeActions.ThemeActions
	@param height vide.Source<number> -- gets the pane's height, 0 while it is hidden
	@return Frame -- anchored to the bottom of its parent
]=]
local function OverridePane(store: Store.Store, actions: ThemeActions.ThemeActions, height: any): any
	local selected = vide.source({} :: { Instance })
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

			height(0)
		end)

		update()
	end

	--[[ @return { Override.Override } -- the override of each selected item ]]
	local function overrides(): { Override.Override }
		local found = {}

		for _, instance in selected() do
			table.insert(found, Override.Parse(instance:GetAttribute(Override.Attribute)))
		end

		return found
	end

	--[[
		@param read (Override.Override) -> string?
		@return string? -- the value every selected item shares
		@return boolean -- true when they differ
	]]
	local function shared(read: (Override.Override) -> string?): (string?, boolean)
		local all = overrides()
		local first = if all[1] then read(all[1]) else nil

		for _, override in all do
			if read(override) ~= first then
				return nil, true
			end
		end

		return first, false
	end

	--[[ @return string? -- the selection's common kind, nil when mixed ]]
	local function kind(): string?
		return (shared(function(override)
			return override.Kind
		end))
	end

	--[[ @return string?, boolean -- the common custom icon, and whether the icons differ ]]
	local function icon(): (string?, boolean)
		return shared(function(override)
			return override.Icon
		end)
	end

	--[[ @return string?, boolean -- the common custom tint, and whether the tints differ ]]
	local function hex(): (string?, boolean)
		return shared(function(override)
			return override.Hex
		end)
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

	--[[ Sets the given part of everything selected. ]]
	local function setOverride(newKind: string, newIcon: string?, newHex: string?)
		actions.SetOverride(vide.untrack(selected), newKind, newIcon, newHex)
	end

	--[[ @return Rules.Rule?, boolean -- the rule the applied (else picked) theme gives all, and whether they differ ]]
	local function themeGives(): (Rules.Rule?, boolean)
		local library = Store.Library(store)
		local applied = store.Applied()

		library.Active = if applied ~= "" then applied else library.Active

		local all = selected()
		local first = if all[1] then Library.Match(library, all[1].Name) else nil

		for _, instance in all do
			if Library.Match(library, instance.Name) ~= first then
				return nil, true
			end
		end

		return first, false
	end

	--[[ @return TextButton -- one segment of Auto / Custom / Off; lit only when all share it ]]
	local function segment(name: string, hint: string): any
		local function on(): boolean
			return kind() == name
		end

		return Kit.Button({
			Text = name,
			Hint = hint,
			Width = Style.ApplyWidth,
			Color = function()
				return if on() then Style.AccentStrong else HEADER
			end,
			TextColor = function()
				return if on() then Style.White else DIM
			end,
			Activated = function()
				setOverride(name)
			end,
		})
	end

	--[[
		@param name string
		@param children { any }
		@param visible (() -> boolean)?
		@return Frame -- one property row: its name in the label column, then its controls
	]]
	local function property(name: string, children: { any }, visible: (() -> boolean)?): any
		table.insert(
			children,
			1,
			create("TextLabel")({
				Size = UDim2.fromOffset(LABEL_WIDTH, Style.Height.Inline),
				BackgroundTransparency = 1,
				Text = name,
				TextColor3 = DIM,
				TextSize = Style.Size.Body,
				Font = Enum.Font.BuilderSansMedium,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = 0,
			})
		)
		table.insert(children, list(Style.Space.M, true))

		return create("Frame")({
			Size = UDim2.new(1, 0, 0, Style.Height.Inline),
			BackgroundTransparency = 1,
			LayoutOrder = Kit.NextOrder(),
			Visible = visible or true,
			table.unpack(children),
		})
	end

	--[[ @return Frame -- a row of controls sized to its content ]]
	local function group(children: { any }): any
		table.insert(children, list(Style.Space.M, true))

		return create("Frame")({
			Size = UDim2.fromOffset(0, Style.Height.Inline),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			LayoutOrder = Kit.NextOrder(),
			table.unpack(children),
		})
	end

	--[[ Commits a typed hex: a new colour writes it, "none" (or a blank, unless mixed) clears it. ]]
	local function commitHex(text: string)
		local now, mixed = vide.untrack(hex)
		local parsed = Hex.Parse(text)
		local blank = string.match(text, "^%s*$") ~= nil
		local cleared = string.lower(text) == "none" or (blank and not mixed)

		-- focus leaving without a change writes nothing, so it adds no undo step
		if parsed and (parsed ~= now or mixed) then
			setOverride("Custom", nil, parsed)
		elseif cleared and (now ~= nil or mixed) then
			setOverride("Custom", nil, "")
		end
	end

	trackSelection()

	--[[ @return TextButton -- the icon preview that opens the picker ]]
	local function iconButton(): any
		return create("TextButton")({
			Size = UDim2.fromOffset(Style.Height.Inline, Style.Height.Inline),
			BackgroundColor3 = FIELD,
			Text = function()
				local _, mixed = icon()

				return if mixed then "—" else ""
			end,
			TextColor3 = DIM,
			TextSize = Style.Size.Body,
			Font = Enum.Font.BuilderSansMedium,
			LayoutOrder = 1,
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
		})
	end

	--[[ @return TextLabel -- what the icon row says beside its preview ]]
	local function iconNote(): any
		return create("TextLabel")({
			Size = UDim2.fromOffset(0, Style.Height.Inline),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Text = function()
				local id, mixed = icon()

				return if mixed then "Mixed" elseif id then "Click to change" else "None"
			end,
			TextColor3 = FAINT,
			TextSize = Style.Size.Caption,
			Font = Enum.Font.BuilderSans,
			LayoutOrder = 2,
		})
	end

	return create("Frame")({
		Size = UDim2.fromScale(1, SHARE),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		BackgroundColor3 = Style.Card,
		BorderSizePixel = 0,
		Visible = function()
			return #selected() > 0
		end,
		create("UISizeConstraint")({ MinSize = Vector2.new(0, MIN_HEIGHT) }),
		vide.action(function(instance: Instance)
			local pane = instance :: GuiObject

			local function update()
				width(pane.AbsoluteSize.X)
				height(if pane.Visible then pane.AbsoluteSize.Y else 0)
			end

			pane:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
			pane:GetPropertyChangedSignal("Visible"):Connect(update)
			update()
		end),
		create("Frame")({
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = Style.Divider,
			BorderSizePixel = 0,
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

				return if #all == 1 then all[1].Name else `{#all} {if models then "items" else "folders"}`
			end,
			TextColor3 = Style.Text,
			TextSize = Style.Size.Row,
			Font = Enum.Font.BuilderSansBold,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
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
			property("State", {
				group({
					segment("Auto", "Use the theme"),
					segment("Custom", "Give these their own icon or colour"),
					segment("Off", "Apply never changes these"),
				}),
			}),
			property("Icon", { iconButton(), iconNote() }),
			property("Colour", {
				create("TextButton")({
					Size = UDim2.fromOffset(Style.Height.Inline, Style.Height.Inline),
					BackgroundColor3 = function()
						return Color3.fromRGB(Hex.ToRgb(hex() or NO_TINT))
					end,
					Text = "",
					LayoutOrder = 1,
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
				Kit.Field(function()
					local now, mixed = hex()

					return if mixed then "" elseif now then "#" .. now else "none"
				end, Style.HexWidth, commitHex, "mixed"),
			}, hasFolder),
			property("Theme gives", {
				create("Frame")({
					Size = UDim2.fromOffset(Style.Height.Inline, Style.Height.Inline),
					BackgroundColor3 = function()
						local rule = themeGives()

						return Color3.fromRGB(Hex.ToRgb(if rule and rule.Hex then rule.Hex else NO_TINT))
					end,
					BackgroundTransparency = 0.3,
					LayoutOrder = 1,
					Visible = function()
						return (themeGives()) ~= nil
					end,
					corner(Style.Radius.S),
					create("ImageLabel")({
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						ImageTransparency = 0.3,
						Image = function()
							local rule = themeGives()

							return if rule and rule.Icon then Rules.IconUri(rule.Icon) else ""
						end,
					}),
				}),
				create("TextLabel")({
					Size = UDim2.fromOffset(0, Style.Height.Inline),
					AutomaticSize = Enum.AutomaticSize.X,
					BackgroundTransparency = 1,
					Text = function()
						local rule, differ = themeGives()

						return if differ then "Varies" elseif rule then "On Auto" else "Nothing"
					end,
					TextColor3 = FAINT,
					TextSize = Style.Size.Caption,
					Font = Enum.Font.BuilderSans,
					LayoutOrder = 2,
				}),
				Hint.On("What the applied theme would give these on Auto"),
			}),
			vide.show(pickingIcon, function()
				return Kit.Own(IconPicker(function()
					return (icon())
				end, function(id: string?)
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
		}),
	})
end

return OverridePane
