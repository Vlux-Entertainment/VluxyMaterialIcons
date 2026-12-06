--!strict
--# selene: allow(mixed_table)

--[=[
	The icon picker in a rule's editor: a searchable grid of every icon the built-in themes use, a
	"no icon" cell, and a button to use a pasted image id.

	@class IconPicker
]=]

local Hint = require("./Hint")
local Icon = require("./Icons")
local Kit = require("./Kit")
local Rules = require("../Pure/Rules")
local Style = require("./Style")
local Text = require("../Pure/Text")
local Themes = require("../Pure/Themes")
local vide = require("../Packages/vide")

local create = vide.create :: any
local RunService = game:GetService("RunService")

local HEADER = Style.Header
local FIELD = Style.Field
local CARD = Style.Card
local ACCENT = Style.Accent
local corner = Kit.Corner
local stroke = Kit.Stroke
local padding = Kit.Padding
local list = Kit.List
local nextOrder = Kit.NextOrder

--[[
	@return { { Icon: string, Text: string } } -- every icon the built-in themes use, once each
]]
local function themeIcons(): { { Icon: string, Text: string } }
	local out, seen = {}, {}

	for _, theme in Themes.Builtin do
		for _, rule in theme.Rules do
			if rule.Icon and not seen[rule.Icon] then
				seen[rule.Icon] = true
				table.insert(out, { Icon = rule.Icon, Text = rule.Text })
			end
		end
	end

	return out
end

--[[
	@param selected () -> boolean -- whether this cell is the rule's icon
	@param props { [string]: any } -- the cell's own properties and children
	@return TextButton -- a grid cell: clear at rest, filled on hover, outlined when selected
]]
local function gridCell(selected: () -> boolean, props: { [any]: any }): any
	local hovered = vide.source(false)

	props.BackgroundColor3 = function()
		return if selected() then Style.Selected else HEADER
	end
	props.BackgroundTransparency = function()
		return if selected() or hovered() then 0 else 1
	end
	props.AutoButtonColor = false
	props.Text = ""
	props.MouseEnter = function()
		hovered(true)
	end
	props.MouseLeave = function()
		hovered(false)
	end
	table.insert(props, corner(Style.Radius.S))
	table.insert(
		props,
		create("UIStroke")({
			Color = ACCENT,
			Thickness = 1.5,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Enabled = selected,
		})
	)
	table.insert(
		props,
		vide.action(function(instance: Instance)
			local cell = instance :: GuiObject

			if not vide.untrack(selected) then
				return
			end

			-- once layout and the canvas have settled (10 frames at most), scroll just enough to show the cell
			task.spawn(function()
				for _ = 1, 10 do
					RunService.Heartbeat:Wait()

					local scroller = cell:FindFirstAncestorWhichIsA("ScrollingFrame")

					if not scroller or cell.AbsolutePosition == Vector2.zero then
						continue
					end

					local top = cell.AbsolutePosition.Y - scroller.AbsolutePosition.Y
					local bottom = top + cell.AbsoluteSize.Y + Style.Space.L - scroller.AbsoluteWindowSize.Y

					if scroller.AbsoluteCanvasSize.Y < scroller.CanvasPosition.Y + top + cell.AbsoluteSize.Y then
						continue
					end

					if bottom > 0 then
						-- never past the open rule's header row: the rule list's rows sit two levels under the scroller
						local row: Instance = cell

						while row.Parent and row.Parent.Parent ~= scroller do
							row = row.Parent :: Instance
						end

						local rowTop = if row:IsA("GuiObject")
							then row.AbsolutePosition.Y - scroller.AbsolutePosition.Y
							else bottom

						scroller.CanvasPosition += Vector2.new(0, math.min(bottom, math.max(rowTop, 0)))
					elseif top < 0 then
						scroller.CanvasPosition += Vector2.new(0, top - Style.Space.M)
					end

					return
				end
			end)
		end)
	)

	return create("TextButton")(props)
end

--[=[
	@within IconPicker
	@param current () -> string? -- the icon the rule has now, outlined in the grid
	@param pick (icon: string?) -> () -- called with the picked icon, or nil for "no icon"
	@return Frame -- a searchable grid of the built-in icons
]=]
local function iconGrid(current: () -> string?, pick: (string?) -> ()): any
	local query = vide.source("")

	--[[ @return boolean -- whether the search box holds an image id to use as it is ]]
	local function pasted(): boolean
		local id = Rules.CleanIcon(query())

		return id ~= nil and (#id >= 5 or string.sub(id, 1, 11) == "rbxasset://")
	end
	local words = vide.derive(function()
		return Rules.Words(query())
	end)
	local cells: { any } = {}

	table.insert(
		cells,
		gridCell(function()
			return current() == nil
		end, {
			LayoutOrder = 0,
			Activated = function()
				pick(nil)
			end,
			Hint.On("No icon"),
			Icon("Close", {
				Size = UDim2.fromOffset(Style.Icon.L, Style.Icon.L),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				ImageColor3 = Style.TextFaint,
			}),
		})
	)

	for position, entry in themeIcons() do
		local asRule = { { Text = entry.Text, Mode = "Words" } }

		table.insert(
			cells,
			gridCell(function()
				return current() == entry.Icon
			end, {
				LayoutOrder = position,
				Visible = function()
					return Text.Found(entry.Text, query()) or Rules.Match(query(), asRule, words()) ~= nil
				end,
				Activated = function()
					pick(entry.Icon)
				end,
				Hint.On(Text.Summary(entry.Text)),
				create("ImageLabel")({
					Size = UDim2.fromOffset(Style.Icon.L, Style.Icon.L),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					BackgroundTransparency = 1,
					Image = Rules.IconUri(entry.Icon),
				}),
			})
		)
	end

	table.insert(
		cells,
		create("UIGridLayout")({
			CellSize = UDim2.fromOffset(Style.Height.Action, Style.Height.Action),
			CellPadding = UDim2.fromOffset(Style.Space.M, Style.Space.M),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		})
	)

	return create("Frame")({
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = FIELD,
		LayoutOrder = nextOrder(),
		corner(Style.Radius.S),
		stroke(),
		padding(Style.Space.M, Style.Space.M),
		list(Style.Space.M),
		Kit.SearchBox(query, "Search icons or paste an image id", function()
			if pasted() then
				pick(Rules.CleanIcon(query()))
			end
		end),
		create("TextButton")({
			Size = UDim2.new(1, 0, 0, Style.Height.Inline),
			BackgroundColor3 = CARD,
			Text = function()
				return `Use image {Rules.CleanIcon(query()) or ""}`
			end,
			TextColor3 = ACCENT,
			TextSize = Style.Size.Body,
			Font = Enum.Font.BuilderSansMedium,
			LayoutOrder = nextOrder(),
			Visible = pasted,
			Activated = function()
				pick(Rules.CleanIcon(query()))
			end,
			corner(Style.Radius.M),
			stroke(ACCENT),
		}),
		create("Frame")({
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			table.unpack(cells),
		}),
	})
end

return iconGrid
