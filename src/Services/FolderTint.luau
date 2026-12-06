--!strict

--[=[
	Applies the library's rules to the place, only when asked: one sweep over every folder and model,
	as one undo step. Icons are saved in the place, so every collaborator sees them; nothing runs in
	the background. A rule sets a folder's `IconTint` and, when it has an icon, the `ExplorerIconContent` of a
	folder or model. Models have no tint, so only icon rules touch them. The old values are kept in one
	attribute, so losing the match (the Default theme) puts them back. Properties are only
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
	.Apply ((styled: number) -> ())? -> () -- sweeps the place now; calls back with how many got a rule
	.Destroy () -> ()
]=]
export type FolderTint = {
	Apply: (((number) -> ())?) -> (),
	Destroy: () -> (),
}

local YIELD_EVERY = 400
local PREV_ATTRIBUTE = "VluxyMaterialIcons_Prev"
local OLD_OWNED = "VluxyMaterialIcons_Owned"
local OLD_ICON = "VluxyMaterialIcons_PrevIcon"
local OLD_TINT = "VluxyMaterialIcons_PrevTint"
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
	@return Color3? -- its tint then, for folders; black is a folder's untinted default
]]
local function previous(instance: Instance): (Content, Color3?)
	local saved = instance:GetAttribute(PREV_ATTRIBUTE)
	local uri, hex = string.match(if type(saved) == "string" then saved else "", "^(.-)|(%x*)$")
	local tint = if hex and #hex == 6 then Color3.fromHex(hex) else Color3.new(0, 0, 0)

	return if uri and uri ~= "" then Content.fromUri(uri) else Content.none,
		if instance:IsA("Folder") then tint else nil
end

--[[
	@param instance Instance
	@return boolean -- whether the old values could be read and saved

	Saves the instance's icon and tint before the plugin first changes them, as "icon|RRGGBB". The
	usual case, no icon and no tint, is saved as "" so the attribute only marks ownership.
]]
local function own(instance: Instance): boolean
	local ok, icon = pcall(function()
		return (instance :: any).ExplorerIconContent :: Content
	end)

	if not ok then
		return false
	end

	local tinted, tint = pcall(function()
		return (instance :: any).IconTint :: Color3
	end)
	local hex = if instance:IsA("Folder") and tinted then string.upper(tint:ToHex()) else ""
	local uri = icon.Uri or ""

	instance:SetAttribute(PREV_ATTRIBUTE, if uri == "" and (hex == "" or hex == "000000") then "" else `{uri}|{hex}`)

	return true
end

--[[
	@param instance Instance

	Turns the three attributes older builds wrote into the one this build writes.
]]
local function upgrade(instance: Instance)
	if instance:GetAttribute(OLD_OWNED) ~= true then
		return
	end

	local uri = instance:GetAttribute(OLD_ICON)
	local tint = instance:GetAttribute(OLD_TINT)
	local hex = if typeof(tint) == "Color3" then tint:ToHex() else ""

	instance:SetAttribute(PREV_ATTRIBUTE, `{if type(uri) == "string" then uri else ""}|{hex}`)
	instance:SetAttribute(OLD_OWNED, nil)
	instance:SetAttribute(OLD_ICON, nil)
	instance:SetAttribute(OLD_TINT, nil)
end

--[[
	@param instance Instance

	Puts back the values `own` saved and forgets them.
]]
local function release(instance: Instance)
	local icon, tint = previous(instance)

	write(instance, "ExplorerIconContent", icon)

	if tint then
		write(instance, "IconTint", tint)
	end

	instance:SetAttribute(PREV_ATTRIBUTE, nil)
end

--[[
	@param instance Instance
	@param rule Rules.Rule? -- the rule that wins for its name
	@return boolean -- false when a property could not be read or written

	Gives one instance the look of its rule, or puts its old look back when no rule wins. An
	instance the plugin never changed and no rule matches is left alone.
]]
local function apply(instance: Instance, rule: Rules.Rule?): boolean
	upgrade(instance)

	local isFolder = instance:IsA("Folder")
	local owned = instance:GetAttribute(PREV_ATTRIBUTE) ~= nil

	if rule and (isFolder or rule.Icon) then
		if not owned and not own(instance) then
			return false
		end

		local oldIcon, oldTint = previous(instance)
		local icon = if rule.Icon then Content.fromUri(Rules.IconUri(rule.Icon)) else oldIcon
		local ok = write(instance, "ExplorerIconContent", icon)

		if isFolder and rule.Hex then
			local r, g, b = Hex.ToRgb(rule.Hex)

			ok = write(instance, "IconTint", Color3.fromRGB(r, g, b)) and ok
		elseif isFolder and oldTint then
			ok = write(instance, "IconTint", oldTint) and ok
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
	local sweeping = false
	local again = false
	local warned = false
	local destroyed = false

	--[[ Warns once that a property could not be written, so a wrong property guess is easy to spot. ]]
	local function warnOnce()
		if not warned then
			warned = true
			warn("[VluxyMaterialIcons] Could not set ExplorerIconContent or IconTint; does this Studio have them?")
		end
	end

	--[[ Gives one instance the look the library picks for it; returns whether a rule matched. ]]
	local function update(instance: Instance, library: Library.Library): boolean
		local skip = not vide.untrack(store.Packages) and inPackage(instance)
		local rule = if skip then nil else Library.Match(library, instance.Name)

		if not apply(instance, rule) then
			warnOnce()
		end

		return rule ~= nil
	end

	--[[ Visits every folder and model in the place in chunks, as one undo step. ]]
	local function sweep(onDone: ((number) -> ())?)
		if sweeping then
			again = true

			return
		end

		sweeping = true

		repeat
			again = false

			local library = Store.Snapshot(store)
			local recording = ChangeHistoryService:TryBeginRecording("VluxyMaterialIcons")
			local visited = 0
			local styled = 0

			for _, name in ROOTS do
				local root = (game :: any):FindService(name) :: Instance?

				if root then
					for _, instance in root:GetDescendants() do
						if destroyed then
							break
						end

						if isTarget(instance) and update(instance, library) then
							styled += 1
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

			if onDone and not again then
				onDone(styled)
			end
		until not again or destroyed

		sweeping = false
	end

	return {
		Apply = function(onDone)
			task.spawn(sweep, onDone)
		end,
		Destroy = function()
			destroyed = true
		end,
	}
end

return FolderTint
