--!strict
--# selene: allow(mixed_table)

--[=[
	A hue and saturation wheel with a brightness bar beside it. The wheel is drawn once into an
	EditableImage, so it needs no uploaded asset. Dragging previews the color; letting go commits it.

	@class ColorWheel
]=]

local AssetService = game:GetService("AssetService")

local Kit = require("./Kit")
local Style = require("./Style")
local vide = require("../Packages/vide")

local create = vide.create :: any

local SIZE = 140
local BAR = 14

--[[
	@return EditableImage? -- the wheel at full brightness, or nil when Studio will not make one
]]
local function drawWheel(): EditableImage?
	local ok, image = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(SIZE, SIZE) })
	end)

	if not ok or not image then
		return nil
	end

	local pixels = buffer.create(SIZE * SIZE * 4)
	local radius = SIZE / 2

	for y = 0, SIZE - 1 do
		for x = 0, SIZE - 1 do
			local dx, dy = (x + 0.5 - radius) / radius, (y + 0.5 - radius) / radius
			local distance = math.sqrt(dx * dx + dy * dy)

			if distance <= 1 then
				local hue = (math.atan2(-dy, dx) / (2 * math.pi)) % 1
				local color = Color3.fromHSV(hue, distance, 1)
				local at = (y * SIZE + x) * 4

				buffer.writeu8(pixels, at, math.round(color.R * 255))
				buffer.writeu8(pixels, at + 1, math.round(color.G * 255))
				buffer.writeu8(pixels, at + 2, math.round(color.B * 255))
				buffer.writeu8(pixels, at + 3, 255)
			end
		end
	end

	image:WritePixelsBuffer(Vector2.zero, Vector2.new(SIZE, SIZE), pixels)

	return image
end

--[[
	@param input InputObject
	@return boolean -- whether it is a left click or a touch
]]
local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

--[=[
	@param hex () -> string -- the color now, as RRGGBB; the wheel follows it while nothing is dragged
	@param commit (hex: string) -> () -- called with RRGGBB when a drag ends
	@param order number -- LayoutOrder
	@param clear (() -> ())? -- when given, a "No tint" chip under the preview calls it
	@return Frame
]=]
local function ColorWheel(hex: () -> string, commit: (string) -> (), order: number, clear: (() -> ())?): any
	local h0, s0, v0 = Color3.fromHex(vide.untrack(hex)):ToHSV()
	local hue, saturation, value = vide.source(h0), vide.source(s0), vide.source(v0)
	local dragging: string? = nil
	local image = drawWheel()

	vide.effect(function()
		local now = hex()

		if dragging == nil then
			local ok, color = pcall(Color3.fromHex, now)

			if ok then
				local h, s, v = color:ToHSV()

				hue(h)
				saturation(s)
				value(v)
			end
		end
	end)

	vide.cleanup(function()
		if image then
			image:Destroy()
		end
	end)

	local function color(): Color3
		return Color3.fromHSV(hue(), saturation(), value())
	end

	--[[ Ends a drag and commits the color. ]]
	local function finish()
		if dragging then
			dragging = nil
			commit(string.upper(color():ToHex()))
		end
	end

	--[[ Reads the mouse position over the wheel or the bar into the color. ]]
	local function track(target: GuiObject, position: Vector3)
		local relative = (Vector2.new(position.X, position.Y) - target.AbsolutePosition) / target.AbsoluteSize

		if dragging == "wheel" then
			local dx, dy = relative.X * 2 - 1, relative.Y * 2 - 1

			hue((math.atan2(-dy, dx) / (2 * math.pi)) % 1)
			saturation(math.min(math.sqrt(dx * dx + dy * dy), 1))
		elseif dragging == "bar" then
			value(1 - math.clamp(relative.Y, 0, 1))
		end
	end

	--[[ @return { any } -- the input events that drag `kind`, and the action that finds the target at [1] ]]
	local function dragEvents(kind: string): any
		local target: GuiObject

		return {
			InputBegan = function(input: InputObject)
				if isPress(input) then
					dragging = kind
					track(target, input.Position)
				end
			end,
			InputChanged = function(input: InputObject)
				if dragging == kind and input.UserInputType == Enum.UserInputType.MouseMovement then
					track(target, input.Position)
				end
			end,
			InputEnded = function(input: InputObject)
				if isPress(input) then
					finish()
				end
			end,
			MouseLeave = finish,
			vide.action(function(instance: Instance)
				target = instance :: GuiObject
			end),
		}
	end

	local wheel = dragEvents("wheel")
	local bar = dragEvents("bar")

	return create("Frame")({
		Size = UDim2.new(1, 0, 0, SIZE),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Kit.ScrollIntoView(),
		create("ImageButton")({
			Size = UDim2.fromOffset(SIZE, SIZE),
			BackgroundTransparency = 1,
			ImageContent = if image then Content.fromObject(image) else Content.none,
			AutoButtonColor = false,
			InputBegan = wheel.InputBegan,
			InputChanged = wheel.InputChanged,
			InputEnded = wheel.InputEnded,
			MouseLeave = wheel.MouseLeave,
			wheel[1],
			create("Frame")({
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.new(0, 0, 0),
				BackgroundTransparency = function()
					return value()
				end,
				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			}),
			create("Frame")({
				Size = UDim2.fromOffset(10, 10),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local angle = hue() * 2 * math.pi

					return UDim2.fromScale(
						0.5 + saturation() * math.cos(angle) / 2,
						0.5 - saturation() * math.sin(angle) / 2
					)
				end,
				BackgroundColor3 = color,
				ZIndex = 2,
				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
				create("UIStroke")({ Color = Style.White, Thickness = 2 }),
			}),
		}),
		create("TextButton")({
			Size = UDim2.fromOffset(BAR, SIZE),
			Position = UDim2.fromOffset(SIZE + Style.Space.M, 0),
			BackgroundColor3 = Style.White,
			Text = "",
			AutoButtonColor = false,
			InputBegan = bar.InputBegan,
			InputChanged = bar.InputChanged,
			InputEnded = bar.InputEnded,
			MouseLeave = bar.MouseLeave,
			bar[1],
			create("UICorner")({ CornerRadius = UDim.new(0, Style.Radius.S) }),
			create("UIGradient")({
				Color = function()
					return ColorSequence.new(Color3.fromHSV(hue(), saturation(), 1), Color3.new(0, 0, 0))
				end,
				Rotation = 90,
			}),
			create("Frame")({
				Size = UDim2.new(1, 4, 0, 4),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.fromScale(0.5, 1 - value())
				end,
				BackgroundColor3 = Style.White,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			}),
		}),
		create("Frame")({
			Size = UDim2.fromOffset(40, 40),
			Position = UDim2.fromOffset(SIZE + BAR + Style.Space.M * 2, 0),
			BackgroundColor3 = color,
			create("UICorner")({ CornerRadius = UDim.new(0, Style.Radius.L) }),
			create("UIStroke")({ Color = Style.Stroke, Thickness = 1 }),
		}),
		if clear
			then create("TextButton")({
				Size = UDim2.fromOffset(0, Style.Height.Inline),
				AutomaticSize = Enum.AutomaticSize.X,
				Position = UDim2.fromOffset(SIZE + BAR + Style.Space.M * 2, 40 + Style.Space.M),
				BackgroundColor3 = Style.Header,
				Text = "No tint",
				TextColor3 = Style.TextDim,
				TextSize = Style.Size.Caption,
				Font = Enum.Font.BuilderSansMedium,
				Activated = clear,
				create("UICorner")({ CornerRadius = UDim.new(0, Style.Radius.M) }),
				create("UIPadding")({
					PaddingLeft = UDim.new(0, Style.Space.M),
					PaddingRight = UDim.new(0, Style.Space.M),
				}),
			})
			else nil,
	})
end

return ColorWheel
