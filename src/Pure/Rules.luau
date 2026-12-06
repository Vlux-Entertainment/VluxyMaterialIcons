--!strict

--[=[
	Decides a folder's or model's look (icon and tint) from its name. A Words rule lists names and
	matches whole words, so "SoundEffects" and "Map1" match "sound" and "map". Strict rules and exact
	Words matches go first, then the rest in list order. No Roblox API is used here.

	@class Rules
]=]

--[=[
	@interface Rule
	@within Rules
	.Text string -- the name or keyword; for Words, names split by commas
	.Hex string? -- the tint, as RRGGBB; nil keeps the folder's own tint
	.Icon string? -- an image asset id (digits) or an rbxasset:// path; nil keeps the class icon
	.Mode string -- "Words", "Strict", "Contains", "StartsWith" or "EndsWith"
	.CaseSensitive boolean? -- Words always ignores case
]=]
export type Rule = { Text: string, Hex: string?, Icon: string?, Mode: string, CaseSensitive: boolean? }

local Rules = {}

--[=[
	@param text string -- what the user typed or what was saved
	@return string? -- an rbxasset:// path as is, else the asset id's digits, else nil
]=]
function Rules.CleanIcon(text: string): string?
	return string.match(text, "^%s*(rbxasset://[%w_/%.@%-]+)%s*$") or string.match(text, "%d+")
end

--[=[
	@param icon string -- a cleaned icon
	@return string -- the URI to load it from
]=]
function Rules.IconUri(icon: string): string
	return if string.sub(icon, 1, 11) == "rbxasset://" then icon else "rbxassetid://" .. icon
end

--[[
	@param word string -- lower case
	@return string -- the word without a plural ending, so "sounds" and "sound" compare equal
]]
local function singular(word: string): string
	if #word > 3 and string.sub(word, -3) == "ies" then
		return string.sub(word, 1, -4) .. "y"
	elseif #word > 2 and string.sub(word, -1) == "s" and string.sub(word, -2) ~= "ss" then
		return string.sub(word, 1, -2)
	end

	return word
end

--[=[
	Splits a name into lower-case singular words at spaces, symbols, digits and case changes.

	@param name string
	@return { string } -- "GUIShop_2Sounds" gives { "gui", "shop", "sound" }
]=]
function Rules.Words(name: string): { string }
	local spaced = string.gsub(name, "(%l)(%u)", "%1 %2")
	spaced = string.gsub(spaced, "(%u)(%u%l)", "%1 %2")
	local words = {}

	for word in string.gmatch(spaced, "%a+") do
		table.insert(words, singular(string.lower(word)))
	end

	return words
end

local parsed: { [string]: { { string } } } = {}

--[[
	@param text string -- a rule's comma-separated names
	@return { { string } } -- each name split into words, worked out once per text
]]
local function entries(text: string): { { string } }
	local cached = parsed[text]

	if cached then
		return cached
	end

	local list: { { string } } = {}

	for entry in string.gmatch(text, "[^,]+") do
		table.insert(list, Rules.Words(entry))
	end

	parsed[text] = list

	return list
end

--[[
	@param words { string } -- the instance name's words
	@param text string -- the rule's comma-separated names
	@param exact boolean -- whole name only, or any run of words inside it
	@return boolean
]]
local function wordsMatch(words: { string }, text: string, exact: boolean): boolean
	for _, wanted in entries(text) do
		local last = if exact then 1 else #words - #wanted + 1

		if #wanted > 0 and (not exact or #wanted == #words) then
			for start = 1, last do
				local all = true

				for offset, word in wanted do
					if words[start + offset - 1] ~= word then
						all = false
						break
					end
				end

				if all then
					return true
				end
			end
		end
	end

	return false
end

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

type Compiled = { Words: { [string]: boolean }, AllWords: boolean }

-- shortcut: keyed by table identity, so a rules list changed in place keeps its old compile; lists are replaced, never mutated
local compiled: { [{ Rule }]: Compiled } = setmetatable({}, { __mode = "k" }) :: any

--[[
	@param rules { Rule }
	@return Compiled -- every word in the list's Words rules, and whether every rule is a Words rule
]]
local function compile(rules: { Rule }): Compiled
	local cached = compiled[rules]

	if cached then
		return cached
	end

	local out: Compiled = { Words = {}, AllWords = true }

	for _, rule in rules do
		if rule.Mode == "Words" then
			for _, wanted in entries(rule.Text) do
				for _, word in wanted do
					out.Words[word] = true
				end
			end
		else
			out.AllWords = false
		end
	end

	compiled[rules] = out

	return out
end

--[=[
	@param name string
	@param rules { Rule } -- in priority order within each kind
	@param nameWords { string }? -- `Rules.Words(name)`, when the caller already has it
	@return Rule? -- the winning rule, or nil when none matches
]=]
function Rules.Match(name: string, rules: { Rule }, nameWords: { string }?): Rule?
	local words = nameWords or Rules.Words(name)
	local list = compile(rules)

	if list.AllWords then
		local any = false

		for _, word in words do
			any = any or list.Words[word] == true
		end

		if not any then
			return nil
		end
	end

	for _, rule in rules do
		if
			(rule.Mode == "Strict" and matches(rule, name))
			or (rule.Mode == "Words" and wordsMatch(words, rule.Text, true))
		then
			return rule
		end
	end

	for _, rule in rules do
		if if rule.Mode == "Words" then wordsMatch(words, rule.Text, false) else matches(rule, name) then
			return rule
		end
	end

	return nil
end

return Rules
