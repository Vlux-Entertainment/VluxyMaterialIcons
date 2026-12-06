--!strict
--# selene: allow(mixed_table)

--[=[
	The panel's input controls: a switch and a dropdown. Each takes a label and a vide
	source, shows the source's value and writes to it, then calls `Changed` so the caller can save.

	@class Controls
]=]

local Hint = require("./Hint")
local Icon = require("./Icons")
local Style = require("./Style")
local vide = require("../Packages/vide")

local create = vide.create :: any

local ROW = Style.Height.Action

local Controls = {}

--[[
	@param radius number
	@return UICorner
]]
local function corner(radius: number): any
	return create("UICorner")({ CornerRadius = UDim.new(0, radius) })
end

--[[
	@param text string
	@param width UDim -- how much of the row the label takes
	@return TextLabel -- the label at the left of a control row
]]
local function title(text: string, width: UDim): any
	return create("TextLabel")({
		Size = UDim2.new(width, UDim.new(1, 0)),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = Style.Subtle,
		TextSize = Style.Size.Body,
		Font = Enum.Font.BuilderSansMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
end

--[=[
	@interface ToggleProps
	@within Controls
	.Label string
	.Hint string? -- shown on hover
	.Value vide.Source<boolean>
	.Changed (() -> ())?
	.Order number?
]=]
type ToggleProps = { Label: string, Hint: string?, Value: any, Changed: (() -> ())?, Order: number? }

--[=[
	@param props ToggleProps
	@return TextButton -- a row with the label and a switch; a click anywhere flips it
]=]
function Controls.Toggle(props: ToggleProps): any
	local knob = vide.spring(function()
		return if props.Value() then 1 else 0
	end, 0.18)

	return create("TextButton")({
		Size = UDim2.new(1, 0, 0, ROW),
		BackgroundTransparency = 1,
		Text = "",
		LayoutOrder = props.Order or 0,
		Activated = function()
			props.Value(not props.Value())

			if props.Changed then
				props.Changed()
			end
		end,
		title(props.Label, UDim.new(1, -52)),
		Hint.On(props.Hint or ""),
		create("Frame")({
			Size = UDim2.fromOffset(38, 22),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(1, 0.5),
			BackgroundColor3 = function()
				return Style.Off:Lerp(Style.Accent, knob())
			end,
			corner(11),
			create("Frame")({
				Size = UDim2.fromOffset(16, 16),
				AnchorPoint = Vector2.new(0, 0.5),
				Position = function()
					return UDim2.new(0, 3 + 16 * knob(), 0.5, 0)
				end,
				BackgroundColor3 = Color3.new(1, 1, 1),
				corner(8),
			}),
		}),
	})
end

--[=[
	@interface DropdownProps
	@within Controls
	.Label string? -- nil for a bare dropdown with no label
	.Value vide.Source<string>
	.Options { string }
	.Changed (() -> ())?
	.Order number?
	.Width number? -- in pixels; fills the row when nil
	.LabelWidth number? -- the label column in pixels; 45% of the row when nil
	.Hint string? -- shown on hover
	.Names { [string]: string }? -- what each option shows; the option itself when missing
]=]
type DropdownProps = {
	Label: string?,
	Value: any,
	Options: { string },
	Changed: (() -> ())?,
	Order: number?,
	Width: number?,
	LabelWidth: number?,
	Hint: string?,
	Names: { [string]: string }?,
}

--[=[
	@param props DropdownProps
	@return Frame -- a field that shows the value and opens a list of options under it
]=]
function Controls.Dropdown(props: DropdownProps): any
	local open = vide.source(false)
	local labelWidth = if props.Label then 0.45 else 0

	local field = create("Frame")({
		Size = if props.Width
			then UDim2.fromOffset(props.Width, 0)
			elseif props.LabelWidth then UDim2.new(1, -(props.LabelWidth + Style.Space.M), 0, 0)
			else UDim2.fromScale(1 - labelWidth, 0),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Style.Field,
		Hint.On(props.Hint or ""),
		corner(Style.Radius.S),
		create("UIStroke")({
			Color = function()
				return if open() then Style.Accent else Style.InputStroke
			end,
		}),
		create("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder }),
		create("TextButton")({
			Size = UDim2.new(1, 0, 0, Style.Height.Inline),
			BackgroundTransparency = 1,
			Text = "",
			LayoutOrder = 0,
			Activated = function()
				open(not open())
				Hint.Hide()
			end,
			create("TextLabel")({
				Size = UDim2.new(1, -30, 1, 0),
				Position = UDim2.fromOffset(Style.Space.M, 0),
				BackgroundTransparency = 1,
				Text = function()
					local value = props.Value()

					return if props.Names then props.Names[value] or value else value
				end,
				TextColor3 = Style.Text,
				TextSize = Style.Size.Body,
				Font = Enum.Font.BuilderSansMedium,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}),
			Icon("ExpandMore", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -6, 0.5, 0),
				ImageColor3 = Style.Muted,
				Rotation = function()
					return if open() then 180 else 0
				end,
			}),
		}),
		vide.show(open, function()
			local items: { any } = {
				create("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder }),
				create("UIPadding")({ PaddingBottom = UDim.new(0, Style.Space.S) }),
			}

			for index, option in props.Options do
				table.insert(
					items,
					create("TextButton")({
						Size = UDim2.new(1, 0, 0, Style.Height.Inline),
						BackgroundColor3 = Style.Header,
						BackgroundTransparency = function()
							return if props.Value() == option then 0 else 1
						end,
						Text = if props.Names then props.Names[option] or option else option,
						TextColor3 = function()
							return if props.Value() == option then Style.Text else Style.Subtle
						end,
						TextSize = Style.Size.Body,
						Font = Enum.Font.BuilderSans,
						TextXAlignment = Enum.TextXAlignment.Left,
						LayoutOrder = index,
						Activated = function()
							props.Value(option)
							open(false)

							if props.Changed then
								props.Changed()
							end
						end,
						create("UIPadding")({ PaddingLeft = UDim.new(0, Style.Space.M) }),
					})
				)
			end

			return create("Frame")({
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				LayoutOrder = 1,
				table.unpack(items),
			})
		end),
	})

	local row: { [any]: any } = {
		Size = if props.Width then UDim2.fromOffset(props.Width, 0) else UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = props.Order or 0,
		field,
	}

	if props.Label then
		table.insert(
			row,
			create("TextLabel")({
				Size = if props.LabelWidth
					then UDim2.fromOffset(props.LabelWidth, Style.Height.Inline)
					else UDim2.new(labelWidth, -Style.Space.M, 0, Style.Height.Inline),
				BackgroundTransparency = 1,
				Text = props.Label,
				TextColor3 = Style.Subtle,
				TextSize = Style.Size.Body,
				Font = Enum.Font.BuilderSansMedium,
				TextXAlignment = Enum.TextXAlignment.Left,
			})
		)
	end

	return create("Frame")(row)
end

return Controls
