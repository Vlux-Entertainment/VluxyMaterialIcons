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
	@param class string? -- a class whose Studio icon the folder shows
	@return Rules.Rule
]]
local function rule(text: string, hex: string, class: string?): Rules.Rule
	return {
		Text = text,
		Hex = hex,
		Mode = "Words",
		Icon = if class then `{Rules.STUDIO_ICONS}{class}.png` else nil,
	}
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
			rule(TEST, "61F29B", "TestService"),
			rule(CLIENT, "619BF2", "LocalScript"),
			rule(SERVER, "F26161", "Script"),
			rule(SHARED, "61F2D5", "ModuleScript"),
			rule(DATA, "F2D561", "Configuration"),
			rule(SOUND, "D561F2", "Sound"),
			rule(NET, "6161F2", "RemoteEvent"),
			rule(UI, "D5F261", "ScreenGui"),
			rule(MAP, "61F261", "Terrain"),
			rule(CHAR, "9B61F2", "Humanoid"),
			rule(TOOL, "9BF261", "Tool"),
			rule(ANIM, "61D5F2", "Animation"),
			rule(VFX, "F261D5", "ParticleEmitter"),
			rule(ASSET, "F29B61", "Model"),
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
