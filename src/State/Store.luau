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
	.Plugin Plugin
]=]
export type Store = {
	Active: vide.Source<string>,
	Custom: vide.Source<{ Themes.Theme }>,
	Mine: vide.Source<{ Rules.Rule }>,
	Packages: vide.Source<boolean>,
	Plugin: Plugin,
}

local KEY = "VluxyMaterialIcons_Library_v1"
local PACKAGES_KEY = "VluxyMaterialIcons_Packages"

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

	return {
		Active = vide.source(library.Active),
		Custom = vide.source(library.Custom),
		Mine = vide.source(library.Mine),
		Packages = vide.source(packagesOk and packages == true),
		Plugin = plugin,
	}
end

--[=[
	@param store Store
	@return Library.Library -- the current values, read without tracking
]=]
function Store.Snapshot(store: Store): Library.Library
	return vide.untrack(function()
		return { Active = store.Active(), Custom = store.Custom(), Mine = store.Mine() }
	end)
end

--[=[
	Saves the library to the plugin settings; call after changing any source.

	@param store Store
]=]
function Store.Save(store: Store)
	pcall(function()
		store.Plugin:SetSetting(KEY, Store.Snapshot(store))
		store.Plugin:SetSetting(PACKAGES_KEY, vide.untrack(store.Packages))
	end)
end

return Store
