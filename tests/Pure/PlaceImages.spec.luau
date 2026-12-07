--!strict

local PlaceImages = require("../../src/Pure/PlaceImages")

return {
	["images are cleaned, kept once with their names, and skipped when owned"] = function(expect)
		local found = PlaceImages.New({ ["99"] = true }, 10)

		PlaceImages.Add(found, "rbxassetid://123", "Door")
		PlaceImages.Add(found, "http://www.roblox.com/asset/?id=123", "Window")
		PlaceImages.Add(found, "rbxassetid://123", "Door")
		PlaceImages.Add(found, "rbxasset://textures/face.png", "Head")
		PlaceImages.Add(found, "", "Blank")
		PlaceImages.Add(found, "rbxassetid://99", "Themed")

		expect.equal(#found.List, 2)
		expect.equal(found.List[1].Icon, "123")
		expect.equal(table.concat(found.List[1].Names, ","), "Door,Window")
		expect.equal(found.List[2].Icon, "rbxasset://textures/face.png")
	end,

	["the collection stops at its cap"] = function(expect)
		local found = PlaceImages.New({}, 2)

		expect.truthy(PlaceImages.Add(found, "1001", "A"))
		expect.falsy(PlaceImages.Add(found, "1002", "B"))
		expect.falsy(PlaceImages.Add(found, "1003", "C"))
		expect.equal(#found.List, 2)
	end,
}
