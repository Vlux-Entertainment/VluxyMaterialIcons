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
	@param icon string? -- an image asset id for the Explorer icon
	@return Rules.Rule
]]
local function rule(text: string, hex: string, icon: string?): Rules.Rule
	return { Text = text, Hex = hex, Mode = "Words", Icon = icon }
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
		-- Material Icon Theme folder icons (MIT, see assets/folders); each tint is its icon's own colour
		Name = "Material",
		Rules = {
			rule(TEMP, "0097A7", "139521905783604"),
			rule(TEST, "00BFA5", "75061735582033"),
			rule(CLIENT, "039BE5", "105886372340204"),
			rule(SERVER, "FBC02D", "133142077124777"),
			rule(SHARED, "AB47BC", "109710087018995"),
			rule(DATA, "FFCA28", "73352861895848"),
			rule(SOUND, "EF5350", "117913640738925"),
			rule(NET, "FBC02D", "126190984819380"),
			rule(UI, "AB47BC", "135178614896953"),
			rule(MAP, "5C6BC0", "133423476940597"),
			rule(CHAR, "FF5252", "105142509402683"),
			rule(TOOL, "1E88E5", "135473152588370"),
			rule(ANIM, "EC407A", "124692680998863"),
			rule(VFX, "AB47BC", "127577659608963"),
			rule(ASSET, "FBC02D", "105841506432439"),
		},
	},
	{
		Name = "Standard",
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
