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
	@return string? -- an rbxasset:// path as is, else the asset id's digits, else nil. Accepted:
		an rbxasset:// path, bare digits, rbxassetid://digits, a link with `id=digits`
		(asset or rbxthumb), or a roblox.com store or library link ending in the id
]=]
function Rules.CleanIcon(text: string): string?
	return string.match(text, "^%s*(rbxasset://[%w_/%.@%-]+)%s*$")
		or string.match(text, "^%s*(%d+)%s*$")
		or string.match(text, "^%s*rbxassetid://(%d+)")
		or string.match(text, "[?&]id=(%d+)")
		or string.match(text, "roblox%.com/[%w/%-]-/(%d+)")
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

-- weak values, so texts no compiled list still uses can be collected
local parsed: { [string]: { { string } } } = setmetatable({}, { __mode = "v" }) :: any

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
	@param rule Rule -- a rule of any mode but Words
	@param text string -- the rule's text, lower case unless the rule is case sensitive
	@param name string
	@param lower string -- the name in lower case
	@return boolean -- whether the rule matches the name
]]
local function matches(rule: Rule, text: string, name: string, lower: string): boolean
	local subject = if rule.CaseSensitive then name else lower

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

type Compiled = { Index: { [string]: { number } }, Others: { number }, Texts: { [number]: string } }

-- shortcut: keyed by table identity, so a rules list changed in place keeps its old compile; lists are replaced, never mutated
local compiled: { [{ Rule }]: Compiled } = setmetatable({}, { __mode = "k" }) :: any

--[[
	@param rules { Rule }
	@return Compiled -- Words rules by the first word of each name, the other rules' positions, and
		their texts in the case they compare in
]]
local function compile(rules: { Rule }): Compiled
	local cached = compiled[rules]

	if cached then
		return cached
	end

	local out: Compiled = { Index = {}, Others = {}, Texts = {} }

	for index, rule in rules do
		if rule.Mode == "Words" then
			for _, wanted in entries(rule.Text) do
				local first = wanted[1]

				if first then
					local list = out.Index[first] or {}

					if list[#list] ~= index then
						table.insert(list, index)
					end

					out.Index[first] = list
				end
			end
		else
			table.insert(out.Others, index)
			out.Texts[index] = if rule.CaseSensitive then rule.Text else string.lower(rule.Text)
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
	local seen: { [number]: boolean } = {}
	-- only rules that could match: Words rules sharing a word with the name, and every other rule
	local candidates = table.clone(list.Others)

	for _, word in words do
		for _, index in list.Index[word] or {} :: { number } do
			if not seen[index] then
				seen[index] = true
				table.insert(candidates, index)
			end
		end
	end

	if #candidates == 0 then
		return nil
	end

	table.sort(candidates)

	local lower = string.lower(name)

	for _, index in candidates do
		local rule = rules[index]

		if
			(rule.Mode == "Strict" and matches(rule, list.Texts[index], name, lower))
			or (rule.Mode == "Words" and wordsMatch(words, rule.Text, true))
		then
			return rule
		end
	end

	for _, index in candidates do
		local rule = rules[index]

		if
			if rule.Mode == "Words"
				then wordsMatch(words, rule.Text, false)
				else matches(rule, list.Texts[index], name, lower)
		then
			return rule
		end
	end

	return nil
end

return Rules
