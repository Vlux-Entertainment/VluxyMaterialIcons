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

local CODE =
	"script, code, module, lib, library, util, utility, helper, controller, service, component, package, system, handler, manager, core, framework, class, shared, client, server, src, source"
local SOUND = "sound, sfx, audio, music, song, soundtrack, ambience, ambient, voice, bgm, ost, noise"
local MAP =
	"map, world, level, terrain, environment, lobby, zone, area, region, island, building, scenery, spawn, arena, biome, workspace"
local UI = "gui, ui, hud, interface, screen, menu, button, icon, panel, popup, overlay, shop, notification"
local ASSET = "asset, model, prop, mesh, part, object, decoration, deco, furniture, prefab, decal, texture, image"
local VFX = "effect, vfx, fx, particle, beam, trail, explosion, smoke, fire, emitter, glow, lighting, sky"
local ANIM = "animation, anim, emote, animator, pose, keyframe, cutscene, tween"
local NET = "remote, event, network, net, bindable, signal, packet, function"

local CHAR = "character, npc, enemy, mob, rig, avatar, pet, boss, player, humanoid, creature"
local TOOL = "tool, weapon, gun, sword, gear, item, inventory, equipment, ability, skill"
local DATA = "data, config, setting, constant, stat, save, leaderstat, value, profile"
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
			rule(CHAR, "5C6BC0"),
			rule(TOOL, "78909C"),
			rule(DATA, "9CCC65"),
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
			rule(CHAR, "C3CDF5"),
			rule(TOOL, "D0D7DD"),
			rule(DATA, "E0F0C0"),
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
			rule(CHAR, "8080FF"),
			rule(TOOL, "C0C0C0"),
			rule(DATA, "80FF00"),
		},
	},
	{
		Name = "Architecture",
		Rules = {
			rule("wall, fence, barrier", "C9B79C"),
			rule("floor, tile, ground, platform", "8D6E63"),
			rule("roof, ceiling", "B5483A"),
			rule("door, gate, entrance", "D99A3D"),
			rule("window, glass, pane", "6FB1D6"),
			rule("stair, staircase, step, ladder, ramp", "A38F7A"),
		},
	},
	{
		Name = "Material",
		Rules = {
			rule("wood, plank, log, timber", "A9743F"),
			rule("stone, rock, concrete, cobble, marble", "8A8D91"),
			rule("metal, steel, iron, copper, gold, chrome", "B0BEC5"),
			rule("glass", "81D4FA"),
			rule("brick", "C0563A"),
			rule("grass, foliage, plant, tree, bush, leaf, flower", "66BB6A"),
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
