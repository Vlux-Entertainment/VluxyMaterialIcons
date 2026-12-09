--!strict

--[=[
	Applies the library's rules to the place, only when asked: one sweep over every folder and model,
	as one undo step. Icons are saved in the place, so every collaborator sees them; nothing runs in
	the background. A folder's or model's own override (Override) wins over the theme. A rule sets a folder's `IconTint` and, when it has an icon, the `ExplorerIconContent` of a
	folder or model. Models have no tint, so only icon rules touch them. The old values are kept in one
	attribute, so losing the match (the Default theme) puts them back. Properties are only
	written inside a pcall, so a Studio without them warns once instead of breaking the plugin.

	@class FolderTint
]=]

local ChangeHistoryService = game:GetService("ChangeHistoryService")

local Hex = require("../Pure/Hex")
local Library = require("../Pure/Library")
local Override = require("../Pure/Override")
local Rules = require("../Pure/Rules")
local Store = require("../State/Store")
local vide = require("../Packages/vide")

--[=[
	@interface FolderTint
	@within FolderTint
	.Apply (name: string, onDone: ((styled: number) -> ())?, before: (() -> ())?) -> () -- sweeps the
		place now with the theme called `name` and calls back with how many got a rule (-1 when it stopped); `before` runs in
		the sweep's undo step, before its writes. A later Apply's theme wins over an earlier one's.
	.Refresh (instances: { Instance }, name: string, before: (() -> ())?) -> boolean -- restyles just these
		with the theme called `name`, as one undo step; `before` runs in it, before its writes; false when
		it was refused or stopped
	.Destroy () -> ()
]=]
export type FolderTint = {
	Apply: (string, ((number) -> ())?, (() -> ())?) -> (),
	Refresh: ({ Instance }, string, (() -> ())?) -> boolean,
	Destroy: () -> (),
}

local YIELD_BUDGET = 0.008
local PREV_ATTRIBUTE = "VluxyMaterialIcons_Prev"
local OLD_OWNED = "VluxyMaterialIcons_Owned"
local OLD_ICON = "VluxyMaterialIcons_PrevIcon"
local OLD_TINT = "VluxyMaterialIcons_PrevTint"
local PACKAGE_FOLDERS = { Packages = true, DevPackages = true, ServerPackages = true, _Index = true }
local CLASSES = { "Folder", "Model" }
local UNTINTED = Color3.new(0, 0, 0)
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

--[=[
	@prop Roots { string }
	@within FolderTint
	The services that hold the place's own content; Studio's and Roblox's UI live elsewhere.
]=]
FolderTint.Roots = ROOTS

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
		-- within half an 8-bit step, as ToHex would round them
		return math.abs(current.R - wanted.R) < 1 / 510
			and math.abs(current.G - wanted.G) < 1 / 510
			and math.abs(current.B - wanted.B) < 1 / 510
	elseif typeof(current) == "Content" and typeof(wanted) == "Content" then
		return current.SourceType == wanted.SourceType and current.Uri == wanted.Uri
	end

	return false
end

--[[
	@param instance any
	@param property string
	@param value any
	Sets the property unless it already has the value; it may throw.
]]
local function assign(instance: any, property: string, value: any)
	if not same(instance[property], value) then
		instance[property] = value
	end
end

--[[
	@param instance Instance
	@param property string
	@param value any
	@return boolean -- whether the write worked; a value already in place is not written again
]]
local function write(instance: Instance, property: string, value: any): boolean
	return (pcall(assign, instance, property, value))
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
	@param saved any -- the instance's PREV_ATTRIBUTE value
	@param isFolder boolean
	@return Content -- the icon the instance had before the plugin owned it
	@return Color3? -- its tint then, for folders; black is a folder's untinted default
]]
local function previous(saved: any, isFolder: boolean): (Content, Color3?)
	local uri, hex = string.match(if type(saved) == "string" then saved else "", "^(.-)|(%x*)$")
	local tint = if hex and #hex == 6 then Color3.fromHex(hex) else Color3.new(0, 0, 0)

	return if uri and uri ~= "" then Content.fromUri(uri) else Content.none, if isFolder then tint else nil
end

--[[
	@param instance Instance
	@return string? -- the saved value, or nil when the old values could not be read

	Saves the instance's icon and tint before the plugin first changes them, as "icon|RRGGBB". The
	usual case, no icon and no tint, is saved as "" so the attribute only marks ownership.
]]
local function own(instance: Instance): string?
	local ok, icon = pcall(function()
		return (instance :: any).ExplorerIconContent :: Content
	end)

	if not ok then
		return nil
	end

	local tinted, tint = pcall(function()
		return (instance :: any).IconTint :: Color3
	end)
	local hex = if instance:IsA("Folder") and tinted then string.upper(tint:ToHex()) else ""
	local uri = icon.Uri or ""

	local saved = if uri == "" and (hex == "" or hex == "000000") then "" else `{uri}|{hex}`

	instance:SetAttribute(PREV_ATTRIBUTE, saved)

	return saved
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
	@param saved any -- its PREV_ATTRIBUTE value
	@param isFolder boolean

	Puts back the values `own` saved and forgets them.
]]
local function release(instance: Instance, saved: any, isFolder: boolean)
	local icon, tint = previous(saved, isFolder)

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
	local saved = instance:GetAttribute(PREV_ATTRIBUTE)

	if rule and (isFolder or rule.Icon) then
		if saved == nil then
			saved = own(instance)

			if saved == nil then
				return false
			end
		end

		local wanted = look(rule, looks)
		local oldIcon: Content? = if wanted.Icon then nil else previous(saved, isFolder)
		local ok = write(instance, "ExplorerIconContent", wanted.Icon or oldIcon)

		if isFolder then
			-- a rule without a colour shows the plain icon, not the folder's colour from before the plugin
			ok = write(instance, "IconTint", wanted.Tint or UNTINTED) and ok
		end

		return ok
	elseif saved ~= nil then
		release(instance, saved, isFolder)
	end

	return true
end

type Picker = (Instance) -> Rules.Rule | false

--[[
	@param library Library.Library -- with Active set to the theme to use
	@param packages boolean -- whether to style inside packages too
	@param models boolean -- whether to style models too
	@return Picker -- finds an instance's rule: none for models or inside packages when those are off, none when opted out, its override's
		look when it has one, else the theme's; answers are reused across one sweep
]]
local function picker(library: Library.Library, packages: boolean, models: boolean): Picker
	local matched: { [string]: Rules.Rule | false } = {}
	local customs: { [string]: Rules.Rule } = {}
	local packaged: { [Instance]: boolean } = {}

	return function(instance: Instance): Rules.Rule | false
		if (not models and instance:IsA("Model")) or (not packages and inPackage(instance, packaged)) then
			return false
		end

		local value = instance:GetAttribute(Override.Attribute)
		local override = Override.Parse(value)
		local known = matched[instance.Name]

		if known == nil then
			local found: Rules.Rule | false = Library.Match(library, instance.Name) or false

			matched[instance.Name] = found
			known = found
		end

		if override.Kind == "Off" then
			return false
		elseif override.Kind == "Custom" then
			-- theme parts depend on the name's rule, so they key by name too
			local text = value :: string
			local key = if string.find(text, Override.THEME, 1, true) then `{text}|{instance.Name}` else text
			local custom = customs[key]

			if not custom then
				local icon, hex = Override.Resolve(override, if known then known :: Rules.Rule else nil)

				custom = { Text = "", Mode = "Strict", Icon = icon, Hex = hex }
				customs[key] = custom
			end

			return custom :: Rules.Rule
		end

		return known :: Rules.Rule | false
	end
end

--[=[
	Starts the service. Nothing in the place changes until Apply is called.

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
	local wanted = ""

	--[[
		@return number -- how many got a rule
		One pass: finds every folder and model and its rule under the theme the latest Apply named,
		yielding on a time budget, then writes without yielding as one undo step. On an error the step
		keeps what was written and the error is raised.
	]]
	local function pass(): number
		local library = Store.Snapshot(store)

		library.Active = wanted

		if not Library.Find(library, wanted) then
			-- renamed or deleted since Apply was pressed: matching nothing would strip every icon
			error(`the theme "{wanted}" no longer exists, so nothing was changed`, 0)
		end
		local pick = picker(library, vide.untrack(store.Packages), vide.untrack(store.Models))
		local targets: { Instance } = {}
		local names: { string } = {}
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
					local rule = pick(instance)

					table.insert(targets, instance)
					table.insert(names, instance.Name)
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

		if not recording then
			error(
				"Studio cannot start an undo step now (a play-test or another plugin); nothing was changed. Try Apply again",
				0
			)
		end

		local ok, err = pcall(function()
			local queued = befores

			befores = {}

			for _, run in queued do
				run()
			end

			local looks: { [Rules.Rule]: Look } = {}

			for index, instance in targets do
				if not instance:IsDescendantOf(game) then
					continue
				end

				-- an override set or a rename while this pass yielded wins over the rule picked earlier
				local rule: Rules.Rule | false = if instance:GetAttribute(Override.Attribute) ~= nil
						or instance.Name ~= names[index]
					then pick(instance)
					else picks[index]

				if not apply(instance, if rule then rule else nil, looks) then
					warnOnce()
				end
			end
		end)

		-- always Commit: Cancel would keep the partial changes but drop their undo step
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)

		if not ok then
			error(`{err} (Ctrl+Z takes back what it changed)`, 0)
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
				warn(`[VluxyMaterialIcons] Apply stopped: {result}`)
			end
		until not again or destroyed

		sweeping = false
		-- a failed pass leaves nothing stale for the next Apply
		befores = {}

		local waiting = dones

		dones = {}

		for _, onDone in waiting do
			-- -1 tells the caller the Apply stopped, so its "Applying..." message can end
			local done, err = pcall(onDone :: any, if ok then result else -1)

			if not done then
				warn(`[VluxyMaterialIcons] {err}`)
			end
		end
	end

	return {
		Apply = function(name, onDone, before)
			wanted = name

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
		Refresh = function(instances, name, before)
			local library = Store.Snapshot(store)

			library.Active = name

			local pick = picker(library, vide.untrack(store.Packages), vide.untrack(store.Models))
			local recording = ChangeHistoryService:TryBeginRecording("VluxyMaterialIcons")

			if not recording then
				warn(
					"[VluxyMaterialIcons] Studio cannot start an undo step now (a play-test or another plugin); nothing was changed"
				)

				return false
			end

			local ok, err = pcall(function()
				if before then
					before()
				end

				local looks: { [Rules.Rule]: Look } = {}

				for _, instance in instances do
					if isTarget(instance) and not apply(instance, pick(instance) or nil, looks) then
						warnOnce()
					end
				end
			end)

			ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)

			if not ok then
				warn(`[VluxyMaterialIcons] Change stopped: {err} (Ctrl+Z takes back what it changed)`)
			end

			return ok
		end,
		Destroy = function()
			destroyed = true
		end,
	}
end

return FolderTint
