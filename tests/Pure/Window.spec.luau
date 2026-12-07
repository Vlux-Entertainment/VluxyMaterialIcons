--!strict

local Window = require("../../src/Pure/Window")

local ROW = 10

return {
	["with no open rule the view picks its rows plus padding"] = function(expect)
		local first, last = Window.Range(100, nil, 0, 200, 100, ROW, 2)

		expect.equal(first, 18)
		expect.equal(last, 32)
		expect.equal(Window.Top(5, nil, 0, ROW), 50)
	end,

	["an open rule above the view shifts the rows below it"] = function(expect)
		local first, last = Window.Range(100, 3, 50, 200, 100, ROW, 0)

		expect.equal(first, 15)
		expect.equal(last, 25)
		expect.equal(Window.Top(4, 3, 50, ROW), 90)
		expect.equal(Window.Top(3, 3, 50, ROW), 30)
	end,

	["an open rule below the view changes nothing"] = function(expect)
		local first, last = Window.Range(100, 80, 50, 200, 100, ROW, 0)

		expect.equal(first, 20)
		expect.equal(last, 30)
	end,

	["an open rule inside the view keeps the rows after its editor"] = function(expect)
		local first, last = Window.Range(100, 22, 50, 200, 100, ROW, 0)

		expect.equal(first, 20)
		expect.equal(last, 25)
	end,

	["a view inside the open editor still builds the open rule"] = function(expect)
		local first, last = Window.Range(100, 5, 1000, 300, 100, ROW, 0)

		expect.equal(first, 5)
		expect.equal(last, 5)
		expect.equal(Window.SlotAt(500, 5, 1000, ROW), 5)
	end,

	["an empty list builds nothing"] = function(expect)
		local first, last = Window.Range(0, nil, 0, 0, 100, ROW, 5)

		expect.truthy(last < first)
	end,
}
