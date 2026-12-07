--!strict

local StudioIcons = require("../../src/Pure/StudioIcons")
local Themes = require("../../src/Pure/Themes")

return {
	["the Studio themes use real Studio icons and no name twice"] = function(expect)
		local known = {}

		for _, set in StudioIcons.Sets do
			for _, entry in set.Icons do
				known[StudioIcons.Uri(set, entry)] = true
			end
		end

		for _, name in { "StudioClasses", "StudioGlyphs" } do
			local theme = Themes.FindBuiltin(name)

			expect.truthy(theme ~= nil, `{name} is missing`)

			local seen = {}

			for _, rule in (theme :: Themes.Theme).Rules do
				expect.truthy(rule.Icon ~= nil and known[rule.Icon], `{name}: unknown icon in "{rule.Text}"`)

				for word in string.gmatch(rule.Text, "[^,]+") do
					local trimmed = string.match(word, "^%s*(.-)%s*$") :: string

					expect.truthy(trimmed ~= "", `{name}: empty name in "{rule.Text}"`)
					expect.truthy(not seen[trimmed], `{name}: "{trimmed}" twice`)
					seen[trimmed] = true
				end
			end
		end
	end,
}
