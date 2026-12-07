--!strict

--[=[
	Text helpers the panel uses to show and search rules. No Roblox API is used here, so they are
	tested under Lune.

	@class Text
]=]

local Text = {}

--[=[
	@param text string -- names split by commas
	@return { string } -- the names, trimmed, without empty ones
]=]
function Text.Split(text: string): { string }
	local names = {}

	for name in string.gmatch(text, "[^,]+") do
		local trimmed = string.gsub(name, "^%s*(.-)%s*$", "%1")

		if trimmed ~= "" then
			table.insert(names, trimmed)
		end
	end

	return names
end

--[=[
	@param text string
	@return string -- `text` safe to show in a RichText label
]=]
function Text.Escape(text: string): string
	return (string.gsub(text, "[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" }))
end

--[=[
	@param text string -- a rule's text, names split by commas
	@param dimHex string? -- when given, RichText with the "+N" part in this RRGGBB colour
	@return string -- the first three names and how many more, so a long list fits one line
]=]
function Text.Summary(text: string, dimHex: string?): string
	local names = Text.Split(text)

	if #names == 0 then
		return "New rule"
	end

	local shown = table.concat(names, ", ", 1, math.min(#names, 3))

	if #names <= 3 then
		return if dimHex then Text.Escape(shown) else shown
	end

	return if dimHex
		then `{Text.Escape(shown)} <font color="#{dimHex}">+{#names - 3}</font>`
		else `{shown} +{#names - 3}`
end

--[=[
	@param text string
	@param query string
	@return boolean -- whether `text` holds `query`, ignoring case; an empty query matches all
]=]
function Text.Found(text: string, query: string): boolean
	return query == "" or string.find(string.lower(text), string.lower(query), 1, true) ~= nil
end

return Text
