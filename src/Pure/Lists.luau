--!strict

--[=[
	Edits to the lists the panel shows: rules in a theme, and theme names. Every function returns a
	new list and leaves the one it was given alone, so a vide source holding the list notices the
	change. No Roblox API is used here, so it is tested under Lune.

	@class Lists
]=]

local Lists = {}

--[=[
	@param list { T }
	@param item T
	@return { T } -- the list with `item` at the end
]=]
function Lists.Add<T>(list: { T }, item: T): { T }
	local copy = table.clone(list)

	table.insert(copy, item)

	return copy
end

--[=[
	@param list { T }
	@param index number
	@param item T
	@return { T } -- the list with the entry at `index` replaced; an index outside it changes nothing
]=]
function Lists.Replace<T>(list: { T }, index: number, item: T): { T }
	local copy = table.clone(list)

	if copy[index] ~= nil then
		copy[index] = item
	end

	return copy
end

--[=[
	@param list { T }
	@param index number
	@return { T } -- the list without the entry at `index`
]=]
function Lists.Remove<T>(list: { T }, index: number): { T }
	local copy = table.clone(list)

	if copy[index] ~= nil then
		table.remove(copy, index)
	end

	return copy
end

--[=[
	@param list { T }
	@param index number
	@param step number -- -1 moves the entry up, 1 moves it down
	@return { T } -- the list with the entry moved; one already at the end stays put
]=]
function Lists.Move<T>(list: { T }, index: number, step: number): { T }
	local copy = table.clone(list)
	local target = index + step

	if copy[index] == nil or copy[target] == nil then
		return copy
	end

	copy[index], copy[target] = copy[target], copy[index]

	return copy
end

--[=[
	@param taken { string } -- the names in use
	@param base string
	@return string -- `base`, or `base 2`, `base 3`... when it is in use
]=]
function Lists.UniqueName(taken: { string }, base: string): string
	local used: { [string]: boolean } = {}

	for _, name in taken do
		used[name] = true
	end

	local name, count = base, 1

	while used[name] do
		count += 1
		name = `{base} {count}`
	end

	return name
end

return Lists
