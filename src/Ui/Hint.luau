--!strict
--# selene: allow(mixed_table)

--[=[
	Hover hints: short help that shows next to the pointer, so the panel itself stays free of
	explanations. `Hint.On(text)` goes in any GuiObject's children; `Hint.Layer()` goes once at the
	top of the panel and draws the hint that is showing.

	@class Hint
]=]

local Style = require("./Style")
local vide = require("../Packages/vide")

local create = vide.create :: any

local shown = vide.source(nil :: { Text: string, At: Vector2 }?)
local origin = vide.source(Vector2.zero)

local Hint = {}

--[=[
	@param text string | () -> string
	@return any -- a vide action: put it in a GuiObject's children to give it a hint
]=]
function Hint.On(text: any): any
	local function read(): string
		return if type(text) == "function" then text() else text
	end

	return vide.action(function(instance: Instance)
		local object = instance :: GuiObject

		local function show(x: number, y: number)
			local hint = read()

			shown(if hint == "" then nil else { Text = hint, At = Vector2.new(x, y) })
		end

		object.MouseEnter:Connect(show)
		object.MouseMoved:Connect(show)
		object.MouseLeave:Connect(function()
			shown(nil)
		end)
		object.Destroying:Connect(function()
			shown(nil)
		end)
	end)
end

--[=[
	@return Frame -- the hint, drawn above everything else in the panel
]=]
function Hint.Layer(): any
	return create("Frame")({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 100,
		vide.action(function(instance: Instance)
			local frame = instance :: GuiObject

			local function measure()
				origin(frame.AbsolutePosition)
			end

			frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(measure)
			measure()
		end),
		create("TextLabel")({
			AutomaticSize = Enum.AutomaticSize.XY,
			Size = UDim2.fromOffset(0, 0),
			Position = function()
				local hint = shown()
				local at = if hint then hint.At - origin() else Vector2.zero

				return UDim2.fromOffset(at.X + 14, at.Y + 18)
			end,
			Visible = function()
				return shown() ~= nil
			end,
			BackgroundColor3 = Style.Header,
			Text = function()
				local hint = shown()

				return if hint then hint.Text else ""
			end,
			TextColor3 = Style.Text,
			TextSize = 13,
			Font = Enum.Font.BuilderSans,
			TextWrapped = true,
			ZIndex = 100,
			create("UISizeConstraint")({ MaxSize = Vector2.new(240, math.huge) }),
			create("UIPadding")({
				PaddingLeft = UDim.new(0, 8),
				PaddingRight = UDim.new(0, 8),
				PaddingTop = UDim.new(0, 5),
				PaddingBottom = UDim.new(0, 5),
			}),
			create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
			create("UIStroke")({ Color = Style.Stroke }),
		}),
	})
end

return Hint
