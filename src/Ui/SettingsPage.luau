--!strict
--# selene: allow(mixed_table)

--[=[
	The settings page the gear opens: one card of setting rows. Add a setting by adding a row to
	`rows`.

	@class SettingsPage
]=]

local Controls = require("./Controls")
local Kit = require("./Kit")
local Store = require("../State/Store")
local Style = require("./Style")
local vide = require("../Packages/vide")

local create = vide.create :: any

--[=[
	@within SettingsPage
	@param store Store.Store
	@return ScrollingFrame -- fills its parent
]=]
local function SettingsPage(store: Store.Store): any
	--[[ Saves the settings after any change. ]]
	local function save()
		Store.Save(store)
	end

	local rows = {
		Controls.Toggle({
			Label = "Style inside packages",
			Hint = "Off skips Wally Packages, _Index and Roblox packages",
			Value = store.Packages,
			Changed = save,
		}),
		Controls.Toggle({
			Label = "Style models",
			Hint = "Off gives icons to folders only and puts models' own icons back",
			Value = store.Models,
			Changed = save,
		}),
	}

	local children = {}

	for index, control in rows do
		table.insert(
			children,
			create("Frame")({
				Size = UDim2.new(1, 0, 0, Kit.RowHeight),
				BackgroundTransparency = 1,
				LayoutOrder = index,
				if index > 1 then Kit.Divider() else nil,
				create("Frame")({
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Kit.Padding(Style.Space.M, 0),
					control,
				}),
			})
		)
	end

	return create("ScrollingFrame")({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromScale(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = Style.ScrollBar,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		create("Frame")({
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Kit.Padding(Style.Space.M, Style.Space.M),
			create("Frame")({
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = Style.Card,
				ClipsDescendants = true,
				Kit.Corner(Style.Radius.L),
				Kit.Stroke(),
				Kit.List(0),
				table.unpack(children),
			}),
		}),
	})
end

return SettingsPage
