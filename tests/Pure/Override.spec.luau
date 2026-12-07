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

	["star takes a part from the theme"] = function(expect)
		local icon = Override.Parse("*|FFCA28")
		expect.equal(icon.Kind, "Custom")
		expect.equal(icon.Icon, Override.THEME)
		expect.equal(icon.Hex, "FFCA28")

		local hex = Override.Parse("|*")
		expect.equal(hex.Icon, nil)
		expect.equal(hex.Hex, Override.THEME)
		expect.equal(Override.Parse("*|*").Kind, "Auto")
		expect.equal(Override.Parse("**|").Kind, "Auto")
	end,

	["two theme parts format to nothing"] = function(expect)
		expect.equal(Override.Format("Custom", "*", "*"), nil)
		expect.equal(Override.Format("Custom", "*", nil), "*|")
		expect.equal(Override.Format("Custom", "7", "*"), "7|*")
	end,

	["resolve fills theme parts from the rule"] = function(expect)
		local rule = { Text = "a", Mode = "Strict", Icon = "42", Hex = "00FF00" }
		local icon, hex = Override.Resolve(Override.Parse("*|FFCA28"), rule)
		expect.equal(icon, "42")
		expect.equal(hex, "FFCA28")

		icon, hex = Override.Resolve(Override.Parse("9|*"), nil)
		expect.equal(icon, "9")
		expect.equal(hex, nil)

		icon, hex = Override.Resolve(Override.Parse("|*"), rule)
		expect.equal(icon, nil)
		expect.equal(hex, "00FF00")
	end,

	["opting out keeps a custom look for later"] = function(expect)
		expect.equal(Override.OptOut(nil), "off")
		expect.equal(Override.OptOut("123|FFCA28"), "off|123|FFCA28")
		expect.equal(Override.OptOut("off|123|FFCA28"), "off|123|FFCA28")
		expect.equal(Override.Parse("off|123|FFCA28").Kind, "Off")
		expect.equal(Override.Parse("off|junk").Kind, "Off")
		expect.equal(Override.OptIn("off|123|FFCA28"), "123|FFCA28")
		expect.equal(Override.OptIn("off"), nil)
		expect.equal(Override.OptIn("off|junk"), nil)
		expect.equal(Override.OptIn("123|FFCA28"), nil)
	end,
}
