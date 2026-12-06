--!strict

--[=[
	What a team shares through the place: the custom themes users chose to share, and the theme the
	place was last styled with. Both live in one Configuration, `ServerStorage.VluxyMaterialIconsConfig`,
	as JSON in one attribute, written only by Share and Apply. The service keeps the store in step.

	@class PlaceConfig
]=]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")

local Library = require("../Pure/Library")
local Store = require("../State/Store")
local Themes = require("../Pure/Themes")
local vide = require("../Packages/vide")

local CONFIG_NAME = "VluxyMaterialIconsConfig"
local ATTRIBUTE = "VluxyMaterialIcons_Presets"

--[=[
	@interface PlaceConfig
	@within PlaceConfig
	.Save ({ Themes.Theme }) -> () -- replaces the place's shared themes, as one undo step
	.Remove () -> () -- stops sharing every theme, as one undo step
	.SetApplied (name: string, owner: number) -> () -- records the theme the place was styled with;
		owner is the sharer's id for a custom theme, 0 for a built-in one
	.Destroy () -> ()
]=]
export type PlaceConfig = {
	Save: ({ Themes.Theme }) -> (),
	Remove: () -> (),
	SetApplied: (string, number) -> (),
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
	local first = true

	--[[ @return { [string]: any } -- the config's decoded JSON, or an empty table ]]
	local function decoded(): { [string]: any }
		local config = find()
		local raw = if config then config:GetAttribute(ATTRIBUTE) else nil
		local ok, value = pcall(function()
			return HttpService:JSONDecode(raw :: string)
		end)

		return if ok and type(raw) == "string" and type(value) == "table" then value else {}
	end

	--[[
		Reads the config into the store: the shared themes, and the theme the place was last styled
		with. On the first read that theme is also picked, so a teammate opens on what the place uses.
	]]
	local function read()
		local data = decoded()
		local themes = Library.LoadPlace(data)

		store.Place(themes)

		if data.Applied == "" then
			store.Applied("")
		elseif type(data.Applied) == "string" then
			local name: string? = data.Applied
			local owner = data.AppliedOwner

			if not Themes.FindBuiltin(data.Applied) then
				local mine = false

				for _, theme in vide.untrack(store.Custom) do
					mine = mine or theme.Name == data.Applied
				end

				if not (mine and owner == store.Me) then
					local shared = false

					for _, theme in themes do
						shared = shared or (theme.Name == data.Applied .. " (place)" and theme.Owner == owner)
					end

					name = if shared then data.Applied .. " (place)" else nil -- gone: name nothing
				end
			end

			store.Applied(name or "")

			if first and name then
				store.Active(name)
			end
		end

		first = false
	end

	--[[ Merges `patch` into the config as one undo step, making the config when there is none. ]]
	local function write(label: string, patch: { [string]: any })
		recorded(label, function()
			local data = decoded()

			for key, value in patch do
				data[key] = value
			end

			data.Version = 1

			local config = find() or Instance.new("Configuration")

			config.Name = CONFIG_NAME
			config:SetAttribute(ATTRIBUTE, HttpService:JSONEncode(data))
			config.Parent = ServerStorage
		end)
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
			write("VluxyMaterialIcons: share themes", { Themes = themes })
		end,
		Remove = function()
			write("VluxyMaterialIcons: stop sharing", { Themes = {} })
		end,
		SetApplied = function(name, owner)
			write("VluxyMaterialIcons: record applied theme", { Applied = name, AppliedOwner = owner })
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
