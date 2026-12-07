--!strict

local Lists = require("../../src/Pure/Lists")
local Rules = require("../../src/Pure/Rules")
local Themes = require("../../src/Pure/Themes")

--[[
	@param rule Rules.Rule
	@param name string
	@param exact boolean -- the first pass: Strict rules and whole-name Words matches only
	@return boolean -- whether the rule matches, worked out the plain way with no index or cache
]]
local function reference(rule: Rules.Rule, name: string, exact: boolean): boolean
	if rule.Mode == "Words" then
		local words = Rules.Words(name)

		for entry in string.gmatch(rule.Text, "[^,]+") do
			local wanted = Rules.Words(entry)
			local joined = table.concat(wanted, " ")

			if #wanted > 0 then
				if exact and joined == table.concat(words, " ") then
					return true
				elseif not exact then
					for start = 1, #words - #wanted + 1 do
						if table.concat(words, " ", start, start + #wanted - 1) == joined then
							return true
						end
					end
				end
			end
		end

		return false
	elseif exact and rule.Mode ~= "Strict" then
		return false
	end

	local text, subject = rule.Text, name

	if not rule.CaseSensitive then
		text, subject = string.lower(text), string.lower(name)
	end

	if text == "" then
		return false
	elseif rule.Mode == "Strict" then
		return subject == text
	elseif rule.Mode == "StartsWith" then
		return string.sub(subject, 1, #text) == text
	elseif rule.Mode == "EndsWith" then
		return string.sub(subject, -#text) == text
	end

	return string.find(subject, text, 1, true) ~= nil
end

--[[
	@return Rules.Rule? -- the exact pass first, then list order, over every rule
]]
local function referenceMatch(name: string, rules: { Rules.Rule }): Rules.Rule?
	for _, exact in { true, false } do
		for _, rule in rules do
			if reference(rule, name, exact) then
				return rule
			end
		end
	end

	return nil
end

local LIST = {
	{ Text = "Manager", Hex = "111111", Mode = "EndsWith" },
	{ Text = "Util", Hex = "222222", Mode = "Contains" },
	{ Text = "UtilManager", Hex = "333333", Mode = "Strict", CaseSensitive = true },
}

return {
	["a strict rule beats a keyword rule even when listed after it"] = function(expect)
		expect.equal((Rules.Match("UtilManager", LIST) :: any).Hex, "333333")
	end,

	["keywords match by mode and ignore case by default"] = function(expect)
		expect.equal((Rules.Match("EnemyMANAGER", LIST) :: any).Hex, "111111")
		expect.equal((Rules.Match("MyUtils", LIST) :: any).Hex, "222222")
	end,

	["a name nothing matches gets nil"] = function(expect)
		expect.equal(Rules.Match("Props", LIST), nil)
	end,

	["strict rules honor case sensitivity"] = function(expect)
		expect.equal((Rules.Match("utilmanager", LIST) :: any).Hex, "111111")
	end,

	["names split into singular words"] = function(expect)
		expect.equal(table.concat(Rules.Words("GUIShop_2Sounds"), " "), "gui shop sound")
		expect.equal(table.concat(Rules.Words("Interior Walls"), " "), "interior wall")
		expect.equal(table.concat(Rules.Words("Glass"), " "), "glass")
	end,

	["word rules match whole words, not parts"] = function(expect)
		local list = {
			{ Text = "sound, sfx", Hex = "111111", Mode = "Words" },
			{ Text = "prop", Hex = "222222", Mode = "Words" },
		}

		expect.equal((Rules.Match("SoundEffects", list) :: any).Hex, "111111")
		expect.equal((Rules.Match("_SFX", list) :: any).Hex, "111111")
		expect.equal((Rules.Match("Prop_Barrels", list) :: any).Hex, "222222")
		expect.equal(Rules.Match("Propeller", list), nil)
	end,

	["an exact word match beats an earlier partial one"] = function(expect)
		local list =
			{ { Text = "map", Hex = "111111", Mode = "Words" }, { Text = "map part", Hex = "222222", Mode = "Words" } }

		expect.equal((Rules.Match("MapParts", list) :: any).Hex, "222222")
		expect.equal((Rules.Match("Map1", list) :: any).Hex, "111111")
	end,

	["the all-Words fast path gives the same results as the full passes"] = function(expect)
		local words = {
			{ Text = "map, sound", Hex = "111111", Mode = "Words" },
			{ Text = "enemy manager", Hex = "222222", Mode = "Words" },
			{ Text = "gui", Hex = "333333", Mode = "Words" },
		}
		-- a Strict rule nothing matches turns the fast path off without changing any result
		local mixed = table.clone(words)

		table.insert(mixed, { Text = "#never#", Mode = "Strict" })

		local names =
			{ "Map", "SoundEffects", "EnemyManager", "Manager", "GUIShop", "Props", "", "Enemy_2Managers", "Mapping" }

		for _, name in names do
			expect.equal(Rules.Match(name, words), Rules.Match(name, mixed))
		end

		expect.equal((Rules.Match("Enemy_2Managers", words) :: any).Hex, "222222")
		expect.equal(Rules.Match("Manager", words), nil)
		expect.equal(Rules.Match("Props", words), nil)
	end,

	["the word index picks the same rule as a plain scan of every rule"] = function(expect)
		local rules = table.clone(Themes.Builtin[1].Rules)

		table.insert(rules, 1, { Text = "map", Hex = "111111", Mode = "Words" })
		table.insert(rules, { Text = "map part", Hex = "222222", Mode = "Words" })
		table.insert(rules, { Text = "Enemy", Hex = "333333", Mode = "StartsWith" })
		table.insert(rules, { Text = "Data", Hex = "444444", Mode = "Strict", CaseSensitive = true })
		table.insert(rules, { Text = "ZONE", Hex = "555555", Mode = "EndsWith", CaseSensitive = true })
		table.insert(rules, 3, { Text = "ui", Hex = "666666", Mode = "Contains" })

		local names = { "", "Data", "data", "MapParts", "Map1", "Map", "EnemyMANAGER", "SafeZONE", "SafeZone" }

		for _, a in { "Sound", "Map", "Enemy", "Gui", "Props", "Data", "Npc", "Tree", "Zone", "Spawn", "_2" } do
			for _, b in { "", "Effects", "Parts", "Folder", "Manager", "ZONE", "s", "1" } do
				table.insert(names, a .. b)
			end
		end

		for _, name in names do
			expect.equal(Rules.Match(name, rules), referenceMatch(name, rules), name)
		end
	end,

	["icons clean to digits or an rbxasset path"] = function(expect)
		expect.equal(Rules.CleanIcon(" rbxassetid://123 "), "123")
		expect.equal(Rules.CleanIcon("rbxasset://textures/a.png"), "rbxasset://textures/a.png")
		expect.equal(Rules.CleanIcon("none"), nil)
		expect.equal(Rules.CleanIcon("123"), "123")
		expect.equal(Rules.CleanIcon("http://www.roblox.com/asset/?id=456"), "456")
		expect.equal(Rules.CleanIcon("rbxthumb://type=Asset&id=789&w=150&h=150"), "789")
		expect.equal(Rules.CleanIcon("https://create.roblox.com/store/asset/321/Cool-Icon"), "321")
		expect.equal(Rules.CleanIcon("https://x.com/?version=3&id=123"), "123")
		expect.equal(Rules.CleanIcon("rbxasset://textures/ui/My Icon 2.png"), nil)
		expect.equal(Rules.CleanIcon("material3"), nil)
		expect.equal(Rules.CleanIcon("studio:Folder2"), nil)
		expect.equal(Rules.IconUri("123"), "rbxassetid://123")
		expect.equal(Rules.IconUri("rbxasset://textures/a.png"), "rbxasset://textures/a.png")
	end,

	["replace changes a copy at one index"] = function(expect)
		local list = { "a", "b", "c" }

		expect.equal(table.concat(Lists.Replace(list, 2, "x"), ""), "axc")
		expect.equal(table.concat(Lists.Replace(list, 9, "x"), ""), "abc")
		expect.equal(table.concat(list, ""), "abc")
	end,

	["built-in themes are found by exact name only"] = function(expect)
		expect.equal((Themes.FindBuiltin("Default") :: any).Name, "Default")
		expect.equal(Themes.FindBuiltin("default"), nil)
		expect.equal(Themes.FindBuiltin("Nope"), nil)
	end,
}
