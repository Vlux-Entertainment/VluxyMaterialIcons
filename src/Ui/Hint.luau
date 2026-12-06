--!strict
--# selene: allow(mixed_table)

--[=[
	Hover hints: short help that shows next to the pointer, so the panel itself stays free of
	explanations. `Hint.On(text)` goes in any GuiObject's children; `Hint.Layer()` goes once at the
	top of the panel and draws the hint that is showing, kept inside the panel.

	@class Hint
]=]

local GuiService = game:GetService("GuiService")
local TextService = game:GetService("TextService")

local Style = require("./Style")
local vide = require("../Packages/vide")

local create = vide.create :: any

local MAX_WIDTH = 240
local TEXT_SIZE = Style.Size.Body
local FONT = Enum.Font.BuilderSans

local shown = vide.source(nil :: { Text: string, At: Vector2 }?)
local origin = vide.source(Vector2.zero)
local area = vide.source(Vector2.new(545, 900))

local Hint = {}

--[=[
	@param text string | () -> string -- an empty text shows no hint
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

		local function hide()
			shown(nil)
		end

		object.MouseEnter:Connect(show)
		object.MouseMoved:Connect(show)
		object.MouseLeave:Connect(hide)
		object.Destroying:Connect(hide)
		object:GetPropertyChangedSignal("Visible"):Connect(function()
			if not object.Visible then
				hide()
			end
		end)
		object.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				hide()
			end
		end)
	end)
end

--[=[
	Hides the hint that is showing, for controls that open something under the pointer.
]=]
function Hint.Hide()
	shown(nil)
end

--[[
	@return Vector2 -- the hint's size for its text: one line when it fits, wrapped at MAX_WIDTH
]]
local function measure(text: string): Vector2
	local size = TextService:GetTextSize(text, TEXT_SIZE, FONT, Vector2.new(MAX_WIDTH - 16, math.huge))

	return Vector2.new(math.ceil(size.X) + 16, math.ceil(size.Y) + 10)
end

--[=[
	@return Frame -- the hint layer, drawn above everything else in the panel
]=]
function Hint.Layer(): any
	local function size(): Vector2
		local hint = shown()

		return if hint then measure(hint.Text) else Vector2.zero
	end

	return create("Frame")({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 100,
		vide.action(function(instance: Instance)
			local frame = instance :: GuiObject

			local function update()
				-- pointer positions include the top bar inset in a ScreenGui that does not ignore it
				local gui = frame:FindFirstAncestorWhichIsA("ScreenGui")
				local inset = if gui and not gui.IgnoreGuiInset then GuiService:GetGuiInset() else Vector2.zero

				origin(frame.AbsolutePosition + inset)
				area(frame.AbsoluteSize)
			end

			frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(update)
			frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
			update()
		end),
		create("TextLabel")({
			Size = function()
				local box = size()

				return UDim2.fromOffset(box.X, box.Y)
			end,
			Position = function()
				local hint = shown()
				local box = size()
				local at = if hint then hint.At - origin() else Vector2.zero
				local x = math.clamp(at.X + 12, 4, math.max(area().X - box.X - 4, 4))
				-- above the pointer, so it never covers the control below; under it only at the top edge
				local y = if at.Y - box.Y - 10 < 0 then at.Y + 20 else at.Y - box.Y - 10

				return UDim2.fromOffset(x, y)
			end,
			Visible = function()
				return shown() ~= nil
			end,
			BackgroundColor3 = Style.Tooltip,
			Text = function()
				local hint = shown()

				return if hint then hint.Text else ""
			end,
			TextColor3 = Style.Text,
			TextSize = TEXT_SIZE,
			Font = FONT,
			TextWrapped = true,
			ZIndex = 100,
			create("UICorner")({ CornerRadius = UDim.new(0, Style.Radius.M) }),
			create("UIStroke")({ Color = Style.TooltipStroke }),
		}),
	})
end

return Hint
