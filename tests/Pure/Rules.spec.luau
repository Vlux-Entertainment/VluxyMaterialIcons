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
}
