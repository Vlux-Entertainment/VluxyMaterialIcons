--!strict

--[=[
	The themes that come with the plugin. A theme is a name and a pack of rules; a custom theme the
	user makes has the same shape, so the panel treats both alike except that these cannot be edited.

	@class Themes
]=]

local Rules = require("./Rules")

--[=[
	@interface Theme
	@within Themes
	.Name string
	.Rules { Rules.Rule }
]=]
export type Theme = { Name: string, Rules: { Rules.Rule } }

--[[
	@param text string -- comma-separated names, matched as whole words
	@param hex string
	@return Rules.Rule
]]
local function rule(text: string, hex: string): Rules.Rule
	return { Text = text, Hex = hex, Mode = "Words" }
end

local CODE = "script, code, module, lib, util, controller, service, component, package"
local SOUND = "sound, sfx, audio, music, song"
local MAP = "map, world, level, terrain, environment, lobby, zone"
local UI = "gui, ui, hud, interface, screen, menu"
local ASSET = "asset, model, prop, mesh, part"
local VFX = "effect, vfx, particle, beam, trail"
local ANIM = "animation, anim, emote"
local NET = "remote, event, network"

--[=[
	@prop Builtin { Theme }
	@within Themes
]=]
local Builtin: { Theme } = {
	{
		Name = "Project",
		Rules = {
			rule(CODE, "42A5F5"),
			rule(SOUND, "AB47BC"),
			rule(MAP, "66BB6A"),
			rule(UI, "FFCA28"),
			rule(ASSET, "FF7043"),
			rule(VFX, "EC407A"),
			rule(ANIM, "26C6DA"),
			rule(NET, "8D6E63"),
		},
	},
	{
		Name = "Pastel",
		Rules = {
			rule(CODE, "A7C7E7"),
			rule(SOUND, "D7C4F0"),
			rule(MAP, "C5E8B7"),
			rule(UI, "FDE2A4"),
			rule(ASSET, "F7C6D9"),
			rule(VFX, "FFD1BA"),
			rule(ANIM, "B5EAEA"),
			rule(NET, "D9CBBF"),
		},
	},
	{
		Name = "High contrast",
		Rules = {
			rule(CODE, "00A0FF"),
			rule(SOUND, "FF00FF"),
			rule(MAP, "00FF00"),
			rule(UI, "FFFF00"),
			rule(ASSET, "FF8000"),
			rule(VFX, "FF3030"),
			rule(ANIM, "00FFFF"),
			rule(NET, "FFFFFF"),
		},
	},
	{
		Name = "Architecture",
		Rules = {
			rule("wall", "C9B79C"),
			rule("floor, tile", "8D6E63"),
			rule("roof", "B5483A"),
			rule("door", "D99A3D"),
			rule("window, glass", "6FB1D6"),
			rule("stair, staircase, ladder", "A38F7A"),
		},
	},
	{
		Name = "Material",
		Rules = {
			rule("wood, plank", "A9743F"),
			rule("stone, rock", "8A8D91"),
			rule("metal, steel, iron", "B0BEC5"),
			rule("glass", "81D4FA"),
			rule("brick", "C0563A"),
			rule("grass, foliage, plant, tree", "66BB6A"),
		},
	},
}

local Themes = {
	Builtin = Builtin,
}

--[=[
	@param name string
	@return Theme? -- the built-in theme with that name, if there is one
]=]
function Themes.FindBuiltin(name: string): Theme?
	for _, theme in Builtin do
		if theme.Name == name then
			return theme
		end
	end

	return nil
end

return Themes
