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
	@param text string
	@param hex string
	@param mode string?
	@return Rules.Rule -- a rule that ignores case; the mode is Contains unless given
]]
local function rule(text: string, hex: string, mode: string?): Rules.Rule
	return { Text = text, Hex = hex, Mode = mode or "Contains" }
end

--[=[
	@prop Builtin { Theme }
	@within Themes
]=]
local Builtin: { Theme } = {
	{
		Name = "Architecture",
		Rules = {
			rule("Wall", "C9B79C"),
			rule("Floor", "8D6E63"),
			rule("Roof", "B5483A"),
			rule("Door", "D99A3D"),
			rule("Window", "6FB1D6"),
			rule("Stair", "A38F7A"),
		},
	},
	{
		Name = "Material",
		Rules = {
			rule("Wood", "A9743F"),
			rule("Stone", "8A8D91"),
			rule("Metal", "B0BEC5"),
			rule("Glass", "81D4FA"),
			rule("Brick", "C0563A"),
			rule("Grass", "66BB6A"),
		},
	},
	{
		Name = "Pastel",
		Rules = {
			rule("Script", "A7C7E7"),
			rule("Model", "F7C6D9"),
			rule("Prop", "C5E8B7"),
			rule("Gui", "FDE2A4"),
			rule("Sound", "D7C4F0"),
			rule("Effect", "FFD1BA"),
		},
	},
	{
		Name = "High contrast",
		Rules = {
			rule("Script", "FFFF00"),
			rule("Model", "00FFFF"),
			rule("Prop", "FF00FF"),
			rule("Gui", "00FF00"),
			rule("Sound", "FF8000"),
			rule("Effect", "FF3030"),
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
