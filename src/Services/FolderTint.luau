--!strict

--[=[
	Applies the library's rules to the place: it sweeps the folders and models when started or asked
	to, then follows new instances, renames and every change to the library. Each sweep is one undo
	step. A rule sets a folder's `IconTint` and, when it has an icon, the `ExplorerIconContent` of a
	folder or model. Models have no tint, so only icon rules touch them. The old values are kept in
	attributes, so turning the service off or losing the match puts them back. Properties are only
	written inside a pcall, so a Studio without them warns once instead of breaking the plugin.

	@class FolderTint
]=]

local ChangeHistoryService = game:GetService("ChangeHistoryService")

local Hex = require("../Pure/Hex")
local Library = require("../Pure/Library")
local Rules = require("../Pure/Rules")
local Store = require("../State/Store")
local vide = require("../Packages/vide")

--[=[
	@interface FolderTint
	@within FolderTint
	.Enabled vide.Source<boolean>
	.Reapply () -> () -- sweeps the place again
	.Destroy () -> ()
]=]
export type FolderTint = {
	Enabled: vide.Source<boolean>,
	Reapply: () -> (),
	Destroy: () -> (),
}

local PREV_TINT_ATTRIBUTE = "VluxyMaterialIcons_PrevTint"
local PREV_ICON_ATTRIBUTE = "VluxyMaterialIcons_PrevIcon"
local OWNED_ATTRIBUTE = "VluxyMaterialIcons_Owned"
local PACKAGE_FOLDERS = { Packages = true, DevPackages = true, ServerPackages = true, _Index = true }
local CLASSES = { "Folder", "Model" }
local ROOTS = {
	"Workspace",
	"ReplicatedFirst",
	"ReplicatedStorage",
	"ServerScriptService",
	"ServerStorage",
	"StarterGui",
	"StarterPack",
	"StarterPlayer",
	"Lighting",
	"SoundService",
}
local YIELD_EVERY = 400

local FolderTint = {}

--[[
	@param instance Instance
	@return boolean -- whether the plugin tints this kind of instance
]]
local function isTarget(instance: Instance): boolean
	for _, class in CLASSES do
		if instance:IsA(class) then
			return true
		end
	end

	return false
end

--[[
	@param instance Instance
	@return boolean -- whether it is a Roblox package, or sits inside one or inside a Wally package folder
]]
local function inPackage(instance: Instance): boolean
	if instance:FindFirstChildOfClass("PackageLink") then
		return true
	end

	local parent = instance.Parent

	while parent and parent ~= game do
		if PACKAGE_FOLDERS[parent.Name] or parent:FindFirstChildOfClass("PackageLink") then
			return true
		end

		parent = parent.Parent
	end

	return false
end

--[[
	@param instance Instance
	@param property string
	@param value any
	@return boolean -- whether the write worked
]]
local function write(instance: Instance, property: string, value: any): boolean
	return (pcall(function()
		(instance :: any)[property] = value
	end))
end

--[[
	@param instance Instance
	@return Content -- the icon the instance had before the plugin owned it
]]
local function previousIcon(instance: Instance): Content
	local uri = instance:GetAttribute(PREV_ICON_ATTRIBUTE)

	return if type(uri) == "string" then Content.fromUri(uri) else Content.none
end

--[[
	@param instance Instance
	@return boolean -- whether the old values could be read and saved

	Saves the instance's icon and tint before the plugin first changes them.
]]
local function own(instance: Instance): boolean
	local ok, icon = pcall(function()
		return (instance :: any).ExplorerIconContent :: Content
	end)

	if not ok then
		return false
	end

	instance:SetAttribute(PREV_ICON_ATTRIBUTE, icon.Uri)

	if instance:IsA("Folder") then
		local tinted, tint = pcall(function()
			return (instance :: any).IconTint
		end)

		if tinted then
			instance:SetAttribute(PREV_TINT_ATTRIBUTE, tint)
		end
	end

	instance:SetAttribute(OWNED_ATTRIBUTE, true)

	return true
end

--[[
	@param instance Instance

	Puts back the values `own` saved and forgets them.
]]
local function release(instance: Instance)
	write(instance, "ExplorerIconContent", previousIcon(instance))

	local tint = instance:GetAttribute(PREV_TINT_ATTRIBUTE)

	if typeof(tint) == "Color3" then
		write(instance, "IconTint", tint)
	end

	instance:SetAttribute(OWNED_ATTRIBUTE, nil)
	instance:SetAttribute(PREV_ICON_ATTRIBUTE, nil)
	instance:SetAttribute(PREV_TINT_ATTRIBUTE, nil)
end

--[[
	@param instance Instance
	@param rule Rules.Rule? -- the rule that wins for its name
	@return boolean -- false when a property could not be read or written

	Gives one instance the look of its rule, or puts its old look back when no rule wins. An
	instance the plugin never changed and no rule matches is left alone.
]]
local function apply(instance: Instance, rule: Rules.Rule?): boolean
	local isFolder = instance:IsA("Folder")
	local owned = instance:GetAttribute(OWNED_ATTRIBUTE) == true

	if rule and (isFolder or rule.Icon) then
		if not owned and not own(instance) then
			return false
		end

		local icon = if rule.Icon then Content.fromUri(Rules.IconUri(rule.Icon)) else previousIcon(instance)
		local ok = write(instance, "ExplorerIconContent", icon)

		if isFolder and rule.Hex then
			local r, g, b = Hex.ToRgb(rule.Hex)

			ok = write(instance, "IconTint", Color3.fromRGB(r, g, b)) and ok
		elseif isFolder then
			local tint = instance:GetAttribute(PREV_TINT_ATTRIBUTE)

			if typeof(tint) == "Color3" then
				ok = write(instance, "IconTint", tint) and ok
			end
		end

		return ok
	elseif owned then
		release(instance)
	end

	return true
end

--[=[
	Starts the service. It updates the place straight away while `Enabled` is on.

	@param store Store.Store
	@return FolderTint
]=]
function FolderTint.new(store: Store.Store): FolderTint
	local enabled = vide.source(true)
	local connections: { RBXScriptConnection } = {}
	local sweeping = false
	local again = false
	local warned = false
	local destroyed = false

	--[[ @return Library.Library? -- the library now, or nil while the service is off ]]
	local function currentLibrary(): Library.Library?
		return if vide.untrack(enabled) then Store.Snapshot(store) else nil
	end

	--[[ Warns once that a property could not be written, so a wrong property guess is easy to spot. ]]
	local function warnOnce()
		if not warned then
			warned = true
			warn("[VluxyMaterialIcons] Could not set ExplorerIconContent or IconTint; does this Studio have them?")
		end
	end

	--[[ Gives one instance the look the library picks for it. ]]
	local function update(instance: Instance, library: Library.Library?)
		local skip = not library or (not vide.untrack(store.Packages) and inPackage(instance))

		if not apply(instance, if skip or not library then nil else Library.Match(library, instance.Name)) then
			warnOnce()
		end
	end

	--[[ Visits every folder and model in the place in chunks, as one undo step. ]]
	local function sweep()
		if sweeping then
			again = true

			return
		end

		sweeping = true

		repeat
			again = false

			local library = currentLibrary()
			local recording = ChangeHistoryService:TryBeginRecording("VluxyMaterialIcons")
			local visited = 0

			for _, name in ROOTS do
				local root = (game :: any):FindService(name) :: Instance?

				if root then
					for _, instance in root:GetDescendants() do
						if isTarget(instance) then
							update(instance, library)
						end

						visited += 1

						if visited % YIELD_EVERY == 0 then
							task.wait()
						end
					end
				end
			end

			if recording then
				ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
			end
		until not again or destroyed

		sweeping = false
	end

	--[[ @param instance Instance -- updates one new or renamed folder or model as its own undo step ]]
	local function touch(instance: Instance)
		if destroyed or not isTarget(instance) then
			return
		end

		local recording = ChangeHistoryService:TryBeginRecording("VluxyMaterialIcons")

		update(instance, currentLibrary())

		if recording then
			ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
		end
	end

	--[[ @param instance Instance -- starts following a folder's or model's name ]]
	local function watch(instance: Instance)
		if isTarget(instance) then
			table.insert(
				connections,
				instance:GetPropertyChangedSignal("Name"):Connect(function()
					touch(instance)
				end)
			)
			task.defer(touch, instance)
		end
	end

	for _, name in ROOTS do
		local root = (game :: any):FindService(name) :: Instance?

		if root then
			table.insert(connections, root.DescendantAdded:Connect(watch))

			for _, instance in root:GetDescendants() do
				if isTarget(instance) then
					table.insert(
						connections,
						instance:GetPropertyChangedSignal("Name"):Connect(function()
							touch(instance)
						end)
					)
				end
			end
		end
	end

	local stop = vide.root(function()
		vide.effect(function()
			enabled()
			store.Active()
			store.Custom()
			store.Mine()
			store.Packages()
			task.defer(sweep)
		end)
	end)

	return {
		Enabled = enabled,
		Reapply = function()
			task.defer(sweep)
		end,
		Destroy = function()
			destroyed = true
			stop()

			for _, connection in connections do
				connection:Disconnect()
			end
		end,
	}
end

return FolderTint
