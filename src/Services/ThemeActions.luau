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
		"Auto", "Off" or "Custom"; for Custom a nil part keeps each one's own, "" sets none and
		Override.THEME takes the theme's; Auto on an opted-out item brings back its kept custom look
	.Flush () -> () -- writes rule edits still waiting for the place
	.Destroy () -> () -- flushes; call when the plugin unloads
	.Say (text: string, renamed: boolean, undo: (() -> ())?) -> () -- set by a panel to show a short message;
		`renamed` marks the note that a theme was renamed, so the next message can join it; `undo`, when
		given, shows an Undo button on the message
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
	Say: (string, boolean, (() -> ())?) -> (),
	Picked: () -> (),
}

local WRITE_DELAY = 1.5

local ThemeActions = {}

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
	local function say(text: string, renamed: boolean?, undo: (() -> ())?)
		self.Say(text, renamed == true, undo)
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

		local wrote = false

		place.Batch("VluxyMaterialIcons: share theme", function()
			if not wasShared then
				name = claimName(name)
			end

			wrote = writeShared(name, not wasShared)
		end)

		if not wrote then
			say(
				if wasShared
					then "Could not write the place config (see Output); still shared"
					else "Could not write the place config (see Output); not shared"
			)
		else
			say(if wasShared then "No longer shared" else "Shared with this place")
		end
	end

	--[[ Deletes the custom theme called `name`; the panel picks the theme above it, or below, or MaterialIcons. ]]
	local function deleteCustom(name: string)
		if pending == name then
			-- the theme goes, so its waiting edits need not be written
			cancel()
		else
			flush()
		end

		local kept = {}
		local index = 1
		local gone: Themes.Theme? = nil
		local wasShared = shared()[name]
		local wasApplied = store.Applied() == name

		for at, theme in store.Custom() do
			if theme.Name ~= name then
				table.insert(kept, theme)
			else
				index = at
				gone = theme
			end
		end

		local wrote = true

		if wasApplied then
			-- the theme is gone, so nothing names it as applied any more
			store.Applied("")
		end

		if wasShared or wasApplied then
			wrote = place.Batch("VluxyMaterialIcons: delete theme", function()
				if wasShared and not writeShared(name, false) then
					wrote = false
				end

				if wasApplied and not place.SetApplied("", 0) then
					wrote = false
				end
			end) and wrote
		end

		store.Removed[name] = true
		store.Custom(kept)

		if store.Active() == name then
			local near = kept[index - 1] or kept[index]

			pick(if near then near.Name else Themes.Builtin[1].Name)
		end

		Store.Save(store)

		local theme = gone

		if not theme then
			return
		end

		-- Undo brings back plugin settings only; the shared copy and the applied record stay gone
		local note = if wrote then "" else "; the place copy stays (see Output)"

		say(if wasApplied then `Deleted "{name}"; its icons stay{note}` else `Deleted "{name}"{note}`, false, function()
			if Library.Find(Store.Snapshot(store), name) then
				say(`Not restored: "{name}" is taken`)
				return
			end

			store.Removed[name] = nil

			local list = table.clone(store.Custom())

			table.insert(list, math.min(index, #list + 1), theme)
			store.Custom(list)
			pick(name)
			Store.Save(store)
			say(
				if wasApplied
					then `Restored "{name}". Apply it again for your team`
					elseif wasShared then `Restored "{name}". Share it again for your team`
					else `Restored "{name}"`
			)
		end)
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

		local sharing = not readOnly and not shared()[name]

		store.Applied(name)
		changed(false)
		Store.Save(store)

		say("Applying...")
		tint.Apply(name, function(styled)
			say(
				if styled < 0
					then "Apply stopped (see Output)"
					elseif name == "Default" then "Cleared this plugin's icons and colours. Ctrl+Z undoes it"
					elseif styled == 0 then "No folder or model names match this theme"
					else `Styled {styled} item{if styled == 1 then "" else "s"}{if sharing
						then ", shared with the place"
						else ""}. Ctrl+Z undoes it`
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
			if new ~= old and new ~= "" then
				say(`Can't rename: "{new}" is taken or reserved`)
			end

			return
		end

		flush()

		local wasShared = shared()[old]

		store.Removed[old] = true
		store.Custom(Library.Rename(store.Custom(), old, new))

		local wasApplied = store.Applied() == old

		if store.Active() == old then
			store.Active(new)
		end

		if wasApplied then
			store.Applied(new)
		end

		Store.Save(store)

		if wasApplied or wasShared then
			local wrote = true

			wrote = place.Batch("VluxyMaterialIcons: rename theme", function()
				if wasApplied and not place.SetApplied(new, store.Me) then
					wrote = false
				end

				if wasShared and not place.RenameShared(old, new, store.Me) then
					wrote = false
				end
			end) and wrote

			if not wrote then
				say("Could not write the place config (see Output); the place copy keeps its old name")
			end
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
		the place uses (none when no theme is applied), as one undo step. Custom keeps each one's other part; from Auto or Off it is the theme's.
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

		local written = tint.Refresh(targets, if applied ~= "" then applied else "Default", function()
			for _, instance in targets do
				local current = instance:GetAttribute(Override.Attribute)
				-- opting out keeps a custom look in the value, and opting back in brings it back
				local value: string? = if kind == "Off"
					then Override.OptOut(current)
					elseif kind == "Auto" then Override.OptIn(current)
					else nil

				if kind == "Custom" then
					local old = Override.Parse(current)
					local oldIcon, oldHex = old.Icon, old.Hex

					if old.Kind ~= "Custom" then
						oldIcon, oldHex = Override.THEME, Override.THEME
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

		if not written then
			say("Nothing changed (see Output)")

			return
		end

		local count = #targets

		say(
			if kind == "Off"
				then `Styling off for {count}. Ctrl+Z undoes it`
				elseif kind == "Auto" then `Styling on for {count}. Ctrl+Z undoes it`
				elseif icon ~= Override.THEME and hex ~= Override.THEME then `Custom look on {count}. Ctrl+Z undoes it`
				else `Back to theme on {count}. Ctrl+Z undoes it`,
			false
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
