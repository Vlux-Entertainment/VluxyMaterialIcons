--!strict

--[=[
	What the user keeps between sessions: which theme is on and the custom themes they made. `Load` takes whatever was saved and returns something safe to
	use, because a saved value can be old, hand-edited or missing. No Roblox API is used here, so it
	is tested under Lune.

	@class Library
]=]

local Hex = require("./Hex")
local Lists = require("./Lists")
local Rules = require("./Rules")
local Themes = require("./Themes")

--[=[
	@interface Library
	@within Library
	.Active string -- the picked theme
	.Custom { Themes.Theme }
	.Place { Themes.Theme }? -- read-only presets saved in the open place, names ending " (place)"
	.Me number? -- the user's Roblox id, to tell their own shared themes from a teammate's
]=]
export type Library = { Active: string, Custom: { Themes.Theme }, Place: { Themes.Theme }?, Me: number? }

local PLACE_SUFFIX = " (place)"

local MODES = { Words = true, Strict = true, Contains = true, StartsWith = true, EndsWith = true }

local Library = {}

--[=[
	@prop Modes { string }
	@within Library
]=]
Library.Modes = { "Words", "Contains", "StartsWith", "EndsWith", "Strict" }

--[=[
	@return Rules.Rule -- the rule the panel adds when "Add rule" is pressed
]=]
function Library.NewRule(): Rules.Rule
	return { Text = "", Hex = "FFB74D", Mode = "Words" }
end

--[[
	@param raw any
	@return Rules.Rule? -- the rule cleaned up, or nil when it is not usable
]]
local function loadRule(raw: any): Rules.Rule?
	if type(raw) ~= "table" or type(raw.Text) ~= "string" then
		return nil
	end

	local hex = if type(raw.Hex) == "string" then Hex.Parse(raw.Hex) else nil

	if raw.Hex ~= nil and not hex then
		return nil
	end

	local icon = if type(raw.Icon) == "string" then Rules.CleanIcon(raw.Icon) else nil

	return {
		Text = raw.Text,
		Hex = hex,
		Icon = icon,
		Mode = if MODES[raw.Mode] then raw.Mode else "Contains",
		CaseSensitive = if raw.CaseSensitive == true then true else nil,
	}
end

--[[
	@param raw any
	@return { Rules.Rule } -- every usable rule in a saved list
]]
local function loadRules(raw: any): { Rules.Rule }
	local list = {}

	if type(raw) == "table" then
		for _, entry in raw do
			local rule = loadRule(entry)

			if rule then
				table.insert(list, rule)
			end
		end
	end

	return list
end

--[=[
	@param raw any -- the saved value, or nil when nothing was saved
	@return Library
]=]
function Library.Load(raw: any): Library
	local saved = if type(raw) == "table" then raw else {}
	local custom: { Themes.Theme } = {}
	local seen: { [string]: boolean } = {}

	if type(saved.Custom) == "table" then
		for _, entry in saved.Custom do
			if type(entry) == "table" and type(entry.Name) == "string" and entry.Name ~= "" then
				if not seen[entry.Name] and not Themes.FindBuiltin(entry.Name) then
					seen[entry.Name] = true
					table.insert(custom, { Name = entry.Name, Rules = loadRules(entry.Rules) })
				end
			end
		end
	end

	local mine = loadRules(saved.Mine)

	if #mine > 0 then
		-- older builds had personal rules for every theme; they become a custom theme once
		local names = {}

		for _, theme in custom do
			table.insert(names, theme.Name)
		end

		table.insert(custom, { Name = Lists.UniqueName(names, "My rules"), Rules = mine })
	end

	local library: Library = { Active = "Default", Custom = custom }

	if type(saved.Active) == "string" and Library.Find(library, saved.Active) then
		library.Active = saved.Active
	elseif saved.Active == nil then
		-- a fresh install starts on MaterialIcons
		library.Active = Themes.Builtin[1].Name
	else
		library.Active = "Default"
	end

	return library
end

--[=[
	@param library Library
	@param name string
	@return Themes.Theme? -- the built-in or custom theme with that name
	@return boolean -- whether it is built in, and so cannot be edited
]=]
function Library.Find(library: Library, name: string): (Themes.Theme?, boolean)
	local builtin = Themes.FindBuiltin(name)

	if builtin then
		return builtin, true
	end

	for _, theme in library.Custom do
		if theme.Name == name then
			return theme, false
		end
	end

	for _, theme in library.Place or {} :: { Themes.Theme } do
		if theme.Name == name then
			return theme, true
		end
	end

	return nil, false
end

--[=[
	@param library Library
	@param name string
	@return string -- "Built in", "Custom" or "Place", for the theme list
]=]
function Library.Kind(library: Library, name: string): string
	local theme, readOnly = Library.Find(library, name)

	if theme and readOnly and not Themes.FindBuiltin(name) then
		return "Place"
	end

	return if readOnly then "Built in" else "Custom"
end

--[=[
	Reads the presets saved in a place's config. Their names get " (place)" added, so they never
	clash with the user's own themes.

	@param raw any -- the decoded config, { Themes = { ... } }
	@return { Themes.Theme }
]=]
function Library.LoadPlace(raw: any): { Themes.Theme }
	local themes = {}
	local seen: { [string]: boolean } = {}

	if type(raw) == "table" and type(raw.Themes) == "table" then
		for _, entry in raw.Themes do
			if type(entry) == "table" and type(entry.Name) == "string" and entry.Name ~= "" then
				local name = entry.Name .. PLACE_SUFFIX

				if not seen[name] then
					seen[name] = true
					table.insert(themes, {
						Name = name,
						Rules = loadRules(entry.Rules),
						Owner = if type(entry.Owner) == "number" then entry.Owner else nil,
					})
				end
			end
		end
	end

	return themes
end

--[=[
	@param name string
	@return string -- the name without its " (place)" ending, so "X (place)" gives "X"
]=]
function Library.StripPlace(name: string): string
	return if string.sub(name, -#PLACE_SUFFIX) == PLACE_SUFFIX then string.sub(name, 1, -#PLACE_SUFFIX - 1) else name
end

--[[
	An entry with no Owner was shared by an older build; it counts as yours when you have a custom
	theme of that name, and your next write to it claims it.

	@param custom { Themes.Theme } -- the user's custom themes
	@param me number? -- the user's Roblox id
	@param theme Themes.Theme -- a place theme, its name ending " (place)"
	@return boolean -- whether the user shared it
]]
local function owns(custom: { Themes.Theme }, me: number?, theme: Themes.Theme): boolean
	if theme.Owner ~= nil then
		return theme.Owner == me
	end

	local name = Library.StripPlace(theme.Name)

	for _, mine in custom do
		if mine.Name == name then
			return true
		end
	end

	return false
end

--[=[
	@param place { Themes.Theme } -- the themes shared in the place
	@param me number -- the user's Roblox id
	@param custom { Themes.Theme } -- the user's custom themes, to claim entries with no Owner
	@return { [string]: boolean } -- the names, without " (place)", of the themes the user shares
]=]
function Library.SharedNames(place: { Themes.Theme }, me: number, custom: { Themes.Theme }): { [string]: boolean }
	local out = {}

	for _, theme in place do
		-- a teammate's theme of the same name is not yours
		if owns(custom, me, theme) then
			out[Library.StripPlace(theme.Name)] = true
		end
	end

	return out
end

--[=[
	@param library Library
	@param name string -- a custom theme's name
	@return boolean -- whether a teammate already shares a theme by that name in the place
]=]
function Library.PlaceTaken(library: Library, name: string): boolean
	for _, theme in library.Place or {} :: { Themes.Theme } do
		if theme.Name == name .. PLACE_SUFFIX and not owns(library.Custom, library.Me, theme) then
			return true
		end
	end

	return false
end

--[=[
	@param library Library
	@return { string } -- every theme name, built-in ones first
]=]
function Library.Names(library: Library): { string }
	local names = {}

	for _, theme in Themes.Builtin do
		if theme.Name ~= "Default" then
			table.insert(names, theme.Name)
		end
	end

	for _, theme in library.Custom do
		table.insert(names, theme.Name)
	end

	local mine: { [string]: boolean } = {}

	for _, theme in library.Custom do
		mine[theme.Name .. PLACE_SUFFIX] = true
	end

	for _, theme in library.Place or {} :: { Themes.Theme } do
		-- a theme you shared yourself is listed once, as yours; a teammate's of the same name stays
		local yours = mine[theme.Name] and owns(library.Custom, library.Me, theme)

		if not yours then
			table.insert(names, theme.Name)
		end
	end

	-- "None" sits at the end, apart from the themes
	table.insert(names, "Default")

	return names
end

--[=[
	@prop ShownNames { [string]: string }
	@within Library
	The names the panel shows for built-in themes whose own names are not for people.
]=]
Library.ShownNames = {
	Default = "None",
	MaterialIcons = "Material Icons",
	StandardColored = "Standard Colored",
	StudioClasses = "Studio Classes",
	StudioGlyphs = "Studio Glyphs",
} :: { [string]: string }

--[=[
	@param name string
	@return string -- a theme's name as shown: "None" for Default, place themes without " (place)"
]=]
function Library.DisplayName(name: string): string
	return Library.ShownNames[name] or Library.StripPlace(name)
end

--[=[
	@param custom { Themes.Theme }
	@param old string
	@param new string
	@return { Themes.Theme } -- a copy of `custom` with the theme called `old` renamed to `new`
]=]
function Library.Rename(custom: { Themes.Theme }, old: string, new: string): { Themes.Theme }
	local updated = {}

	for _, theme in custom do
		table.insert(updated, if theme.Name == old then { Name = new, Rules = theme.Rules } else theme)
	end

	return updated
end

--[=[
	@param library Library
	@param old string -- a custom theme's name
	@param new string -- the typed name, already trimmed
	@return boolean -- whether `old` may be renamed to `new`: not empty, not the same, and not taken
]=]
function Library.CanRename(library: Library, old: string, new: string): boolean
	if new == "" or new == old or Library.PlaceTaken(library, new) or string.find(new, "%(place%)$") then
		return false
	end

	for _, shown in Library.ShownNames do
		if string.lower(shown) == string.lower(new) then
			return false
		end
	end

	for _, existing in Library.Names(library) do
		if existing ~= old and string.lower(existing) == string.lower(new) then
			return false
		end
	end

	return true
end

--[=[
	@param library Library
	@param name string -- a custom theme's name
	@return string? -- a free name for it when a teammate shares one called `name`, else nil
]=]
function Library.FreeName(library: Library, name: string): string?
	if not Library.PlaceTaken(library, name) then
		return nil
	end

	local taken = Library.Names(library)

	for _, theme in library.Place or {} :: { Themes.Theme } do
		table.insert(taken, Library.StripPlace(theme.Name))
	end

	return Lists.UniqueName(taken, name)
end

--[=[
	@param library Library
	@param name string
	@return Rules.Rule? -- the active theme's rule that decides this name's look, or nil to leave it alone
]=]
function Library.Match(library: Library, name: string): Rules.Rule?
	local theme = Library.Find(library, library.Active)

	return if theme then Rules.Match(name, theme.Rules) else nil
end

--[=[
	Keeps another window's saved themes: the saved list's themes stay unless this session has them
	or deleted or renamed them away.

	@param saved { Themes.Theme } -- the custom themes saved now, perhaps by another Studio window
	@param mine { Themes.Theme } -- this session's custom themes, in order
	@param removed { [string]: boolean } -- names this session deleted or renamed away
	@return { Themes.Theme } -- `mine`, then the saved themes it should keep
]=]
function Library.MergeCustom(
	saved: { Themes.Theme },
	mine: { Themes.Theme },
	removed: { [string]: boolean }
): { Themes.Theme }
	local merged = table.clone(mine)
	local have: { [string]: boolean } = {}

	for _, theme in mine do
		have[theme.Name] = true
	end

	for _, theme in saved do
		if not have[theme.Name] and not removed[theme.Name] then
			have[theme.Name] = true
			table.insert(merged, theme)
		end
	end

	return merged
end

--[=[
	Works out the applied theme a place config names, as the panel should show it.

	@param data { [string]: any } -- the decoded place config
	@param custom { Themes.Theme } -- the user's custom themes
	@param place { Themes.Theme } -- the themes shared in the place, from `LoadPlace(data)`
	@param me number -- the user's Roblox id
	@return string? -- nil when the config names none; "" when its theme is gone; else the theme's
		name, with " (place)" when it is a teammate's shared theme
]=]
function Library.ResolveApplied(
	data: { [string]: any },
	custom: { Themes.Theme },
	place: { Themes.Theme },
	me: number
): string?
	local applied = data.Applied

	if type(applied) ~= "string" or applied == "" or Themes.FindBuiltin(applied) then
		return if type(applied) == "string" then applied else nil
	end

	local owner = data.AppliedOwner

	for _, theme in custom do
		if theme.Name == applied and owner == me then
			return applied
		end
	end

	for _, theme in place do
		if theme.Name == applied .. PLACE_SUFFIX and theme.Owner == owner then
			return theme.Name
		end
	end

	return ""
end

return Library
