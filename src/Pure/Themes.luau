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

local TEMP = "temp, tmp, debris, trash, junk, old, backup, archive, unused, deprecated, wip, debug, ignore, cache, misc"
local TEST = "test, spec, testez, jest, story, storybook, benchmark, mock, example, demo, sandbox"
local CLIENT = "client, local, controller, frontend, starter player, starter gui, player script, starter character"
local SERVER = "server, backend, service, server script, server storage, admin, anticheat, anti cheat, command, cmdr"
local SHARED =
	"shared, common, replicated, module, lib, library, util, utility, helper, package, dev package, vendor, index, include, node module, knit, framework, core, class, system, handler, manager, hook, provider, context, middleware, script, code, src, source"
local DATA =
	"data, state, store, reducer, atom, config, setting, constant, stat, save, leaderstat, value, profile, team, attribute, enum, type, definition"
local SOUND = "sound, sfx, audio, music, song, soundtrack, ambience, ambient, voice, bgm, ost, noise, sound group"
local NET = "remote, event, network, net, bindable, signal, packet, function, remote event, remote function"
local UI =
	"gui, ui, hud, interface, screen, menu, modal, dialog, prompt, button, icon, panel, popup, overlay, page, view, widget, theme, shop, notification, component, screen gui"
local MAP =
	"map, world, level, terrain, environment, lobby, zone, area, region, island, building, scenery, spawn, arena, biome, workspace, checkpoint, obby, road, nature, landscape"
local CHAR = "character, npc, enemy, mob, rig, avatar, pet, boss, player, humanoid, creature, morph"
local TOOL =
	"tool, weapon, gun, sword, gear, item, inventory, equipment, ability, skill, starter gear, starter pack, backpack"
local ANIM = "animation, anim, emote, animator, pose, keyframe, cutscene, tween"
local VFX =
	"effect, vfx, fx, particle, beam, trail, explosion, smoke, fire, emitter, glow, lighting, sky, post processing"
local ASSET = "asset, model, prop, mesh, part, object, decoration, deco, furniture, prefab, decal, texture, image"

--[=[
	@prop Builtin { Theme }
	@within Themes
]=]
local Builtin: { Theme } = {
	{
		Name = "Project",
		Rules = {
			rule(TEMP, "F2619B"),
			rule(TEST, "61F29B"),
			rule(CLIENT, "619BF2"),
			rule(SERVER, "F26161"),
			rule(SHARED, "61F2D5"),
			rule(DATA, "F2D561"),
			rule(SOUND, "D561F2"),
			rule(NET, "6161F2"),
			rule(UI, "D5F261"),
			rule(MAP, "61F261"),
			rule(CHAR, "9B61F2"),
			rule(TOOL, "9BF261"),
			rule(ANIM, "61D5F2"),
			rule(VFX, "F261D5"),
			rule(ASSET, "F29B61"),
		},
	},
	{
		Name = "Pastel",
		Rules = {
			rule(TEMP, "FFB8D4"),
			rule(TEST, "B8FFD4"),
			rule(CLIENT, "B8D4FF"),
			rule(SERVER, "FFB8B8"),
			rule(SHARED, "B8FFF1"),
			rule(DATA, "FFF1B8"),
			rule(SOUND, "F1B8FF"),
			rule(NET, "B8B8FF"),
			rule(UI, "F1FFB8"),
			rule(MAP, "B8FFB8"),
			rule(CHAR, "D4B8FF"),
			rule(TOOL, "D4FFB8"),
			rule(ANIM, "B8F1FF"),
			rule(VFX, "FFB8F1"),
			rule(ASSET, "FFD4B8"),
		},
	},
	{
		Name = "High contrast",
		Rules = {
			rule(TEMP, "FF0066"),
			rule(TEST, "00FF66"),
			rule(CLIENT, "0066FF"),
			rule(SERVER, "FF0000"),
			rule(SHARED, "00FFCC"),
			rule(DATA, "FFCC00"),
			rule(SOUND, "CC00FF"),
			rule(NET, "0000FF"),
			rule(UI, "CCFF00"),
			rule(MAP, "00FF00"),
			rule(CHAR, "6600FF"),
			rule(TOOL, "66FF00"),
			rule(ANIM, "00CCFF"),
			rule(VFX, "FF00CC"),
			rule(ASSET, "FF6600"),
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
