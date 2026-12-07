--!strict

--[=[
	A folder's or model's own choice, kept in its `VluxyMaterialIcons_Override` attribute: absent
	means Auto (the theme decides), "off" opts it out ("off|icon|RRGGBB" keeps a custom look for when it is
	turned back on), and "icon|RRGGBB" gives it a custom look where
	an empty part means none and "*" means the theme's. Anything else counts as Auto.

	@class Override
]=]

local Hex = require("./Hex")
local Rules = require("./Rules")

--[=[
	@interface Override
	@within Override
	.Kind string -- "Auto", "Off" or "Custom"
	.Icon string? -- Custom only: a cleaned icon (Rules.CleanIcon), Override.THEME, or nil for none
	.Hex string? -- Custom only: RRGGBB, Override.THEME, or nil for none
	.Kept string? -- Off only: the custom value kept for when it is turned back on
]=]
export type Override = { Kind: string, Icon: string?, Hex: string?, Kept: string? }

local Override = {}

--[=[
	@prop Attribute string
	@within Override
	The attribute's name.
]=]
Override.Attribute = "VluxyMaterialIcons_Override"

--[=[
	@prop THEME string
	@within Override
	A part's value when that part comes from the theme.
]=]
Override.THEME = "*"

local THEME = Override.THEME
local AUTO: Override = table.freeze({ Kind = "Auto" }) :: any

--[[ @return (string?, boolean) -- the part's value and whether it was valid ]]
local function part(text: string, clean: (string) -> string?): (string?, boolean)
	if text == "" then
		return nil, true
	elseif text == THEME then
		return THEME, true
	end

	local value = clean(text)

	return value, value ~= nil
end

--[=[
	@param value any -- the attribute's value
	@return Override -- Auto for nil, "*|*" and anything that is not a valid value
]=]
function Override.Parse(value: any): Override
	if value == "off" then
		return { Kind = "Off" }
	elseif type(value) ~= "string" then
		return AUTO
	end

	local kept = string.match(value, "^off|(.*)$")

	if kept then
		return { Kind = "Off", Kept = if Override.Parse(kept).Kind == "Custom" then kept else nil }
	end

	local iconText, hexText = string.match(value, "^([^|]*)|([^|]*)$")

	if not iconText or not hexText then
		return AUTO
	end

	local icon, iconOk = part(iconText, Rules.CleanIcon)
	local hex, hexOk = part(hexText, Hex.Parse)

	if not iconOk or not hexOk or (icon == THEME and hex == THEME) then
		return AUTO
	end

	return { Kind = "Custom", Icon = icon, Hex = hex }
end

--[=[
	@param kind string -- "Auto", "Off" or "Custom"
	@param icon string? -- Custom only
	@param hex string? -- Custom only
	@return string? -- the attribute's value; nil for Auto and for a Custom of two theme parts
]=]
function Override.Format(kind: string, icon: string?, hex: string?): string?
	if kind == "Off" then
		return "off"
	elseif kind == "Custom" and not (icon == THEME and hex == THEME) then
		return `{icon or ""}|{hex or ""}`
	end

	return nil
end

--[=[
	@param value any -- the attribute's value
	@return string -- the value that opts it out and keeps its custom look, if it has one
]=]
function Override.OptOut(value: any): string
	local old = Override.Parse(value)

	if old.Kind == "Custom" then
		return `off|{value}`
	end

	return if old.Kept then `off|{old.Kept}` else "off"
end

--[=[
	@param value any -- the attribute's value
	@return string? -- the value that opts it back in: its kept custom look, else nil for Auto
]=]
function Override.OptIn(value: any): string?
	return Override.Parse(value).Kept
end

--[=[
	@param override Override -- a Custom one
	@param rule Rules.Rule? -- the theme's rule for the item's name
	@return string? -- the icon to show, with theme parts taken from the rule
	@return string? -- the tint to show, likewise
]=]
function Override.Resolve(override: Override, rule: Rules.Rule?): (string?, string?)
	local icon = if override.Icon == THEME then rule and rule.Icon else override.Icon
	local hex = if override.Hex == THEME then rule and rule.Hex else override.Hex

	return icon, hex
end

return Override
