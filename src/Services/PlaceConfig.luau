--!strict

--[=[
	The presets a user chose to save into the place, so every collaborator's plugin offers them. They
	live in one Configuration, `ServerStorage.VluxyMaterialIconsConfig`, as JSON in one attribute.
	Nothing is written until the user presses Save; the service keeps `store.Place` in step with it.

	@class PlaceConfig
]=]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")

local Library = require("../Pure/Library")
local Store = require("../State/Store")
local Themes = require("../Pure/Themes")

local CONFIG_NAME = "VluxyMaterialIconsConfig"
local ATTRIBUTE = "VluxyMaterialIcons_Presets"

--[=[
	@interface PlaceConfig
	@within PlaceConfig
	.Save ({ Themes.Theme }) -> () -- replaces the place's presets, as one undo step
	.Remove () -> () -- deletes the config from the place, as one undo step
	.Destroy () -> ()
]=]
export type PlaceConfig = {
	Save: ({ Themes.Theme }) -> (),
	Remove: () -> (),
	Destroy: () -> (),
}

local PlaceConfig = {}

--[[
	@return Configuration? -- the place's config, if it has one
]]
local function find(): Configuration?
	local config = ServerStorage:FindFirstChild(CONFIG_NAME)

	return if config and config:IsA("Configuration") then config else nil
end

--[[
	@param name string
	@param run () -> ()
	Runs `run` as one undo step.
]]
local function recorded(name: string, run: () -> ())
	local recording = ChangeHistoryService:TryBeginRecording(name)

	run()

	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
end

--[=[
	Starts following the place's config.

	@param store Store.Store
	@return PlaceConfig
]=]
function PlaceConfig.new(store: Store.Store): PlaceConfig
	local connections: { RBXScriptConnection } = {}
	local watched: RBXScriptConnection? = nil

	--[[ Reads the config into `store.Place`; a missing or broken config gives no presets. ]]
	local function read()
		local config = find()
		local raw = if config then config:GetAttribute(ATTRIBUTE) else nil
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(raw :: string)
		end)

		store.Place(Library.LoadPlace(if ok and type(raw) == "string" then decoded else nil))
	end

	--[[ Follows the config's attribute, swapping to a new config when one appears. ]]
	local function watch()
		if watched then
			watched:Disconnect()
			watched = nil
		end

		local config = find()

		if config then
			watched = config:GetAttributeChangedSignal(ATTRIBUTE):Connect(read)
		end

		read()
	end

	local function onChild(child: Instance)
		if child.Name == CONFIG_NAME then
			task.defer(watch)
		end
	end

	table.insert(connections, ServerStorage.ChildAdded:Connect(onChild))
	table.insert(connections, ServerStorage.ChildRemoved:Connect(onChild))
	watch()

	return {
		Save = function(themes)
			recorded("VluxyMaterialIcons: save presets to place", function()
				local config = find() or Instance.new("Configuration")

				config.Name = CONFIG_NAME
				config:SetAttribute(ATTRIBUTE, HttpService:JSONEncode({ Version = 1, Themes = themes }))
				config.Parent = ServerStorage
			end)
		end,
		Remove = function()
			local config = find()

			if config then
				recorded("VluxyMaterialIcons: remove presets from place", function()
					config:Destroy()
				end)
			end
		end,
		Destroy = function()
			if watched then
				watched:Disconnect()
			end

			for _, connection in connections do
				connection:Disconnect()
			end
		end,
	}
end

return PlaceConfig
