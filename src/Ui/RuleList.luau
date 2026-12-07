--!strict
--# selene: allow(mixed_table)

--[=[
	The rule list under the theme list: a search box and the rules of one or more editors in one
	list. Only the rows on screen are built; Pure/Window works out which.

	@class RuleList
]=]

local Hint = require("./Hint")
local Kit = require("./Kit")
local RuleEditor = require("./RuleEditor")
local Rules = require("../Pure/Rules")
local Style = require("./Style")
local Text = require("../Pure/Text")
local Window = require("../Pure/Window")
local vide = require("../Packages/vide")

local create = vide.create :: any

local ROW_HEIGHT = Kit.RowHeight
local ROW_PADDING = Style.RowPadding
local TOAST_CLEARANCE = Kit.ToastClearance
local SEARCH_AFTER = Kit.SearchAfter
local KEY_SPAN = 100000
local EMPTY_RULE = { Text = "", Mode = "Words" }

local label = Kit.Label
local found = Text.Found
local searchBox = Kit.SearchBox
local nextOrder = Kit.NextOrder
local ruleRow = RuleEditor.Row

type RuleEditor = RuleEditor.RuleEditor

local RuleList = {}

--[=[
	@prop KEY_SPAN number
	@within RuleList
	A rule's key is its editor's place in the list times KEY_SPAN, plus its index.
]=]
RuleList.KEY_SPAN = KEY_SPAN

--[=[
	@within RuleList
	@param editors { RuleEditor } -- shown one after another in one list, such as yours then the theme's
	@param openKey vide.Source<number> -- the key of the open rule; a key is editor * KEY_SPAN + index
	@param quiet () -> boolean -- true for "None": it has no rules, so the empty text explains what Apply does
	@param query vide.Source<string> -- the search text; the caller owns it so it can clear it
	@return { any } -- a search box and the rules; only the rows on screen are built
]=]
local function ruleList(editors: { RuleEditor }, openKey: any, quiet: () -> boolean, query: any): { any }
	local openExtra = vide.source(0)
	local viewTop = vide.source(0)
	local viewHeight = vide.source(600)

	local words = vide.derive(function()
		return Rules.Words(query())
	end)

	--[[ @return { number } -- the keys of the rules that match the search, in order; worked out once per change ]]
	local matching = vide.derive(function(): { number }
		local out = {}
		local typed = query()

		for at, editor in editors do
			for index, rule in editor.Rules() do
				-- a search finds rules by their names, or the rule that would win for a folder name
				if found(rule.Text, typed) or Rules.Match(typed, { rule }, words()) then
					table.insert(out, at * KEY_SPAN + index)
				end
			end
		end

		return out
	end)

	--[[ @return { [number]: number } -- each matching rule's slot in the list, from 0; worked out once per change ]]
	local slots = vide.derive(function(): { [number]: number }
		local out = {}

		for slot, key in matching() do
			out[key] = slot - 1
		end

		return out
	end)

	--[[ @return number? -- the slot of the open rule, or nil when it is closed or filtered out ]]
	local function openSlot(): number?
		return slots()[openKey()]
	end

	--[[ @return number -- the top of a slot, counting the open editor's height above it ]]
	local function top(slot: number): number
		return Window.Top(slot, openSlot(), openExtra(), ROW_HEIGHT)
	end

	--[[ @return { number } -- the rules on screen plus a few each side; only these are built ]]
	local function shown(): { number }
		local hits = matching()
		local first, last =
			Window.Range(#hits, openSlot(), openExtra(), viewTop(), viewHeight(), ROW_HEIGHT, ROW_PADDING)

		return table.move(hits, first + 1, last + 1, 1, {})
	end

	--[[ @return number -- how many rules there are, searched or not ]]
	local function total(): number
		local count = 0

		for _, editor in editors do
			count += #editor.Rules()
		end

		return count
	end

	return {
		create("Frame")({
			Size = UDim2.new(1, 0, 0, Style.Height.Inline),
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			Visible = function()
				return total() > SEARCH_AFTER or query() ~= ""
			end,
			create("UIListLayout")({}),
			create("UIPadding")({
				PaddingLeft = UDim.new(0, Style.Space.M),
				PaddingRight = UDim.new(0, Style.Space.M),
			}),
			Hint.On("Search names, or type a folder name to find its rule"),
			searchBox(query, "Search or type a folder name"),
		}),
		label(
			function()
				if quiet() then
					return "Clear removes every icon and colour this plugin set."
				elseif total() == 0 then
					return "No rules yet"
				end

				return `No rules match "{query()}"`
			end,
			Style.TextFaint,
			function()
				return #matching() == 0
			end
		),
		create("Frame")({
			Size = function()
				local count = #matching()

				-- room under the last rule so the toast never covers it
				return UDim2.new(1, 0, 0, if count == 0 then 0 else top(count) + TOAST_CLEARANCE)
			end,
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			vide.action(function(instance: Instance)
				local container = instance :: GuiObject

				local connections: { RBXScriptConnection } = {}

				-- the scroller's signal outlives this list, so its connection is ended with the list
				vide.cleanup(function()
					for _, connection in connections do
						connection:Disconnect()
					end
				end)

				task.defer(function()
					local scroller = container:FindFirstAncestorWhichIsA("ScrollingFrame")

					if not scroller then
						return
					end

					local function measure()
						viewTop(scroller.AbsolutePosition.Y - container.AbsolutePosition.Y)
						viewHeight(scroller.AbsoluteSize.Y)
					end

					table.insert(connections, container:GetPropertyChangedSignal("AbsolutePosition"):Connect(measure))
					table.insert(connections, scroller:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure))
					measure()
				end)
			end),
			vide.values(shown, function(key: number)
				local editor = editors[key // KEY_SPAN]
				local index = key % KEY_SPAN

				return Kit.Own(create("Frame")({
					Size = UDim2.fromScale(1, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					Position = function()
						local slot = slots()[key]

						return UDim2.fromOffset(0, if slot then top(slot) else 0)
					end,
					vide.action(function(instance: Instance)
						local holder = instance :: GuiObject

						holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
							if vide.untrack(openKey) == key then
								openExtra(holder.AbsoluteSize.Y - ROW_HEIGHT)
							end
						end)
					end),
					ruleRow(editor, function()
						return editor.Rules()[index] or EMPTY_RULE
					end, index, openKey, key),
				}))
			end),
		}),
	}
end

RuleList.Build = ruleList

return RuleList
