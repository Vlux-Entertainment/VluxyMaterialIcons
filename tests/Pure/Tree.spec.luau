--!strict

local Tree = require("../../src/Pure/Tree")

--[[
	@return { Tree.Node<string> } -- two roots: A holds B (with B1 under it) and an empty C; D is unscanned
]]
local function sample(): { Tree.Node<string> }
	local b1: Tree.Node<string> = { Key = "B1", Path = {}, Children = {} }
	local b: Tree.Node<string> = { Key = "B", Path = { "Part" }, Children = { b1 } }
	local c: Tree.Node<string> = { Key = "C", Path = {}, Children = {} }

	return {
		{ Key = "A", Path = {}, Children = { b, c } },
		{ Key = "D", Path = {}, Children = nil },
	}
end

--[[
	@param rows { Tree.Row<string> }
	@return string -- the keys joined, to compare in one check
]]
local function keys(rows: { Tree.Row<string> }): string
	local out = {}

	for _, row in rows do
		table.insert(out, `{row.Node.Key}{row.Depth}`)
	end

	return table.concat(out, ",")
end

return {
	["collapsed roots show only themselves"] = function(expect)
		expect.equal(keys(Tree.Flatten(sample(), {})), "A0,D0")
	end,

	["expanded nodes show their children one level deeper"] = function(expect)
		local rows = Tree.Flatten(sample(), { A = true, B = true })

		expect.equal(keys(rows), "A0,B1,B12,C1,D0")
		expect.truthy(rows[1].Expanded)
		expect.falsy(rows[4].HasChildren, "a scanned empty node has no arrow")
		expect.truthy(rows[5].HasChildren, "an unscanned node keeps its arrow")
	end,

	["an expanded child under a collapsed parent stays hidden"] = function(expect)
		expect.equal(keys(Tree.Flatten(sample(), { B = true })), "A0,D0")
	end,

	["an expanded unscanned node is loading"] = function(expect)
		local rows = Tree.Flatten(sample(), { D = true })

		expect.truthy(rows[2].Loading)
		expect.falsy(rows[1].Loading)
	end,

	["a range runs in row order either way"] = function(expect)
		local rows = Tree.Flatten(sample(), { A = true, B = true })

		expect.equal(table.concat(Tree.RangeBetween(rows, "B", "D"), ","), "B,B1,C,D")
		expect.equal(table.concat(Tree.RangeBetween(rows, "D", "B"), ","), "B,B1,C,D")
		expect.equal(table.concat(Tree.RangeBetween(rows, "C", "C"), ","), "C")
	end,

	["a hidden anchor picks only the clicked row"] = function(expect)
		local rows = Tree.Flatten(sample(), {})

		expect.equal(table.concat(Tree.RangeBetween(rows, "B", "D"), ","), "D")
		expect.equal(#Tree.RangeBetween(rows, "A", "B"), 0)
	end,

	["a path label joins the in-between names"] = function(expect)
		expect.equal(Tree.PathLabel({ "Part", "Sounds" }), "Part › Sounds")
		expect.equal(Tree.PathLabel({}), "")
	end,
}
