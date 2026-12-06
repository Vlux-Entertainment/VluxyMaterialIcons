--!strict

--[=[
	Decides a folder's or model's look (icon and tint) from its name. A strict rule matches the whole name; a keyword rule
	matches part of it. Strict rules are checked first, then keyword rules in list order, and the
	first match wins. A name nothing matches gets nil, so the instance is left alone. No Roblox API is
	used here, so it is tested under Lune.

	@class Rules
]=]

--[=[
	@interface Rule
	@within Rules
	.Text string -- the name, or the keyword
	.Hex string -- the tint, as RRGGBB
	.Icon string? -- the Explorer icon's image asset id, digits only; nil keeps the class icon
	.Mode string -- "Strict", "Contains", "StartsWith" or "EndsWith"
	.CaseSensitive boolean?
]=]
export type Rule = { Text: string, Hex: string, Icon: string?, Mode: string, CaseSensitive: boolean? }

local Rules = {}

--[[
	@param rule Rule
	@param name string
	@return boolean -- whether the rule matches the name
]]
local function matches(rule: Rule, name: string): boolean
	local text, subject = rule.Text, name

	if not rule.CaseSensitive then
		text, subject = string.lower(text), string.lower(name)
	end

	if text == "" then
		return false
	elseif rule.Mode == "Strict" then
		return subject == text
	elseif rule.Mode == "StartsWith" then
		return string.sub(subject, 1, #text) == text
	elseif rule.Mode == "EndsWith" then
		return string.sub(subject, -#text) == text
	end

	return string.find(subject, text, 1, true) ~= nil
end

--[=[
	@param name string
	@param rules { Rule } -- in priority order within each kind
	@return Rule? -- the winning rule, or nil when none matches
]=]
function Rules.Match(name: string, rules: { Rule }): Rule?
	for _, strictOnly in { true, false } do
		for _, rule in rules do
			if (rule.Mode == "Strict") == strictOnly and matches(rule, name) then
				return rule
			end
		end
	end

	return nil
end

return Rules
