--[[
	Panel preview for a play-test, run through Studio MCP `execute_luau`. Not part of the plugin.
	1. Server data model: copy the synced source somewhere the client can see it:
	     local copy = game.ServerStorage.VluxyMaterialIcons:Clone()
	     copy.Name = "VMI_PreviewSource"; copy.Parent = game.ReplicatedStorage
	2. Client data model: run the code below. It mounts the panel at the plugin's size (545 wide,
	   full height, left edge) with a fake plugin, and stubs Apply and Save to place with prints.
	3. Read click targets from AbsolutePosition plus the top-bar inset (GuiService:GetGuiInset();
	   screenshots are scaled), then click with
	   `user_mouse_input`. Stop the play-test to throw it all away.
]]
local root = game:GetService("ReplicatedStorage"):WaitForChild("VMI_PreviewSource", 10)
local gui = Instance.new("ScreenGui")
gui.Name = "VMI_Preview"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- start below the top bar, like the dock widget
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local host = Instance.new("Frame")
host.Name = "Host"
host.Size = UDim2.new(0, 545, 1, 0)
host.BackgroundTransparency = 1
host.Parent = gui
gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")

local saved = {}
local fakePlugin = {
	GetSetting = function(_, key)
		return saved[key]
	end,
	SetSetting = function(_, key, value)
		saved[key] = value
	end,
}
local store = require(root.State.Store).new(fakePlugin :: any)
local tint = {
	Apply = function()
		print("[VMI preview] Apply", store.Active())
	end,
	Destroy = function() end,
}
local place = {
	Save = function(themes)
		print("[VMI preview] Save to place", #themes)
	end,
	Remove = function()
		print("[VMI preview] Remove from place")
	end,
	Destroy = function() end,
}
require(root.Ui.Panel)(store, tint :: any, place :: any, host :: any)
_G.VMI = store
