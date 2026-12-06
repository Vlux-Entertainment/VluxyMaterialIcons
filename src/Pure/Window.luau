--!strict

--[=[
	The maths of a list that builds only the rows on screen. Every row is one height, except the open
	rule, whose editor adds `openExtra` under it. Slots count from 0. No Roblox API is used here.

	@class Window
]=]

local Window = {}

--[=[
	@param slot number
	@param openSlot number? -- the open rule's slot, or nil when none is open
	@param openExtra number -- the open editor's height under its row
	@param rowHeight number
	@return number -- the top of the slot, counting the open editor above it
]=]
function Window.Top(slot: number, openSlot: number?, openExtra: number, rowHeight: number): number
	return slot * rowHeight + if openSlot and slot > openSlot then openExtra else 0
end

--[=[
	@param y number -- a height inside the list
	@param openSlot number?
	@param openExtra number
	@param rowHeight number
	@return number -- the slot at that height; inside the open editor it is the open rule's slot
]=]
function Window.SlotAt(y: number, openSlot: number?, openExtra: number, rowHeight: number): number
	if openSlot and y > Window.Top(openSlot, openSlot, openExtra, rowHeight) + rowHeight then
		if y <= Window.Top(openSlot, openSlot, openExtra, rowHeight) + rowHeight + openExtra then
			return openSlot
		end

		y -= openExtra
	end

	return math.floor(y / rowHeight)
end

--[=[
	@param count number -- how many rows the list has
	@param openSlot number?
	@param openExtra number
	@param viewTop number -- the top of the view inside the list
	@param viewHeight number
	@param rowHeight number
	@param padding number -- extra rows built each side of the view
	@return number -- the first slot to build
	@return number -- the last slot to build; below the first when there is nothing to build
]=]
function Window.Range(
	count: number,
	openSlot: number?,
	openExtra: number,
	viewTop: number,
	viewHeight: number,
	rowHeight: number,
	padding: number
): (number, number)
	local first = math.max(Window.SlotAt(viewTop, openSlot, openExtra, rowHeight) - padding, 0)
	local last = math.min(Window.SlotAt(viewTop + viewHeight, openSlot, openExtra, rowHeight) + padding, count - 1)

	return first, last
end

return Window
