--!strict

local Override = require("../../src/Pure/Override")

return {
	["parse reads off, custom and auto"] = function(expect)
		expect.equal(Override.Parse(nil).Kind, "Auto")
		expect.equal(Override.Parse("off").Kind, "Off")

		local custom = Override.Parse("123|ffca28")
		expect.equal(custom.Kind, "Custom")
		expect.equal(custom.Icon, "123")
		expect.equal(custom.Hex, "FFCA28")
	end,

	["either custom part may be empty"] = function(expect)
		local tint = Override.Parse("|FFCA28")
		expect.equal(tint.Kind, "Custom")
		expect.equal(tint.Icon, nil)
		expect.equal(tint.Hex, "FFCA28")

		local icon = Override.Parse("rbxasset://textures/a.png|")
		expect.equal(icon.Icon, "rbxasset://textures/a.png")
		expect.equal(icon.Hex, nil)
	end,

	["junk counts as auto"] = function(expect)
		expect.equal(Override.Parse(5).Kind, "Auto")
		expect.equal(Override.Parse("OFF").Kind, "Auto")
		expect.equal(Override.Parse("nonsense").Kind, "Auto")
		expect.equal(Override.Parse("abc|FFCA28").Kind, "Auto")
		expect.equal(Override.Parse("123|zz").Kind, "Auto")
		expect.equal(Override.Parse("1|2|3").Kind, "Auto")
	end,

	["format round-trips through parse"] = function(expect)
		expect.equal(Override.Format("Auto"), nil)
		expect.equal(Override.Format("Off"), "off")
		expect.equal(Override.Format("Custom", "123", nil), "123|")
		expect.equal(Override.Format("Custom", nil, "FFCA28"), "|FFCA28")
		expect.equal(Override.Parse(Override.Format("Custom", "9", "00FF00")).Hex, "00FF00")
	end,
}
