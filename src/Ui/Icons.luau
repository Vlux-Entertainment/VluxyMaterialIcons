--!strict
--# selene: allow(mixed_table)

--[=[
	The few Material Icons (Google, Apache 2.0) the panel draws. They are cut from public sprite
	sheets, so each entry gives the image and the 96 px square to show from it.

	@class Icons
]=]

local vide = require("../Packages/vide")

local create = vide.create :: any

--[=[
	@type Name "Settings" | "Delete" | "Search" | "Power" | "ExpandMore" | "ChevronRight" | "Add" | "Copy" | "Refresh" | "Check" | "Lock" | "Share" | "Close" | "ArrowUp" | "ArrowDown" | "Edit" | "Block"
	@within Icons
]=]
local SHEETS: { [string]: { string | Vector2 } } = {
	Settings = { "rbxassetid://8445471332", Vector2.new(604, 404) },
	Delete = { "rbxassetid://8445470559", Vector2.new(604, 104) },
	Search = { "rbxassetid://8445471332", Vector2.new(204, 104) },
	Power = { "rbxassetid://8445471332", Vector2.new(604, 104) },
	ExpandMore = { "rbxassetid://8445470559", Vector2.new(4, 704) },
	ChevronRight = { "rbxassetid://8445471173", Vector2.new(204, 604) },
	Add = { "rbxassetid://8445470984", Vector2.new(804, 704) },
	Copy = { "rbxassetid://8445470559", Vector2.new(204, 804) },
	Refresh = { "rbxassetid://8445471499", Vector2.new(104, 704) },
	Check = { "rbxassetid://8445471173", Vector2.new(504, 604) },
	Lock = { "rbxassetid://8445472085", Vector2.new(4, 104) },
	Share = { "rbxassetid://8445471332", Vector2.new(504, 404) },
	Close = { "rbxassetid://8445470984", Vector2.new(304, 304) },
	ArrowUp = { "rbxassetid://8445470826", Vector2.new(304, 404) },
	ArrowDown = { "rbxassetid://8445470826", Vector2.new(704, 404) },
	Edit = { "rbxassetid://8445470559", Vector2.new(704, 504) },
	Block = { "rbxassetid://8445470826", Vector2.new(304, 304) },
}

--[=[
	@param name string | () -> string -- an icon Name
	@param props { [any]: any } -- extra ImageLabel properties and children; Size defaults to 18 px
	@return ImageLabel
]=]
local function Icon(name: any, props: { [any]: any }): any
	local function entry(): { string | Vector2 }
		return SHEETS[if type(name) == "function" then name() else name]
	end

	props.BackgroundTransparency = 1
	props.Size = props.Size or UDim2.fromOffset(18, 18)
	props.Image = function()
		return entry()[1]
	end
	props.ImageRectOffset = function()
		return entry()[2]
	end
	props.ImageRectSize = Vector2.new(96, 96)

	return create("ImageLabel")(props)
end

return Icon
