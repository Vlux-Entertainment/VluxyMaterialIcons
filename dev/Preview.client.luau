--[[
	Dev-only play-test harness: `default.project.json` puts this LocalScript in StarterPlayerScripts
	and a copy of the source in ReplicatedStorage.VMI_PreviewSource, so pressing Play shows the panel.
	It mounts at the plugin's size (545 wide, full height) with a fake plugin; Apply and Save print.
	Theme: set the attribute `Theme` ("Dark" or "Light") on this script, or `VMI_Theme` on ReplicatedStorage,
	before Play; it is read once, before any Ui module loads. Default Dark.
	The real plugin never does this: `plugin.project.json` builds only `src`.
]]
local root = game:GetService("ReplicatedStorage"):WaitForChild("VMI_PreviewSource", 10)
require(root.Ui.Style).Use(
	(script:GetAttribute("Theme") or game:GetService("ReplicatedStorage"):GetAttribute("VMI_Theme") or "Dark") :: string
)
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
local function say(...)
	print("[VMI preview]", ...)
end
-- stubs match FolderTint and PlaceConfig: they print, report success and call the done callbacks
local tint = {
	Apply = function(name, styled, done)
		say("Apply", name)
		if styled then
			styled(12)
		end
		if done then
			done()
		end
	end,
	Refresh = function(targets, name, done)
		say("Refresh", #targets, name)
		if done then
			done()
		end
		return true
	end,
	Destroy = function() end,
}
local function ok(label)
	return function(...)
		say(label, ...)
		return true
	end
end
local place = {
	Share = ok("Share"),
	Unshare = ok("Unshare"),
	RenameShared = ok("RenameShared"),
	SetApplied = ok("SetApplied"),
	Batch = function(_, run)
		run()
		return true
	end,
	Destroy = function() end,
}
place.Raw = place
local actions = require(root.Services.ThemeActions).new(store, place :: any, tint :: any)
require(root.Ui.Panel)(store, actions, host :: any)
_G.VMI = { store = store, actions = actions }
