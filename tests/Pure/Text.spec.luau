--!strict

local Text = require("../../src/Pure/Text")

return {
	["split trims names and drops empty ones"] = function(expect)
		expect.equal(table.concat(Text.Split(" a, b ,,c ,"), "|"), "a|b|c")
		expect.equal(#Text.Split(" , "), 0)
	end,

	["escape makes text safe for RichText"] = function(expect)
		expect.equal(Text.Escape("a<b>&c"), "a&lt;b&gt;&amp;c")
	end,

	["summary shows three names and how many more"] = function(expect)
		expect.equal(Text.Summary(""), "New rule")
		expect.equal(Text.Summary("a, b"), "a, b")
		expect.equal(Text.Summary("a, b, c, d, e"), "a, b, c +2")
		expect.equal(Text.Summary("<a>, b", "AABBCC"), "&lt;a&gt;, b")
		expect.equal(Text.Summary("a, b, c, d", "AABBCC"), `a, b, c <font color="#AABBCC">+1</font>`)
	end,

	["found ignores case and an empty query matches all"] = function(expect)
		expect.truthy(Text.Found("SoundEffects", "sound"))
		expect.truthy(Text.Found("x", ""))
		expect.falsy(Text.Found("Map", "sound"))
	end,
}
