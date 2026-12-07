--!strict

--[[
	Entry point of the VluxyMaterialIcons plugin. It adds the toolbar buttons and the settings widget,
	makes the tint service, and cleans everything up when the plugin unloads.
]]

local RunService = game:GetService("RunService")

local FolderTint = require("./Services/FolderTint")
local PlaceConfig = require("./Services/PlaceConfig")
local Store = require("./State/Store")
local Style = require("./Ui/Style")
local ThemeActions = require("./Services/ThemeActions")
local Trove = require("./Packages/Trove")

--[[ Picks the palette from Studio's theme before the Ui modules load and read it (`Panel` is required after). ]]
local ok, themeName = pcall(function()
	return (settings() :: any).Studio.Theme.Name :: string
end)
Style.Use(if ok then themeName else "Dark")

local Panel = require("./Ui/Panel")

--[[ Play and run data models get no toolbar, widget or services, so nothing writes into the running game or the plugin settings from there. ]]
if not RunService:IsStudio() or RunService:IsRunning() then
	return
end

local WIDGET_ID = "VluxyMaterialIcons_main"
-- assets/icon.png, uploaded to the Vlux group
local ICON = "rbxassetid://71315213123814"

local trove = Trove.new()
local toolbar = plugin:CreateToolbar("VluxyMaterialIcons")
local button = toolbar:CreateButton("VluxyMaterialIcons", "Open the icon rules", ICON, "Material Icons")

--[[ Every button is made before the dock widget below, which yields, so Studio lists all of them. ]]
local applyButton =
	toolbar:CreateButton("VluxyMaterialIcons_Apply", "Apply the picked theme to every folder and model", ICON, "Apply")

button.ClickableWhenViewportHidden = true
applyButton.ClickableWhenViewportHidden = true

local info = DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Left, false, false, 340, 600, 280, 300)
local widget = plugin:CreateDockWidgetPluginGuiAsync(WIDGET_ID, info)

widget.Title = "Vluxy Material Icons"
widget.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local store = Store.new(plugin)
local tint = FolderTint.new(store)

trove:Add(tint.Destroy)
local place = PlaceConfig.new(store)

trove:Add(place.Destroy)
local actions = ThemeActions.new(store, place, tint)

-- writes rule edits still waiting for the place when the plugin unloads
trove:Add(actions.Destroy)
trove:Add(Panel(store, actions, widget))

trove:Connect(button.Click, function()
	widget.Enabled = not widget.Enabled
end)
trove:Connect(widget:GetPropertyChangedSignal("Enabled"), function()
	button:SetActive(widget.Enabled)
end)
button:SetActive(widget.Enabled)

trove:Connect(applyButton.Click, actions.Apply)

plugin.Unloading:Once(function()
	trove:Destroy()
end)
