--!strict

local Rules = require("../../src/Pure/Rules")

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
}
