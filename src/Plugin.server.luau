--!strict

--[[
	Entry point of the VluxyMaterialIcons plugin. It adds the toolbar buttons and the settings widget,
	starts the tint service, and cleans everything up when the plugin unloads.
]]

local RunService = game:GetService("RunService")

local FolderTint = require("./Services/FolderTint")
local Panel = require("./Ui/Panel")
local Store = require("./State/Store")
local Trove = require("./Packages/Trove")
local vide = require("./Packages/vide")

if not RunService:IsStudio() then
	return
end

local WIDGET_ID = "VluxyMaterialIcons_main"

local trove = Trove.new()
local toolbar = plugin:CreateToolbar("VluxyMaterialIcons")
local button = toolbar:CreateButton("VluxyMaterialIcons", "Open the icon rules", "", "Material Icons")

--[[ Every button is made before the dock widget below, which yields, so Studio lists all of them. ]]
local tintButton = toolbar:CreateButton("VluxyMaterialIcons_Tint", "Icons and tints on or off", "", "On/Off")
local reapplyButton =
	toolbar:CreateButton("VluxyMaterialIcons_Reapply", "Update every folder and model again", "", "Reapply")

button.ClickableWhenViewportHidden = true
tintButton.ClickableWhenViewportHidden = true
reapplyButton.ClickableWhenViewportHidden = true

local info = DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Left, false, false, 340, 600, 280, 300)
local widget = plugin:CreateDockWidgetPluginGuiAsync(WIDGET_ID, info)

widget.Title = "Vluxy Material Icons"

local store = Store.new(plugin)
local tint = FolderTint.new(store)

trove:Add(tint.Destroy)
trove:Add(Panel(store, tint, widget))

trove:Connect(button.Click, function()
	widget.Enabled = not widget.Enabled
end)
trove:Connect(widget:GetPropertyChangedSignal("Enabled"), function()
	button:SetActive(widget.Enabled)
end)
button:SetActive(widget.Enabled)

trove:Connect(tintButton.Click, function()
	tint.Enabled(not vide.untrack(tint.Enabled))
end)
trove:Connect(reapplyButton.Click, tint.Reapply)
trove:Add(vide.root(function()
	vide.effect(function()
		tintButton:SetActive(tint.Enabled())
	end)
end))

plugin.Unloading:Once(function()
	trove:Destroy()
end)
