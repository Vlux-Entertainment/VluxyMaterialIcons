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

	Each reads the config at write time and leaves every other owner's entries alone. An entry with no
	Owner, from an older build, is taken as the caller's and claimed, so pass only names of the user's
	custom themes. Each returns false when the config is unreadable or from a newer build, and is
	left as it is.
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
	.Batch (string, () -> ()) -> boolean -- runs several writes as one undo step; the writes inside use the
		recorded functions as usual
	.Raw Writes -- the same writes unrecorded, for use inside another recording (Apply's)
	.Destroy () -> ()
]=]
export type PlaceConfig = {
	Share: (string, { Rules.Rule }, number) -> boolean,
	Unshare: (string, number) -> boolean,
	RenameShared: (string, string, number) -> boolean,
	SetApplied: (string, number) -> boolean,
	Batch: (string, () -> ()) -> boolean,
	Raw: Writes,
	Destroy: () -> (),
}

local PlaceConfig = {}

--[[
	@return Configuration? -- the place's config, if it has one
]]
local function find(): Configuration?
	for _, child in ServerStorage:GetChildren() do
		if child.Name == CONFIG_NAME and child:IsA("Configuration") then
			return child
		end
	end

	return nil
end

local batching = false

--[[
	@param name string
	@param run () -> boolean
	@return boolean -- what `run` returned, or false when it threw or no recording could start
	Runs `run` as one undo step; on an error the step keeps what was written and the error is warned.
	Inside a Batch it joins the batch's step; with no recording to start it writes nothing.
]]
local function recorded(name: string, run: () -> boolean): boolean
	local recording = if batching then nil else ChangeHistoryService:TryBeginRecording(name)

	if not batching and not recording then
		warn(
			"[VluxyMaterialIcons] Studio cannot start an undo step now (a play-test or another plugin); nothing was written"
		)

		return false
	end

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
	@return { any } -- a copy without that owner's entry for that name, or an entry for it with no Owner
]]
local function without(themes: any, name: string, owner: number): { any }
	local kept = {}

	for _, entry in if type(themes) == "table" then themes else {} do
		if not (type(entry) == "table" and entry.Name == name and (entry.Owner == owner or entry.Owner == nil)) then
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
	local destroyed = false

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

	--[[
		Reads the config into the store: the shared themes, and the theme the place was last styled
		with. On the first read that theme is also picked, so a teammate opens on what the place uses.
	]]
	local function read()
		local data = load() or {}
		local themes = Library.LoadPlace(data)
		local name = Library.ResolveApplied(data, vide.untrack(store.Custom), themes, store.Me)

		store.Place(themes)

		if name then
			store.Applied(name)

			if first and name ~= "" then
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
					if
						type(entry) == "table"
						and entry.Name == old
						and (entry.Owner == owner or entry.Owner == nil)
					then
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
		if destroyed then
			return
		end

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

	--[[ Follows a config added to or taken out of ServerStorage. ]]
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
		Batch = function(name, run)
			return recorded(name, function()
				batching = true

				local ok, err = pcall(run :: any)

				batching = false

				if not ok then
					error(err, 0)
				end

				return true
			end)
		end,
		Raw = raw,
		Destroy = function()
			destroyed = true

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
