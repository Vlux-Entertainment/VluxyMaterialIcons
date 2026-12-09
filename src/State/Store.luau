--!strict

--[=[
	The library as vide sources, loaded from and saved to the plugin settings. Panels read the
	sources inside vide to redraw; after changing a source, call `Store.Save`.

	@class Store
]=]

local Library = require("../Pure/Library")
local Themes = require("../Pure/Themes")
local vide = require("../Packages/vide")

--[=[
	@interface Store
	@within Store
	.Active vide.Source<string> -- the picked theme, shown in the panel
	.Applied vide.Source<string> -- the theme last applied to this place, "" when unknown
	.Custom vide.Source<{ Themes.Theme }>
	.Packages vide.Source<boolean> -- whether to style inside package folders too
	.Models vide.Source<boolean> -- whether to style models too, not only folders
	.PaneShare vide.Source<number> -- the share of the Folders page the properties pane takes
	.Place vide.Source<{ Themes.Theme }> -- themes shared in the open place; never saved here
	.Me number -- the user's Roblox id, 0 when Studio will not say
	.Removed { [string]: boolean } -- custom theme names this session deleted or renamed away, so a
		save drops them but keeps themes another Studio window saved
	.Plugin Plugin
]=]
export type Store = {
	Active: vide.Source<string>,
	Applied: vide.Source<string>,
	Custom: vide.Source<{ Themes.Theme }>,
	Packages: vide.Source<boolean>,
	Models: vide.Source<boolean>,
	PaneShare: vide.Source<number>,
	Place: vide.Source<{ Themes.Theme }>,
	Me: number,
	Removed: { [string]: boolean },
	Plugin: Plugin,
}

local KEY = "VluxyMaterialIcons_Library_v1"
local PACKAGES_KEY = "VluxyMaterialIcons_Packages"
local MODELS_KEY = "VluxyMaterialIcons_Models"
local APPLIED_KEY = "VluxyMaterialIcons_Applied"
local PANE_KEY = "VluxyMaterialIcons_PaneShare"

local Store = {}

--[[
	@param plugin Plugin
	@param key string
	@return any -- the saved setting, or nil when it cannot be read
]]
local function read(plugin: Plugin, key: string): any
	local ok, value = pcall(function()
		return plugin:GetSetting(key)
	end)

	return if ok then value else nil
end

--[[
	@return number -- the user's Roblox id, or 0 when Studio will not say
]]
local function me(): number
	local ok, id = pcall(function()
		return game:GetService("StudioService"):GetUserId()
	end)

	return if ok and type(id) == "number" then id else 0
end

--[[
	@return string? -- this place's key in the applied-theme setting; nil for an unsaved place, whose
		place config holds the applied theme instead
]]
local function placeKey(): string?
	return if game.PlaceId ~= 0 then tostring(game.PlaceId) else nil
end

--[=[
	@param plugin Plugin
	@return Store
]=]
function Store.new(plugin: Plugin): Store
	local library = Library.Load(read(plugin, KEY))
	local applied = read(plugin, APPLIED_KEY)
	local key = placeKey()
	local here = if type(applied) == "table" and key then applied[key] else nil

	return {
		Active = vide.source(library.Active),
		Applied = vide.source(if type(here) == "string" then here else ""),
		Custom = vide.source(library.Custom),
		Packages = vide.source(read(plugin, PACKAGES_KEY) == true),
		Models = vide.source(read(plugin, MODELS_KEY) == true),
		PaneShare = vide.source(if type(read(plugin, PANE_KEY)) == "number" then read(plugin, PANE_KEY) else 0.4),
		Place = vide.source({}),
		Me = me(),
		Removed = {},
		Plugin = plugin,
	}
end

--[=[
	@param store Store
	@return Library.Library -- the current values; reactive when read inside vide
]=]
function Store.Library(store: Store): Library.Library
	return { Active = store.Active(), Custom = store.Custom(), Place = store.Place(), Me = store.Me }
end

--[=[
	@param store Store
	@return Library.Library -- the current values, read without tracking
]=]
function Store.Snapshot(store: Store): Library.Library
	return vide.untrack(function()
		return Store.Library(store)
	end)
end

--[=[
	Saves the library and settings to the plugin; call after changing any source. Custom themes
	another Studio window saved are kept, unless this session deleted or renamed them.

	@param store Store
]=]
function Store.Save(store: Store)
	pcall(function()
		local library = Store.Snapshot(store)
		local applied = read(store.Plugin, APPLIED_KEY)
		local map = if type(applied) == "table" then applied else {}

		local key = placeKey()

		local saved = Library.Load(read(store.Plugin, KEY)).Custom
		local custom = Library.MergeCustom(saved, library.Custom, store.Removed)

		store.Plugin:SetSetting(KEY, { Active = library.Active, Custom = custom })
		store.Plugin:SetSetting(PACKAGES_KEY, vide.untrack(store.Packages))
		store.Plugin:SetSetting(MODELS_KEY, vide.untrack(store.Models))
		store.Plugin:SetSetting(PANE_KEY, vide.untrack(store.PaneShare))

		if key then
			map[key] = vide.untrack(store.Applied)
			store.Plugin:SetSetting(APPLIED_KEY, map)
		end
	end)
end

return Store
