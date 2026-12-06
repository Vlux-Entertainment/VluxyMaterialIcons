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
local Rules = require("../Pure/Rules")
local Store = require("../State/Store")
local Themes = require("../Pure/Themes")
local vide = require("../Packages/vide")

local CONFIG_NAME = "VluxyMaterialIconsConfig"
local ATTRIBUTE = "VluxyMaterialIcons_Presets"

--[=[
	@interface Writes
	@within PlaceConfig
	.Share (name: string, rules: { Rules.Rule }, owner: number) -> boolean -- puts your entry for the theme last
	.Unshare (name: string, owner: number) -> boolean -- takes your entry for the theme out
	.RenameShared (old: string, new: string, owner: number) -> boolean -- renames your entry in one write
	.SetApplied (name: string, owner: number) -> boolean -- records the theme the place was styled with;
		owner is the sharer's id for a custom theme, 0 for a built-in one

	Each reads the config at write time and leaves every other owner's entries alone. Each returns false
	when the config is unreadable or from a newer build, and is left as it is.
]=]
export type Writes = {
	Share: (string, { Rules.Rule }, number) -> boolean,
	Unshare: (string, number) -> boolean,
	RenameShared: (string, string, number) -> boolean,
	SetApplied: (string, number) -> boolean,
}

--[=[
	@interface PlaceConfig
	@within PlaceConfig
	.Share (string, { Rules.Rule }, number) -> boolean -- Writes.Share as one undo step
	.Unshare (string, number) -> boolean -- Writes.Unshare as one undo step
	.RenameShared (string, string, number) -> boolean -- Writes.RenameShared as one undo step
	.SetApplied (string, number) -> boolean -- Writes.SetApplied as one undo step
	.Raw Writes -- the same writes unrecorded, for use inside another recording (Apply's)
	.Save ({ Themes.Theme }) -> boolean -- replaces the place's shared themes, as one undo step
	.Remove () -> boolean -- stops sharing every theme, as one undo step
	.Destroy () -> ()
]=]
export type PlaceConfig = {
	Share: (string, { Rules.Rule }, number) -> boolean,
	Unshare: (string, number) -> boolean,
	RenameShared: (string, string, number) -> boolean,
	SetApplied: (string, number) -> boolean,
	Raw: Writes,
	Save: ({ Themes.Theme }) -> boolean,
	Remove: () -> boolean,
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
	@param run () -> boolean
	@return boolean -- what `run` returned, or false when it threw
	Runs `run` as one undo step; on an error the step is cancelled and the error warned.
]]
local function recorded(name: string, run: () -> boolean): boolean
	local recording = ChangeHistoryService:TryBeginRecording(name)
	local ok, result = pcall(run)

	if recording then
		-- always Commit: Cancel would keep the partial changes but drop their undo step
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end

	if not ok then
		warn(`[VluxyMaterialIcons] Could not write the place config: {result}`)
	end

	return ok and result == true
end

--[[
	@param themes any -- the config's Themes list
	@param name string
	@param owner number
	@return { any } -- a copy without that owner's entry for that name
]]
local function without(themes: any, name: string, owner: number): { any }
	local kept = {}

	for _, entry in if type(themes) == "table" then themes else {} do
		if not (type(entry) == "table" and entry.Name == name and entry.Owner == owner) then
			table.insert(kept, entry)
		end
	end

	return kept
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

	local refused = false

	--[[ @return { [string]: any }? -- the config's decoded JSON, {} when there is none, nil when it is unreadable ]]
	local function load(): { [string]: any }?
		local config = find()
		local raw = if config then config:GetAttribute(ATTRIBUTE) else nil

		if raw == nil then
			return {}
		end

		local ok, value = pcall(function()
			return HttpService:JSONDecode(raw :: string)
		end)

		return if ok and type(raw) == "string" and type(value) == "table" then value else nil
	end

	--[[ @return { [string]: any } -- the config's decoded JSON, or an empty table ]]
	local function decoded(): { [string]: any }
		return load() or {}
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

	--[[
		Changes the config without recording, making the config when there is none. Refuses, with one
		warning, a config it cannot read or one a newer build wrote, so it is never overwritten.
	]]
	local function write(change: ({ [string]: any }) -> ()): boolean
		local data = load()

		if not data or (type(data.Version) == "number" and data.Version > 1) then
			if not refused then
				refused = true
				warn("[VluxyMaterialIcons] The place config is unreadable or from a newer version; not changing it")
			end

			return false
		end

		change(data)
		data.Version = 1

		local config = find() or Instance.new("Configuration")

		config.Name = CONFIG_NAME
		config:SetAttribute(ATTRIBUTE, HttpService:JSONEncode(data))
		config.Parent = ServerStorage

		return true
	end

	local raw: Writes = {
		Share = function(name, rules, owner)
			return write(function(data)
				data.Themes = without(data.Themes, name, owner)
				table.insert(data.Themes, { Name = name, Rules = rules, Owner = owner })
			end)
		end,
		Unshare = function(name, owner)
			return write(function(data)
				data.Themes = without(data.Themes, name, owner)
			end)
		end,
		RenameShared = function(old, new, owner)
			return write(function(data)
				local kept = without(data.Themes, old, owner)

				for _, entry in if type(data.Themes) == "table" then data.Themes else {} do
					if type(entry) == "table" and entry.Name == old and entry.Owner == owner then
						table.insert(kept, { Name = new, Rules = entry.Rules, Owner = owner })
					end
				end

				data.Themes = kept
			end)
		end,
		SetApplied = function(name, owner)
			return write(function(data)
				data.Applied = name
				data.AppliedOwner = owner
			end)
		end,
	}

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
		Share = function(name, rules, owner)
			return recorded("VluxyMaterialIcons: share theme", function()
				return raw.Share(name, rules, owner)
			end)
		end,
		Unshare = function(name, owner)
			return recorded("VluxyMaterialIcons: stop sharing", function()
				return raw.Unshare(name, owner)
			end)
		end,
		RenameShared = function(old, new, owner)
			return recorded("VluxyMaterialIcons: rename shared theme", function()
				return raw.RenameShared(old, new, owner)
			end)
		end,
		SetApplied = function(name, owner)
			return recorded("VluxyMaterialIcons: record applied theme", function()
				return raw.SetApplied(name, owner)
			end)
		end,
		Raw = raw,
		Save = function(themes)
			return recorded("VluxyMaterialIcons: share themes", function()
				return write(function(data)
					data.Themes = themes
				end)
			end)
		end,
		Remove = function()
			return recorded("VluxyMaterialIcons: stop sharing", function()
				return write(function(data)
					data.Themes = {}
				end)
			end)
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
