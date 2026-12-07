--!strict

--[=[
	A folder's or model's own choice, kept in its `VluxyMaterialIcons_Override` attribute: absent
	means Auto (the theme decides), "off" opts it out, and "icon|RRGGBB" gives it a custom look where
	either part may be empty. Anything else counts as Auto. No Roblox API is used here.

	@class Override
]=]

local Hex = require("./Hex")
local Rules = require("./Rules")

--[=[
	@interface Override
	@within Override
	.Kind string -- "Auto", "Off" or "Custom"
	.Icon string? -- a cleaned icon (Rules.CleanIcon), Custom only
	.Hex string? -- RRGGBB, Custom only
]=]
export type Override = { Kind: string, Icon: string?, Hex: string? }

local Override = {}

--[=[
	@prop Attribute string
	@within Override
	The attribute's name.
]=]
Override.Attribute = "VluxyMaterialIcons_Override"

local AUTO: Override = table.freeze({ Kind = "Auto" }) :: any

--[=[
	@param value any -- the attribute's value
	@return Override -- Auto for nil and for anything that is not a valid value
]=]
function Override.Parse(value: any): Override
	if value == "off" then
		return { Kind = "Off" }
	elseif type(value) ~= "string" then
		return AUTO
	end

	local iconText, hexText = string.match(value, "^([^|]*)|([^|]*)$")

	if not iconText or not hexText then
		return AUTO
	end

	local icon = if iconText == "" then nil else Rules.CleanIcon(iconText)
	local hex = if hexText == "" then nil else Hex.Parse(hexText)

	if (iconText ~= "" and not icon) or (hexText ~= "" and not hex) then
		return AUTO
	end

	return { Kind = "Custom", Icon = icon, Hex = hex }
end

--[=[
	@param kind string -- "Auto", "Off" or "Custom"
	@param icon string? -- Custom only
	@param hex string? -- Custom only
	@return string? -- the attribute's value; nil for Auto, which clears it
]=]
function Override.Format(kind: string, icon: string?, hex: string?): string?
	if kind == "Off" then
		return "off"
	elseif kind == "Custom" then
		return `{icon or ""}|{hex or ""}`
	end

	return nil
end

return Override
