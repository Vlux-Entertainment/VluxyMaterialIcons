--!strict

--[=[
	The shape of the Folders page's tree: nodes, the flat row list a windowed view builds from, and
	Shift-range picks over those rows. Keys are opaque, so no Roblox API is used here.

	@class Tree
]=]

--[=[
	@interface Node
	@within Tree
	.Key K -- what the node stands for
	.Path { K } -- the hidden things between the node and its shown parent, top first
	.Children { Node<K> }? -- nil until the node's children were scanned
]=]
export type Node<K> = { Key: K, Path: { K }, Children: { Node<K> }? }

--[=[
	@interface Row
	@within Tree
	.Node Node<K>
	.Depth number -- 0 for a root
	.Expanded boolean
	.Loading boolean -- expanded, but its children are not scanned yet
	.HasChildren boolean -- true until a scan finds none, so the arrow shows
]=]
export type Row<K> = { Node: Node<K>, Depth: number, Expanded: boolean, Loading: boolean, HasChildren: boolean }

local SEPARATOR = " › "

local Tree = {}

--[[
	@param nodes { Node<K> }
	@param expanded { [K]: boolean }
	@param depth number
	@param rows { Row<K> } -- filled in place
]]
local function walk<K>(nodes: { Node<K> }, expanded: { [K]: boolean }, depth: number, rows: { Row<K> })
	for _, node in nodes do
		local open = expanded[node.Key] == true
		local children = node.Children

		table.insert(rows, {
			Node = node,
			Depth = depth,
			Expanded = open,
			Loading = open and children == nil,
			HasChildren = children == nil or #children > 0,
		})

		if open and children then
			walk(children, expanded, depth + 1, rows)
		end
	end
end

--[=[
	@param nodes { Node<K> } -- the roots, in order
	@param expanded { [K]: boolean } -- the keys whose children show
	@return { Row<K> } -- every shown node, top to bottom
]=]
function Tree.Flatten<K>(nodes: { Node<K> }, expanded: { [K]: boolean }): { Row<K> }
	local rows: { Row<K> } = {}

	walk(nodes, expanded, 0, rows)

	return rows
end

--[=[
	@param rows { Row<K> }
	@param from K -- the anchor, the last plain click
	@param to K -- the Shift-clicked key
	@return { K } -- the keys from `from` to `to` in row order; only `to` when the anchor is not shown,
		none when `to` is not shown
]=]
function Tree.RangeBetween<K>(rows: { Row<K> }, from: K, to: K): { K }
	local a, b = nil :: number?, nil :: number?

	for index, row in rows do
		if row.Node.Key == from then
			a = index
		end

		if row.Node.Key == to then
			b = index
		end
	end

	if not b then
		return {}
	elseif not a then
		return { to }
	end

	local keys: { K } = {}

	for index = math.min(a, b), math.max(a, b) do
		table.insert(keys, rows[index].Node.Key)
	end

	return keys
end

--[=[
	@param names { string } -- the in-between names, top first
	@return string -- the dim prefix such as "Part › Sounds", or "" when there are none
]=]
function Tree.PathLabel(names: { string }): string
	return table.concat(names, SEPARATOR)
end

return Tree
