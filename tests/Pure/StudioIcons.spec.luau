--!strict

local StudioIcons = require("../../src/Pure/StudioIcons")

return {
	["every set is non-empty, sorted and unique, with rbxasset paths"] = function(expect)
		expect.equal(#StudioIcons.Sets, 3)

		for _, set in StudioIcons.Sets do
			expect.truthy(#set.Icons > 0, `{set.Name} is empty`)

			for index, entry in set.Icons do
				local previous = set.Icons[index - 1]

				if previous then
					expect.truthy(previous.Name < entry.Name, `{set.Name}: {previous.Name} before {entry.Name}`)
				end

				local uri = StudioIcons.Uri(set, entry)

				expect.equal(string.sub(uri, 1, 31), "rbxasset://studio_svg_textures/")
				expect.equal(string.find(uri, "@", 1, true), nil)
			end
		end
	end,
}
