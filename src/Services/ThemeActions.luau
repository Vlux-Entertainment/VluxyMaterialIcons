--!strict

--[=[
	What the panel and the toolbar do to themes: pick, copy, delete, rename, share, edit rules and
	Apply. It keeps the store, the place's shared themes and the applied record in step, and tells
	the user what happened through `say`.

	@class ThemeActions
]=]

local FolderTint = require("./FolderTint")
local Library = require("../Pure/Library")
local Lists = require("../Pure/Lists")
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
	.Flush () -> () -- writes rule edits still waiting for the place
	.Destroy () -> () -- flushes; call when the plugin unloads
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
	Flush: () -> (),
	Destroy: () -> (),
}

local WRITE_DELAY = 1.5

local ThemeActions = {}

--[=[
	@param store Store.Store
	@param place PlaceConfig.PlaceConfig
	@param tint FolderTint.FolderTint
	@param say (text: string) -> () -- shows a short message
	@param picked (() -> ())? -- called on every pick, so a panel can close and scroll back its rules
	@return ThemeActions
]=]
function ThemeActions.new(
	store: Store.Store,
	place: PlaceConfig.PlaceConfig,
	tint: FolderTint.FolderTint,
	say: (string) -> (),
	picked: (() -> ())?
): ThemeActions
	local changed = vide.source(false)
	local pending: string? = nil
	local timer: thread? = nil

	--[[ @return Library.Library -- the current values; reactive when read inside vide ]]
	local function current(): Library.Library
		return { Active = store.Active(), Custom = store.Custom(), Place = store.Place(), Me = store.Me }
	end

	--[[ @return { [string]: boolean } -- the names of the themes shared in the place, without " (place)" ]]
	local function shared(): { [string]: boolean }
		return Library.SharedNames(store.Place(), store.Me)
	end

	--[[
		Writes the place's shared themes with `name` in or out; other shared themes stay as they are.
		@param name string -- one of the user's custom themes
		@param include boolean
	]]
	local function writeShared(name: string, include: boolean)
		if not include then
			place.Unshare(name, store.Me)

			return
		end

		for _, theme in store.Custom() do
			if theme.Name == name then
				place.Share(name, theme.Rules, store.Me)
			end
		end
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
		if picked then
			picked()
		end

		store.Active(name)
		Store.Save(store)
	end

	--[[ Copies the picked theme, or starts an empty one, as a custom theme and picks it. ]]
	local function makeCustom(copy: boolean)
		local theme = if copy then Library.Find(current(), store.Active()) else nil
		local base = if theme then Library.DisplayName(theme.Name) .. " copy" else "My theme"
		local name = Lists.UniqueName(Library.Names(current()), base)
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
		local new = Library.FreeName(current(), name)

		if not new then
			return name
		end

		store.Custom(Library.Rename(store.Custom(), name, new))
		follow(name, new)
		say(`Renamed to "{new}": a teammate shares "{name}"`)

		return new
	end

	--[[ Shares one custom theme with the place, or stops sharing it. ]]
	local function toggleShare(name: string)
		local wasShared = shared()[name]

		if wasShared and pending == name then
			cancel() -- the place copy goes away, so its waiting edits need not be written
		else
			flush()
		end

		if not wasShared then
			name = claimName(name)
		end

		writeShared(name, not wasShared)
		say(if wasShared then "No longer shared" else "Shared with this place")
	end

	--[[ Deletes the custom theme called `name`; the panel falls back to MaterialIcons. ]]
	local function deleteCustom(name: string)
		if pending == name then
			cancel() -- the theme goes, so its waiting edits need not be written
		else
			flush()
		end

		local kept = {}

		for _, theme in store.Custom() do
			if theme.Name ~= name then
				table.insert(kept, theme)
			end
		end

		if shared()[name] then
			writeShared(name, false)
		end

		if store.Applied() == name then
			store.Applied("") -- the theme is gone, so nothing names it as applied any more
			place.SetApplied("", 0)
		end

		store.Custom(kept)

		if store.Active() == name then
			pick(Themes.Builtin[1].Name)
		end

		Store.Save(store)
	end

	--[[ Applies the picked theme to the place and reports how many folders and models it styled. ]]
	local function apply()
		local name = store.Active()

		local _, readOnly = Library.Find(current(), name)
		local share = not readOnly and not shared()[name]
		-- edits waiting for this theme's place copy go into Apply's undo step; any other theme's go now
		local dirty = pending == name

		if dirty then
			cancel()
		else
			flush()
		end

		if share then
			name = claimName(name)
		end

		store.Applied(name)
		changed(false)
		Store.Save(store)
		local theme = Library.Find(current(), name)
		local owner = if theme and theme.Owner then theme.Owner elseif readOnly then 0 else store.Me

		say("Applying...")
		tint.Apply(function(styled)
			say(`Styled {styled} item{if styled == 1 then "" else "s"}`)
		end, function()
			-- in the sweep's undo step, so one undo takes back the whole Apply; teammates can only see
			-- and reapply what the place holds, so an unshared custom theme is shared first
			if (share or dirty) and theme then
				place.Raw.Share(name, theme.Rules, store.Me)
			end

			place.Raw.SetApplied(Library.StripPlace(name), owner)
		end)
	end

	--[[ Renames a custom theme; the picked, applied and shared records follow the new name. ]]
	local function rename(old: string, typed: string)
		local new = string.gsub(typed, "^%s*(.-)%s*$", "%1")

		if not Library.CanRename(current(), old, new) then
			return
		end

		flush()

		local wasShared = shared()[old]

		store.Custom(Library.Rename(store.Custom(), old, new))
		follow(old, new)

		if wasShared then
			place.RenameShared(old, new, store.Me)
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

	return {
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
		Flush = flush,
		Destroy = flush,
	}
end

return ThemeActions
