--!strict

--[=[
	What the panel and the toolbar do to themes: pick, copy, delete, rename, share, edit rules and
	Apply, plus a folder's or model's own override. It keeps the store, the place's shared themes and
	the applied record in step, and tells the user what happened through `Say`, which a panel sets.

	@class ThemeActions
]=]

local FolderTint = require("./FolderTint")
local Library = require("../Pure/Library")
local Lists = require("../Pure/Lists")
local Override = require("../Pure/Override")
local PlaceConfig = require("./PlaceConfig")
local Rules = require("../Pure/Rules")
local Store = require("../State/Store")
local Themes = require("../Pure/Themes")
local vide = require("../Packages/vide")

--[=[
	@interface ThemeActions
	@within ThemeActions
	.Changed vide.Source<boolean> -- whether the applied theme's rules changed since the last Apply
	.Shared () -> { [string]: boolean } -- the names of the user's themes shared in the place; reactive in vide
	.Pick (string) -> ()
	.MakeCustom (boolean) -> () -- true copies the picked theme, false starts an empty one
	.DeleteCustom (string) -> ()
	.Rename (string, string) -> () -- old name, typed name
	.ClaimName (string) -> string
	.ToggleShare (string) -> ()
	.SetRules ({ Rules.Rule }) -> () -- replaces the picked custom theme's rules
	.Apply () -> ()
	.SetOverride (instances: { Instance }, kind: string, icon: string?, hex: string?) -> () -- kind is
		"Auto", "Off" or "Custom"; for Custom a nil part keeps each one's own, "" clears it
	.Flush () -> () -- writes rule edits still waiting for the place
	.Destroy () -> () -- flushes; call when the plugin unloads
	.Say (text: string, renamed: boolean) -> () -- set by a panel to show a short message; `renamed`
		marks the note that a theme was renamed, so the next message can join it
	.Picked () -> () -- set by a panel, called on every pick, so it can close and scroll back its rules
]=]
export type ThemeActions = {
	Changed: vide.Source<boolean>,
	Shared: () -> { [string]: boolean },
	Pick: (string) -> (),
	MakeCustom: (boolean) -> (),
	DeleteCustom: (string) -> (),
	Rename: (string, string) -> (),
	ClaimName: (string) -> string,
	ToggleShare: (string) -> (),
	SetRules: ({ Rules.Rule }) -> (),
	Apply: () -> (),
	SetOverride: ({ Instance }, string, string?, string?) -> (),
	Flush: () -> (),
	Destroy: () -> (),
	Say: (string, boolean) -> (),
	Picked: () -> (),
}

local WRITE_DELAY = 1.5

local ThemeActions = {}

--[[
	@param instance Instance
	@return string? -- its icon now, cleaned, when it is an asset
	@return string? -- its tint now as RRGGBB, for a tinted folder
]]
local function currentLook(instance: Instance): (string?, string?)
	local read, icon = pcall(function()
		return (instance :: any).ExplorerIconContent :: Content
	end)
	local tinted, tint = pcall(function()
		return (instance :: any).IconTint :: Color3
	end)
	local uri = if read then icon.Uri or "" else ""
	local hex = if instance:IsA("Folder") and tinted then string.upper(tint:ToHex()) else "000000"

	-- black is a folder's untinted default
	return if string.match(uri, "^rbxasset") then Rules.CleanIcon(uri) else nil, if hex ~= "000000" then hex else nil
end

--[=[
	@param store Store.Store
	@param place PlaceConfig.PlaceConfig
	@param tint FolderTint.FolderTint
	@return ThemeActions
]=]
function ThemeActions.new(store: Store.Store, place: PlaceConfig.PlaceConfig, tint: FolderTint.FolderTint): ThemeActions
	local changed = vide.source(false)
	local pending: string? = nil
	local timer: thread? = nil
	local self: ThemeActions

	--[[ Shows a short message through the panel's `Say`. ]]
	local function say(text: string, renamed: boolean?)
		self.Say(text, renamed == true)
	end

	--[[ @return { [string]: boolean } -- the names of the themes shared in the place, without " (place)" ]]
	local function shared(): { [string]: boolean }
		return Library.SharedNames(store.Place(), store.Me, store.Custom())
	end

	--[[
		Writes the place's shared themes with `name` in or out; other shared themes stay as they are.
		@param name string -- one of the user's custom themes
		@param include boolean
		@return boolean -- false when the place config refused the write
	]]
	local function writeShared(name: string, include: boolean): boolean
		if not include then
			return place.Unshare(name, store.Me)
		end

		for _, theme in store.Custom() do
			if theme.Name == name then
				return place.Share(name, theme.Rules, store.Me)
			end
		end

		return true
	end

	--[[ Drops the waiting place write without making it. ]]
	local function cancel()
		if timer then
			task.cancel(timer)
			timer = nil
		end

		pending = nil
	end

	--[[ Writes the last rule edits of a shared theme to the place now, as one undo step. ]]
	local function flush()
		local name = pending

		cancel()

		if name and shared()[name] then
			writeShared(name, true)
		end
	end

	--[[ Picks the theme the panel shows and Apply uses. ]]
	local function pick(name: string)
		self.Picked()

		store.Active(name)
		Store.Save(store)
	end

	--[[ Copies the picked theme, or starts an empty one, as a custom theme and picks it. ]]
	local function makeCustom(copy: boolean)
		local theme = if copy then Library.Find(Store.Snapshot(store), store.Active()) else nil
		local base = if theme then Library.DisplayName(theme.Name) .. " copy" else "My theme"
		local name = Lists.UniqueName(Library.Names(Store.Snapshot(store)), base)
		local rules = if theme then table.clone(theme.Rules) else {}

		store.Custom(Lists.Add(store.Custom(), { Name = name, Rules = rules }))
		pick(name)
	end

	--[[ Moves the picked and applied records from `old` to `new`, after a rename. ]]
	local function follow(old: string, new: string)
		if store.Active() == old then
			store.Active(new)
		end

		if store.Applied() == old then
			store.Applied(new)
			place.SetApplied(new, store.Me)
		end

		Store.Save(store)
	end

	--[[
		Gives a custom theme a name no teammate shares in the place, renaming it first when needed, so
		the place never holds two themes of one name.
		@return string -- the theme's name, new or not
	]]
	local function claimName(name: string): string
		local new = Library.FreeName(Store.Snapshot(store), name)

		if not new then
			return name
		end

		store.Removed[name] = true
		store.Custom(Library.Rename(store.Custom(), name, new))
		follow(name, new)
		say(`Renamed to "{new}": a teammate shares "{name}"`, true)

		return new
	end

	--[[ Shares one custom theme with the place, or stops sharing it. ]]
	local function toggleShare(name: string)
		local wasShared = shared()[name]

		if wasShared and pending == name then
			-- the place copy goes away, so its waiting edits need not be written
			cancel()
		else
			flush()
		end

		if not wasShared then
			name = claimName(name)
		end

		if not writeShared(name, not wasShared) then
			say(
				if wasShared
					then "Place config is unreadable; still shared"
					else "Place config is unreadable; not shared"
			)
		else
			say(if wasShared then "No longer shared" else "Shared with this place")
		end
	end

	--[[ Deletes the custom theme called `name`; the panel falls back to MaterialIcons. ]]
	local function deleteCustom(name: string)
		if pending == name then
			-- the theme goes, so its waiting edits need not be written
			cancel()
		else
			flush()
		end

		local kept = {}

		for _, theme in store.Custom() do
			if theme.Name ~= name then
				table.insert(kept, theme)
			end
		end

		if shared()[name] and not writeShared(name, false) then
			say("Place config is unreadable; the shared copy stays")
		end

		if store.Applied() == name then
			-- the theme is gone, so nothing names it as applied any more
			store.Applied("")
			place.SetApplied("", 0)
		end

		store.Removed[name] = true
		store.Custom(kept)

		if store.Active() == name then
			pick(Themes.Builtin[1].Name)
		end

		Store.Save(store)
	end

	--[[ Applies the picked theme to the place and reports how many folders and models it styled. ]]
	local function apply()
		local name = store.Active()
		local _, readOnly = Library.Find(Store.Snapshot(store), name)

		-- edits waiting for this theme's place copy stay waiting until the sweep's hook writes them
		if pending ~= name then
			flush()
		end

		if not readOnly and not shared()[name] then
			name = claimName(name)
		end

		store.Applied(name)
		changed(false)
		Store.Save(store)

		say("Applying...")
		tint.Apply(name, function(styled)
			say(
				if styled < 0
					then "Apply stopped (see Output)"
					else `Styled {styled} item{if styled == 1 then "" else "s"}`
			)
		end, function()
			-- in the sweep's undo step, so one undo takes back the whole Apply. The theme is looked up
			-- again here: the applied record follows a rename and is cleared by a delete.
			local current = store.Applied()
			local theme, locked = Library.Find(Store.Snapshot(store), current)

			if not theme then
				return
			end

			-- teammates can only see and reapply what the place holds, so an unshared custom theme is
			-- shared first, and waiting edits to a shared one go in now
			if not locked and (not shared()[current] or pending == current) then
				if pending == current then
					cancel()
				end

				place.Raw.Share(current, theme.Rules, store.Me)
			end

			local owner = if theme.Owner then theme.Owner elseif locked then 0 else store.Me

			place.Raw.SetApplied(Library.StripPlace(current), owner)
		end)
	end

	--[[ Renames a custom theme; the picked, applied and shared records follow the new name. ]]
	local function rename(old: string, typed: string)
		local new = string.gsub(typed, "^%s*(.-)%s*$", "%1")

		if not Library.CanRename(Store.Snapshot(store), old, new) then
			return
		end

		flush()

		local wasShared = shared()[old]

		store.Removed[old] = true
		store.Custom(Library.Rename(store.Custom(), old, new))
		follow(old, new)

		if wasShared and not place.RenameShared(old, new, store.Me) then
			say("Place config is unreadable; the shared copy keeps its old name")
		end
	end

	--[[ Replaces the picked custom theme's rules; a shared theme's place copy follows a moment later. ]]
	local function setRules(rules: { Rules.Rule })
		local active = store.Active()
		local updated = {}

		for _, theme in store.Custom() do
			table.insert(updated, if theme.Name == active then { Name = theme.Name, Rules = rules } else theme)
		end

		store.Custom(updated)
		Store.Save(store)

		if active == store.Applied() then
			changed(true)
		end

		if shared()[active] then
			-- one place write, so one undo step, per pause in editing rather than per edit
			if pending ~= active then
				flush()
			end

			pending = active

			if timer then
				task.cancel(timer)
			end

			timer = task.delay(WRITE_DELAY, function()
				timer = nil
				flush()
			end)
		end
	end

	--[[
		Writes or clears the override of every folder and model given and restyles them with the theme
		the place uses, as one undo step. Custom starts from each one's current look, so nothing jumps.
	]]
	local function setOverride(instances: { Instance }, kind: string, icon: string?, hex: string?)
		local targets: { Instance } = {}

		for _, instance in instances do
			if instance:IsA("Folder") or instance:IsA("Model") then
				table.insert(targets, instance)
			end
		end

		if #targets == 0 then
			return
		end

		local applied = store.Applied()

		tint.Refresh(targets, if applied ~= "" then applied else store.Active(), function()
			for _, instance in targets do
				local value: string? = Override.Format(kind)

				if kind == "Custom" then
					local old = Override.Parse(instance:GetAttribute(Override.Attribute))
					local oldIcon, oldHex = old.Icon, old.Hex

					if old.Kind ~= "Custom" then
						oldIcon, oldHex = currentLook(instance)
					end

					value = Override.Format(
						kind,
						if icon == nil then oldIcon elseif icon == "" then nil else icon,
						if hex == nil then oldHex elseif hex == "" then nil else hex
					)
				end

				instance:SetAttribute(Override.Attribute, value)
			end
		end)

		local count = #targets

		say(
			if kind == "Off"
				then `Opted out {count}`
				elseif kind == "Custom" then `Custom look on {count}`
				else `Back to theme on {count}`
		)
	end

	self = {
		Changed = changed,
		Shared = shared,
		Pick = pick,
		MakeCustom = makeCustom,
		DeleteCustom = deleteCustom,
		Rename = rename,
		ClaimName = claimName,
		ToggleShare = toggleShare,
		SetRules = setRules,
		Apply = apply,
		SetOverride = setOverride,
		Flush = flush,
		Destroy = flush,
		Say = function() end,
		Picked = function() end,
	}

	return self
end

return ThemeActions
