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
	@param hex string? -- nil leaves the tint alone
	@param icon string? -- an image asset id for the Explorer icon
	@return Rules.Rule
]]
local function rule(text: string, hex: string?, icon: string?): Rules.Rule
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
		-- Material Icon Theme folder icons (MIT, see assets/folders), already coloured, so no tint.
		-- Names come from the extension's lists plus Roblox words; specific icons own their names.
		Name = "MaterialIcons",
		Rules = {
			rule(
				"temp, tmp, cached, cache, debris, junk, old, unused, deprecated, wip, ignore",
				nil,
				"139521905783604"
			),
			rule(
				"test, tests, testing, snapshots, spec, specs, testfiles, testez, jest, story, storybook",
				nil,
				"75061735582033"
			),
			rule(
				"client, clients, frontend, frontends, pwa, spa, replicated first, starter character script, starter player script, local, controller, starter player, starter gui, player script, starter character",
				nil,
				"105886372340204"
			),
			rule(
				"server, servers, backend, backends, infrastructure, infra, service, server script, server storage, anticheat, anti cheat, cmdr",
				nil,
				"133142077124777"
			),
			rule("admin, admins, moderator, moderators, moderation, ban, kick", nil, "88881537647404"),
			rule("api, apis, restapi", nil, "99693015029896"),
			rule(
				"app, apps, application, applications, bootstrap, boot, init, initialize, startup, loader, entry, entry point, runtime",
				nil,
				"138103376571832"
			),
			rule("arc, arcs, archive, archives, archival", nil, "92957726749921"),
			rule("attachment, attachments", nil, "81896914562452"),
			rule(
				"bkp, bkps, bak, baks, backup, backups, back-up, back-ups, history, histories",
				nil,
				"115647859824770"
			),
			rule("base, bases", nil, "113912331975072"),
			rule("batch, batchs, batches", nil, "87615283060080"),
			rule(
				"benchmark, benchmarks, bench, benches, performance, perf, profiling, measure, measures, measurement",
				nil,
				"108916189693442"
			),
			rule("bibliography, bibliographies, book, books", nil, "115334903083968"),
			rule("blender, blender-assets, blender-files, blender-project, blender-models", nil, "123434555239606"),
			rule("bluetooth, ble", nil, "119750751968620"),
			rule(
				"cart, shopping-cart, shopping, shop, gamepass, game pass, product, dev product, developer product, monetization, purchase, robux, marketplace",
				nil,
				"111833903468425"
			),
			rule("ci", nil, "138910265627387"),
			rule("class, classes, schemas, schema", nil, "109035740733573"),
			rule(
				"cloud-functions, cloudfunctions, firebase-cloud-functions, firebase-cloudfunctions",
				nil,
				"115277688629289"
			),
			rule("cluster, clusters", nil, "134807608516170"),
			rule("command, commands, commandline, cmd, cli, clis", nil, "117067730516598"),
			rule("components, widget, widgets, fragments, component, ecs, entity", nil, "93847796552904"),
			rule(
				"cfg, cfgs, conf, confs, config, configs, configuration, configurations, setting, settings, meta-inf, option, options, pref, prefs, preference, preferences, props, properties, tuning, balance, preset, flag, feature flag",
				nil,
				"110606817953415"
			),
			rule("connection, connections, integration, integrations, remote, remotes", nil, "84445960397925"),
			rule("console, xbox, ps4, ps5, switch, game, games", nil, "129687126649565"),
			rule("constant, constants, const, consts", nil, "93561442024363"),
			rule("container, containers, devcontainer", nil, "94190048357287"),
			rule("content, contents", nil, "95487371021413"),
			rule("context, contexts", nil, "137849477455412"),
			rule(
				"pact, pacts, contract, contracts, contract-testing, contract-test, contract-tests",
				nil,
				"127876676128656"
			),
			rule("controls, provider, providers, handler, handlers", nil, "122324122572966"),
			rule("core, pure, logic, engine, kernel, domain", nil, "70814188641252"),
			rule(
				"coverage, nyc-output, nyc_output, e2e, it, integration-test, integration-tests",
				nil,
				"85492275101135"
			),
			rule("custom, customs", nil, "81163805101670"),
			rule("dal, data-access, data-access-layer", nil, "71786289947657"),
			rule("debug, debugger, debugging", nil, "134568625201143"),
			rule("decorator, decorators", nil, "80356958508660"),
			rule("delta, deltas, changes", nil, "118272477389816"),
			rule("desktop, display", nil, "116627211557173"),
			rule("directive, directives", nil, "137141864980681"),
			rule(
				"dist, out, output, outputs, build, builds, release, bin, distribution, built, compiled",
				nil,
				"104641085071127"
			),
			rule(
				"doc, docs, document, documents, documentation, post, posts, article, articles, wiki, news, blog, knowledge, diary, note, notes",
				nil,
				"77943574401385"
			),
			rule("downloads, download, downloader, downloaders", nil, "70528775358701"),
			rule("dump, dumps", nil, "109117690846832"),
			rule("element, elements", nil, "71646178906524"),
			rule("enum, enums", nil, "102668502094501"),
			rule("env, envs, environment, environments, venv", nil, "111173840033534"),
			rule("error, errors, err, errs, crash, crashes", nil, "71800236424098"),
			rule("demo, demos, example, examples, sample, samples, sample-data", nil, "94655921083100"),
			rule("export, exports, exported", nil, "75953665742778"),
			rule("favicon, favicons", nil, "81865936075305"),
			rule("feature, features, feat, feats", nil, "117669025644716"),
			rule("filter, filters", nil, "110919547253941"),
			rule("flow, workflow, state machine, sequence, cutscene flow", nil, "117910849732530"),
			rule("font, fonts, typeface, typefaces", nil, "110547040293631"),
			rule("form, forms", nil, "74450663275712"),
			rule(
				"func, funcs, function, functions, lambda, lambdas, logic, math, maths, calc, calcs, calculation, calculations, composable, composables",
				nil,
				"106158524924522"
			),
			rule("generator, generators, generated, cfn-gen, gen, gens, auto", nil, "133253751809182"),
			rule("guard, guards", nil, "108294292405458"),
			rule("helpers, helper", nil, "128466501412200"),
			rule("home, start, main, landing", nil, "87352394749844"),
			rule("hook, hooks", nil, "83735310222213"),
			rule(
				"i18n, internationalization, lang, langs, language, languages, locale, locales, l10n, localization, translation, translate, translations, tx",
				nil,
				"130987730955375"
			),
			rule(
				"images, image, imgs, img, icons, icon, icos, ico, figures, figure, figs, fig, screenshot, screenshots, screengrab, screengrabs, pic, pics, picture, pictures, photo, photos, photograph, photographs, texture, textures, cam, camera, decal, sprite, thumbnail, imagery, ui image",
				nil,
				"93993043953593"
			),
			rule("import, imports, imported", nil, "91848733806707"),
			rule("inc, include, includes, partial, partials, inc64", nil, "117553412469515"),
			rule("input, inputs, io, in", nil, "84157339791593"),
			rule("interceptor, interceptors", nil, "85203294476379"),
			rule("interface, interfaces", nil, "93821981910106"),
			rule("job, jobs", nil, "101393604879500"),
			rule("json, jsons, jsonc, jsonl", nil, "109081328708592"),
			rule(
				"key, keys, token, tokens, jwt, secret, secrets, api key, webhook, secret key",
				nil,
				"108047444568271"
			),
			rule("layout, layouts", nil, "121153776535667"),
			rule(
				"lib, libs, library, libraries, vendor, vendors, thirdparty, third-party, lib64, external, externals, crates",
				nil,
				"73975823645650"
			),
			rule("license, licenses", nil, "77608658065433"),
			rule("link, links, tag, collection, binder, binding, attachment point", nil, "102811914807818"),
			rule("log, logs, logging", nil, "100317846174738"),
			rule("lua", nil, "104292777697670"),
			rule("luau", nil, "112896334658444"),
			rule("mail, mails, email, emails, smtp, mailers", nil, "86939623111041"),
			rule("mappings, mapping", nil, "135146386286642"),
			rule("markdown, md", nil, "76655426721320"),
			rule(
				"message, messages, messaging, forum, chat, chats, conversation, conversations, dialog, dialogs, text chat, dialogue, dialog tree, npc dialogue, announcement, broadcast",
				nil,
				"107171265879834"
			),
			rule("meta, metadata", nil, "131486526909140"),
			rule("middleware, middlewares", nil, "99212234520883"),
			rule("migrations, migration", nil, "137951134799498"),
			rule("mobile, mobiles, portable, portability, phone, phones", nil, "72533699644513"),
			rule(
				"draft, drafts, mock, mocks, fixture, fixtures, concept, concepts, sketch, sketches",
				nil,
				"71319189497238"
			),
			rule("organisms, organism", nil, "124567511657774"),
			rule("other, others, misc, miscellaneous, extra, extras, etc", nil, "92606707702605"),
			rule("package, packages, pkg, pkgs, serverpackages, devpackages, dependencies", nil, "137599779606288"),
			rule("pdf, pdfs", nil, "130463782925322"),
			rule("pipe, pipes, pipeline, pipelines", nil, "85128530527775"),
			rule(
				"plugin, plugins, mod, mods, modding, extension, extensions, addon, addons, addin, addins, module, modules",
				nil,
				"124784964657922"
			),
			rule("policy, policies", nil, "109800391454232"),
			rule("private", nil, "117972436649194"),
			rule("project, projects, proj, projs", nil, "78740231792908"),
			rule("prompt, prompts", nil, "76972536306333"),
			rule(
				"public, www, wwwroot, web, website, websites, site, browser, browsers, proxy",
				nil,
				"112951553173044"
			),
			rule("queue, queues, bull, mq", nil, "139399513460875"),
			rule("repository, repositories, repo, repos", nil, "121971411779582"),
			rule("resolver, resolvers", nil, "140291330781686"),
			rule("review, reviews, revisal, revisals, reviewed, preview, previews", nil, "126441518207222"),
			rule("routes, router, routers, navigation, navigations, routing", nil, "118363993474667"),
			rule("rule, rules, validation, validations, validator, validators", nil, "115883197034420"),
			rule("sandbox, sandboxes, playground, playgrounds", nil, "121927830640323"),
			rule("script, scripts, scripting, xtask", nil, "140409424274635"),
			rule(
				"auth, authentication, secure, security, cert, certs, certificate, certificates, ssl, cipher, cypher, tls",
				nil,
				"137656165615070"
			),
			rule("seeds, seeders, seed, seeding", nil, "126944985110653"),
			rule("serverless", nil, "87444690085748"),
			rule("simulations, simulation, sim, sims", nil, "113101579766273"),
			rule("skill, skills", nil, "116369596396863"),
			rule("snippet, snippets", nil, "137877659101594"),
			rule("src, srcs, source, sources, code", nil, "114766546006006"),
			rule("stack, stacks", nil, "122356375531225"),
			rule("store, stores", nil, "101618057366195"),
			rule("svg, svgs, vector, vectors", nil, "76944751380562"),
			rule("syntax, syntaxes, spellcheck, spellcheckers", nil, "72324407613132"),
			rule("target", nil, "76773434430155"),
			rule(
				"tasks, tickets, task, quest, mission, objective, challenge, achievement, daily, reward",
				nil,
				"99721837871056"
			),
			rule("template, templates", nil, "123422477966946"),
			rule(
				"themes, theme, color, colors, colour, colours, design, designs, palette, palettes",
				nil,
				"117962413115744"
			),
			rule("toc, table-of-contents", nil, "109649373453276"),
			rule("trash", nil, "132933634747494"),
			rule(
				"trigger, triggers, hitbox, collider, collision, touch, detector, sensor, proximity",
				nil,
				"121521269274342"
			),
			rule("update, updates, upgrade, upgrades", nil, "125710069941894"),
			rule("uploads, upload", nil, "78253726407000"),
			rule("util, utils, utility, utilities", nil, "86685110620403"),
			rule("vid, vids, video, videos, movie, movies, media", nil, "124766047915041"),
			rule("view, views, screen, screens, page, pages, public_html, html, menu screen", nil, "107322347496506"),
			rule("vm, vms", nil, "101886399985690"),
			rule(
				"shared, common, replicated, dev package, index, node module, knit, framework, system, manager",
				nil,
				"109710087018995"
			),
			rule(
				"db, data, database, databases, sql, storage, datastore, data store, memory store, leaderboard, persistence, state, reducer, atom, stat, save, leaderstat, value, profile, team, attribute, type, definition",
				nil,
				"73352861895848"
			),
			rule(
				"aud, auds, audio, audios, music, song, songs, sound, sounds, voice, voices, recordings, playlist, playlists, footstep, voiceline, voice line, sound service, jingle, stinger, sfx, soundtrack, ambience, ambient, bgm, ost, noise, sound group",
				nil,
				"117913640738925"
			),
			rule(
				"event, events, network, net, bindable, signal, packet, remote event, remote function",
				nil,
				"126190984819380"
			),
			rule(
				"presentation, gui, ui, ux, hud, menu, modal, button, panel, popup, overlay, notification, screen gui",
				nil,
				"135178614896953"
			),
			rule(
				"global, stage, round, arena map, place, map, world, level, terrain, lobby, zone, area, region, island, building, scenery, spawn, arena, biome, workspace, checkpoint, obby, road, nature, landscape",
				nil,
				"133423476940597"
			),
			rule(
				"bot, bots, robot, robots, agent, agents, accessory, hat, clothing, outfit, cosmetic, skin, face, body, bundle, character, npc, enemy, mob, rig, avatar, pet, boss, player, humanoid, creature, morph",
				nil,
				"105142509402683"
			),
			rule(
				"tools, toolkit, toolkits, toolbox, toolboxes, tooling, devtools, kit, kits, tool, weapon, gun, sword, gear, item, inventory, equipment, ability, starter gear, starter pack, backpack",
				nil,
				"135473152588370"
			),
			rule(
				"anim, anims, animation, animations, animated, motion, motions, transition, transitions, easing, easings, emote, animator, pose, keyframe, cutscene, tween",
				nil,
				"124692680998863"
			),
			rule(
				"glsl, hlsl, shader, shaders, weather, atmosphere, cloud, fog, rain, snow, post effect, effect, vfx, fx, particle, beam, trail, explosion, smoke, fire, emitter, glow, lighting, sky, post processing",
				nil,
				"127577659608963"
			),
			rule(
				"resource, resources, res, asset, assets, static, report, reports, vehicle, car, boat, plane, building block, kit piece, model, prop, mesh, part, object, decoration, deco, furniture, prefab",
				nil,
				"105841506432439"
			),
		},
	},
	{
		Name = "StandardColored",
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
		Name = "Default",
		Rules = {},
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
