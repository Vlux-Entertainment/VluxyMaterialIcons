--!strict

local Themes = require("../../src/Pure/Themes")

return {
	["icon names read the theme, the file or the id"] = function(expect)
		expect.equal(Themes.IconName("139521905783604"), "folder-temp")
		expect.equal(Themes.IconName("rbxasset://studio_svg_textures/Shared/Dark/Standard/Folder.png"), "Folder")
		expect.equal(Themes.IconName("123"), "123")
	end,
}
