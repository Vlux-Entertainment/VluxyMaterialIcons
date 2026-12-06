--!strict

--[=[
	Colors written as RRGGBB text. The panel lets people type them, so this cleans up what was typed
	and turns it into channels. No Roblox API is used here, so it is tested under Lune.

	@class Hex
]=]

local Hex = {}

--[=[
	@param text string -- as typed, such as "#ff8800", "f80" or " FF8800 "
	@return string? -- the color as uppercase RRGGBB, or nil when it is not a color
]=]
function Hex.Parse(text: string): string?
	local trimmed = string.gsub(text, "^%s*#?(.-)%s*$", "%1")
	local digits = string.upper(trimmed)

	if string.find(digits, "^%x%x%x$") then
		digits = (string.gsub(digits, "%x", "%0%0"))
	end

	if string.find(digits, "^%x%x%x%x%x%x$") then
		return digits
	end

	return nil
end

--[=[
	@param hex string -- RRGGBB
	@return number -- red, 0 to 255
	@return number -- green
	@return number -- blue
]=]
function Hex.ToRgb(hex: string): (number, number, number)
	local value = tonumber((string.gsub(hex, "^#", "")), 16) or 0

	return bit32.rshift(value, 16), bit32.band(bit32.rshift(value, 8), 255), bit32.band(value, 255)
end

return Hex
