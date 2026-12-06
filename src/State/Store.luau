--!strict

--[=[
	The library as vide sources, loaded from and saved to the plugin settings. Panels read the
	sources inside vide to redraw; after changing a source, call `Store.Save`. Experimental: expect
	this to be rewritten once the backend is settled.

	@class Store
]=]

local Library = require("../Pure/Library")
local Rules = require("../Pure/Rules")
local Themes = require("../Pure/Themes")
local vide = require("../Packages/vide")

--[=[
	@interface Store
	@within Store
	.Active vide.Source<string>
	.Custom vide.Source<{ Themes.Theme }>
	.Mine vide.Source<{ Rules.Rule }>
	.Packages vide.Source<boolean> -- whether to style inside package folders too
	.Batch vide.Source<number> -- folders and models updated per frame while applying
	.Place vide.Source<{ Themes.Theme }> -- presets saved in the open place; never saved here
	.Plugin Plugin
]=]
export type Store = {
	Active: vide.Source<string>,
	Custom: vide.Source<{ Themes.Theme }>,
	Mine: vide.Source<{ Rules.Rule }>,
	Packages: vide.Source<boolean>,
	Batch: vide.Source<number>,
	Place: vide.Source<{ Themes.Theme }>,
	Plugin: Plugin,
}

local KEY = "VluxyMaterialIcons_Library_v1"
local PACKAGES_KEY = "VluxyMaterialIcons_Packages"
local BATCH_KEY = "VluxyMaterialIcons_Batch"
local DEFAULT_BATCH = 400
local BATCH_STOPS = { 100, 200, 400, 600, 800, 1000, 1500, 2000 }

local Store = {}

--[=[
	@param plugin Plugin
	@return Store
]=]
function Store.new(plugin: Plugin): Store
	local ok, saved = pcall(function()
		return plugin:GetSetting(KEY)
	end)
	local library = Library.Load(if ok then saved else nil)
	local packagesOk, packages = pcall(function()
		return plugin:GetSetting(PACKAGES_KEY)
	end)
	local batchOk, batch = pcall(function()
		return plugin:GetSetting(BATCH_KEY)
	end)

	return {
		Active = vide.source(library.Active),
		Custom = vide.source(library.Custom),
		Mine = vide.source(library.Mine),
		Packages = vide.source(packagesOk and packages == true),
		Batch = vide.source(if batchOk and table.find(BATCH_STOPS, batch) then batch else DEFAULT_BATCH),
		Place = vide.source({}),
		Plugin = plugin,
	}
end

--[=[
	@param store Store
	@return Library.Library -- the current values, read without tracking
]=]
function Store.Snapshot(store: Store): Library.Library
	return vide.untrack(function()
		return { Active = store.Active(), Custom = store.Custom(), Mine = store.Mine(), Place = store.Place() }
	end)
end

--[=[
	Saves the library to the plugin settings; call after changing any source.

	@param store Store
]=]
function Store.Save(store: Store)
	pcall(function()
		local library = Store.Snapshot(store)

		store.Plugin:SetSetting(KEY, { Active = library.Active, Custom = library.Custom, Mine = library.Mine })
		store.Plugin:SetSetting(PACKAGES_KEY, vide.untrack(store.Packages))
		store.Plugin:SetSetting(BATCH_KEY, vide.untrack(store.Batch))
	end)
end

return Store
