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
	.Apply (onDone: ((styled: number) -> ())?, before: (() -> ())?) -> () -- sweeps the place now and
		calls back with how many got a rule; `before` runs in the sweep's undo step, before its writes
	.Destroy () -> ()
]=]
export type FolderTint = {
	Apply: (((number) -> ())?, (() -> ())?) -> (),
	Destroy: () -> (),
}

local YIELD_BUDGET = 0.008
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
	@param parent Instance? -- an ancestor of the instance being checked
	@param cache { [Instance]: boolean } -- answers already worked out this sweep
	@return boolean -- whether the parent or one above it is a Roblox package or a Wally package folder
]]
local function insidePackage(parent: Instance?, cache: { [Instance]: boolean }): boolean
	if not parent or parent == game then
		return false
	end

	local known = cache[parent]

	if known == nil then
		known = PACKAGE_FOLDERS[parent.Name] ~= nil
			or parent:FindFirstChildOfClass("PackageLink") ~= nil
			or insidePackage(parent.Parent, cache)
		cache[parent] = known
	end

	return known :: boolean
end

--[[
	@param instance Instance
	@param cache { [Instance]: boolean }
	@return boolean -- whether it is a Roblox package, or sits inside one or inside a Wally package folder
]]
local function inPackage(instance: Instance, cache: { [Instance]: boolean }): boolean
	return instance:FindFirstChildOfClass("PackageLink") ~= nil or insidePackage(instance.Parent, cache)
end

--[[
	@param current any
	@param wanted any
	@return boolean -- whether an icon or tint already has the wanted value
]]
local function same(current: any, wanted: any): boolean
	if typeof(current) == "Color3" and typeof(wanted) == "Color3" then
		return current:ToHex() == wanted:ToHex()
	elseif typeof(current) == "Content" and typeof(wanted) == "Content" then
		return current.SourceType == wanted.SourceType and current.Uri == wanted.Uri
	end

	return false
end

--[[
	@param instance Instance
	@param property string
	@param value any
	@return boolean -- whether the write worked; a value already in place is not written again
]]
local function write(instance: Instance, property: string, value: any): boolean
	return (
		pcall(function()
			local target = instance :: any

			if not same(target[property], value) then
				target[property] = value
			end
		end)
	)
end

type Look = { Icon: Content?, Tint: Color3? }

--[[
	@param rule Rules.Rule
	@param looks { [Rules.Rule]: Look } -- looks already built this sweep
	@return Look -- the rule's icon and tint as property values, built once per sweep
]]
local function look(rule: Rules.Rule, looks: { [Rules.Rule]: Look }): Look
	local cached = looks[rule]

	if not cached then
		cached = {
			Icon = if rule.Icon then Content.fromUri(Rules.IconUri(rule.Icon)) else nil,
			Tint = if rule.Hex then Color3.fromRGB(Hex.ToRgb(rule.Hex)) else nil,
		}
		looks[rule] = cached
	end

	return cached :: Look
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
	@param looks { [Rules.Rule]: Look }
	@return boolean -- false when a property could not be read or written

	Gives one instance the look of its rule, or puts its old look back when no rule wins. An
	instance the plugin never changed and no rule matches is left alone.
]]
local function apply(instance: Instance, rule: Rules.Rule?, looks: { [Rules.Rule]: Look }): boolean
	upgrade(instance)

	local isFolder = instance:IsA("Folder")
	local owned = instance:GetAttribute(PREV_ATTRIBUTE) ~= nil

	if rule and (isFolder or rule.Icon) then
		if not owned and not own(instance) then
			return false
		end

		local oldIcon, oldTint = previous(instance)
		local wanted = look(rule, looks)
		local ok = write(instance, "ExplorerIconContent", wanted.Icon or oldIcon)

		if isFolder and wanted.Tint then
			ok = write(instance, "IconTint", wanted.Tint) and ok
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

	local dones: { (number) -> () } = {}
	local befores: { () -> () } = {}

	--[[
		@return number -- how many got a rule
		One pass: finds every folder and model and its rule, yielding on a time budget, then writes
		without yielding as one undo step. On an error the step is cancelled and the error raised.
	]]
	local function pass(): number
		local library = Store.Snapshot(store)
		local packages = vide.untrack(store.Packages)
		local matched: { [string]: Rules.Rule | false } = {}
		local packaged: { [Instance]: boolean } = {}
		local targets: { Instance } = {}
		local picks: { Rules.Rule | false } = {}
		local styled = 0
		local last = os.clock()

		for _, name in ROOTS do
			local root = (game :: any):FindService(name) :: Instance?
			local descendants: { Instance } = if root then root:GetDescendants() else {}

			for _, instance in descendants do
				if destroyed then
					return styled
				end

				if isTarget(instance) then
					local rule: Rules.Rule | false = false

					if packages or not inPackage(instance, packaged) then
						local known = matched[instance.Name]

						if known == nil then
							local found: Rules.Rule | false = Library.Match(library, instance.Name) or false

							matched[instance.Name] = found
							rule = found
						else
							rule = known :: Rules.Rule | false
						end
					end

					table.insert(targets, instance)
					table.insert(picks, rule)
					styled += if rule then 1 else 0
				end

				if os.clock() - last > YIELD_BUDGET then
					task.wait()
					last = os.clock()
				end
			end
		end

		local recording = ChangeHistoryService:TryBeginRecording("VluxyMaterialIcons")
		local ok, err = pcall(function()
			local queued = befores

			befores = {}

			for _, run in queued do
				run()
			end

			local looks: { [Rules.Rule]: Look } = {}

			for index, instance in targets do
				if not apply(instance, picks[index] or nil, looks) then
					warnOnce()
				end
			end
		end)

		if recording then
			-- always Commit: Cancel would keep the partial changes but drop their undo step
			ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
		end

		if not ok then
			error(err, 0)
		end

		return styled
	end

	--[[ Runs passes until no Apply came in during the last one, then calls every waiting callback. ]]
	local function sweep()
		sweeping = true

		local ok: boolean, result: any = true, 0

		repeat
			again = false
			ok, result = pcall(pass)

			if not ok then
				warn(`[VluxyMaterialIcons] Apply failed and was undone: {result}`)
			end
		until not again or destroyed

		sweeping = false
		-- a failed pass leaves nothing stale for the next Apply
		befores = {}

		local waiting = dones

		dones = {}

		if not ok then
			return
		end

		for _, onDone in waiting do
			local done, err = pcall(onDone :: any, result)

			if not done then
				warn(`[VluxyMaterialIcons] {err}`)
			end
		end
	end

	return {
		Apply = function(onDone, before)
			if onDone then
				table.insert(dones, onDone)
			end

			if before then
				table.insert(befores, before)
			end

			if sweeping then
				again = true
			else
				task.spawn(sweep)
			end
		end,
		Destroy = function()
			destroyed = true
		end,
	}
end

return FolderTint
