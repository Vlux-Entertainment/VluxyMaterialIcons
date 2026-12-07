--!strict
--# selene: allow(mixed_table)

--[=[
	The panel's building blocks: one LayoutOrder counter, layout helpers, buttons, fields and the
	sizes they share. Every block takes its LayoutOrder from `Kit.NextOrder`, so blocks show in the
	order they were built across all the panel's modules.

	@class Kit
]=]

local Hint = require("./Hint")
local Icon = require("./Icons")
local Rules = require("../Pure/Rules")
local Style = require("./Style")
local vide = require("../Packages/vide")

local create = vide.create :: any

local Kit = {}

Kit.RowHeight = Style.Height.Action
Kit.ButtonGap = Style.Space.S
Kit.TextX = Style.Space.M + Style.Swatch + Style.Space.M
Kit.HeaderHeight = Style.Space.L + Style.Button + Style.Space.S
Kit.ToastClearance = 2 * Style.Height.Action + Style.Space.M
Kit.SearchAfter = 8

local order = 0

--[=[
	@return number -- the next LayoutOrder, so blocks show in the order they were built
]=]
function Kit.NextOrder(): number
	order += 1

	return order
end

--[=[
	Destroys `instance` when the current vide scope ends; vide itself only unparents it. The
	Destroy waits a frame because vide unparents the instance after the scope's cleanup.

	@param instance Instance
	@return Instance -- `instance`, so a row builder can return it at once
]=]
function Kit.Own<T>(instance: T): T
	vide.cleanup(function()
		task.defer(function()
			(instance :: any):Destroy()
		end)
	end)

	return instance
end

--[=[
	@param radius number
	@return UICorner
]=]
function Kit.Corner(radius: number): any
	return create("UICorner")({ CornerRadius = UDim.new(0, radius) })
end

--[=[
	@param color any -- Color3 or a source of one; Style.Stroke when nil
	@return UIStroke -- a 1 px border
]=]
function Kit.Stroke(color: any?): any
	return create("UIStroke")({
		Color = color or Style.Stroke,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

--[=[
	Adds one 1 px border to a TextBox and connects the box's own signals, so Destroy of the box ends them.

	@param quiet boolean? -- no border at rest, only while focused
	@return any -- a vide action for a TextBox
]=]
function Kit.FocusStroke(quiet: boolean?): any
	return vide.action(function(instance: Instance)
		local box = instance :: TextBox
		local stroke = Instance.new("UIStroke")

		stroke.Thickness = 1
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = Style.InputStroke
		stroke.Transparency = if quiet then 1 else 0
		stroke.Parent = box

		box.Focused:Connect(function()
			stroke.Color = Style.Accent
			stroke.Transparency = 0
		end)
		box.FocusLost:Connect(function()
			stroke.Color = Style.InputStroke
			stroke.Transparency = if quiet then 1 else 0
		end)
	end)
end

--[=[
	Scrolls the nearest ScrollingFrame up so the bottom of `object` shows. It retries for a few
	frames, because the canvas grows only after the layout settles and clamps the scroll until then.

	@return any -- a vide action to put on the object itself
]=]
function Kit.ScrollIntoView(): any
	return vide.action(function(instance: Instance)
		task.spawn(function()
			local object = instance :: GuiObject

			for _ = 1, 10 do
				task.wait()

				local scroller = object.Parent and object:FindFirstAncestorWhichIsA("ScrollingFrame")

				if not scroller then
					return
				end

				local bottom = object.AbsolutePosition.Y
					+ object.AbsoluteSize.Y
					+ Style.Space.M
					- (scroller.AbsolutePosition.Y + scroller.AbsoluteWindowSize.Y)

				if bottom <= 0 then
					return
				end

				scroller.CanvasPosition += Vector2.new(0, bottom)
			end
		end)
	end)
end

--[=[
	@param visible (() -> boolean)? -- always shown when nil
	@return Frame -- a 1 px divider line along the bottom of its parent
]=]
function Kit.Divider(visible: (() -> boolean)?): any
	return create("Frame")({
		Size = UDim2.new(1, 0, 0, 1),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		BackgroundColor3 = Style.Divider,
		BorderSizePixel = 0,
		Visible = visible or true,
	})
end

--[=[
	@param children { any }
	@return Frame -- a section header's title line: Space.L above it, Space.S between it and the divider
]=]
function Kit.TitleLine(children: { any }): any
	return create("Frame")({
		Size = UDim2.new(1, 0, 0, Style.Button),
		Position = UDim2.fromOffset(0, Style.Space.L),
		BackgroundTransparency = 1,
		table.unpack(children),
	})
end

--[=[
	@param shown { () -> boolean } -- whether each button of a row shows, rightmost first
	@param index number
	@return number -- button `index`'s distance from the right edge, packed past the visible ones before it
]=]
function Kit.PackedX(shown: { () -> boolean }, index: number): number
	local x = Style.ButtonInset

	for at = 1, index - 1 do
		if shown[at]() then
			x += Style.Button + Kit.ButtonGap
		end
	end

	return x
end

--[=[
	@param x number
	@param y number
	@return UIPadding
]=]
function Kit.Padding(x: number, y: number): any
	return create("UIPadding")({
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
	})
end

--[=[
	@param gap number
	@param horizontal boolean?
	@return UIListLayout
]=]
function Kit.List(gap: number, horizontal: boolean?): any
	return create("UIListLayout")({
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
	})
end

--[=[
	@param text string | () -> string
	@param color Color3?
	@param visible (() -> boolean)?
	@return TextLabel
]=]
function Kit.Label(text: any, color: Color3?, visible: (() -> boolean)?): any
	return create("TextLabel")({
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = color or Style.Text,
		TextSize = Style.Size.Row,
		Font = Enum.Font.BuilderSansMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = visible or true,
		LayoutOrder = Kit.NextOrder(),
	})
end

--[=[
	@param props { [string]: any } -- Text, Color, Width, Visible and Activated, all optional but Activated
	@return TextButton
]=]
function Kit.Button(props: { [string]: any }): any
	local hovered = vide.source(false)
	local outline = props.Color == Style.Card

	return create("TextButton")({
		Size = UDim2.fromOffset(props.Width or 0, Style.Height.Inline),
		AutomaticSize = if props.Width then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
		BackgroundColor3 = function()
			return if outline and hovered() then Style.Header else props.Color or Style.Card
		end,
		BackgroundTransparency = function()
			return if outline and not hovered() then 1 else 0
		end,
		AutoButtonColor = false,
		Text = props.Text,
		TextColor3 = props.TextColor or Style.Text,
		TextSize = Style.Size.Body,
		Font = Enum.Font.BuilderSansMedium,
		Visible = if props.Visible == nil then true else props.Visible,
		LayoutOrder = props.Order or Kit.NextOrder(),
		Activated = props.Activated,
		MouseEnter = function()
			hovered(true)
		end,
		MouseLeave = function()
			hovered(false)
		end,
		Kit.Corner(Style.Radius.M),
		Hint.On(props.Hint or ""),
		if outline then Kit.Stroke() else nil,
		if props.Width then nil else Kit.Padding(Style.Space.M, 0),
	})
end

--[=[
	@param name string
	@param size UDim2
	@param chosen () -> boolean
	@param activate () -> ()
	@param textSize number? -- Style.Size.Body when nil
	@return TextButton -- a tab: the chosen one shows its text and a 2 px Accent underline, the others fill on hover
]=]
function Kit.Tab(name: string, size: UDim2, chosen: () -> boolean, activate: () -> (), textSize: number?): any
	local hovered = vide.source(false)

	return create("TextButton")({
		Size = size,
		BackgroundColor3 = Style.Header,
		BackgroundTransparency = function()
			return if hovered() and not chosen() then 0 else 1
		end,
		AutoButtonColor = false,
		Text = name,
		TextColor3 = function()
			return if chosen() or hovered() then Style.Text else Style.TextDim
		end,
		TextSize = textSize or Style.Size.Body,
		Font = Enum.Font.BuilderSansMedium,
		LayoutOrder = Kit.NextOrder(),
		Activated = activate,
		MouseEnter = function()
			hovered(true)
		end,
		MouseLeave = function()
			hovered(false)
		end,
		Kit.Corner(Style.Radius.S),
		create("Frame")({
			Size = UDim2.new(1, -2 * Style.Space.M, 0, 2),
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			BackgroundColor3 = Style.Accent,
			BorderSizePixel = 0,
			Visible = chosen,
		}),
	})
end

--[=[
	@param text string | () -> string
	@param activated () -> ()
	@param visible (() -> boolean)?
	@param hint (string | () -> string)?
	@param accent boolean? -- keep the accent colour at rest, for a link such as a toast's Undo
	@return TextButton -- a quiet text button that lights up on hover, such as "+ Add rule"
]=]
function Kit.TextAction(
	text: string | () -> string,
	activated: () -> (),
	visible: (() -> boolean)?,
	hint: (string | () -> string)?,
	accent: boolean?
): any
	local hovered = vide.source(false)

	return create("TextButton")({
		Size = UDim2.fromOffset(0, Style.Height.Inline),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Style.Header,
		BackgroundTransparency = function()
			return if hovered() then 0 else 1
		end,
		AutoButtonColor = false,
		Text = text,
		TextColor3 = function()
			return if accent or hovered() then Style.Accent else Style.TextFaint
		end,
		TextSize = Style.Size.Body,
		Font = Enum.Font.BuilderSansMedium,
		LayoutOrder = Kit.NextOrder(),
		Visible = visible or true,
		Activated = activated,
		MouseEnter = function()
			hovered(true)
		end,
		MouseLeave = function()
			hovered(false)
		end,
		if hint then Hint.On(hint) else nil,
		Kit.Corner(Style.Radius.M),
		Kit.Padding(Style.Space.M, 0),
	})
end

--[=[
	@param text () -> string
	@param width number
	@param commit (text: string) -> ()
	@return TextBox -- shows `text`, and calls `commit` with what was typed when focus leaves
]=]
function Kit.Field(text: () -> string, width: number, commit: (string) -> (), placeholder: string?, hint: string?): any
	return create("TextBox")({
		Size = UDim2.fromOffset(width, Style.Height.Inline),
		BackgroundColor3 = Style.Field,
		Text = text,
		PlaceholderText = placeholder or "",
		PlaceholderColor3 = Style.TextFaint,
		TextColor3 = Style.Text,
		TextSize = Style.Size.Body,
		Font = Enum.Font.BuilderSans,
		ClearTextOnFocus = false,
		ClipsDescendants = true,
		LayoutOrder = Kit.NextOrder(),
		Hint.On(hint or ""),
		Kit.Corner(Style.Radius.S),
		Kit.FocusStroke(),
		vide.action(function(box: Instance)
			local input = box :: TextBox

			-- on the box's own signal, so Destroy of the box ends it
			input.FocusLost:Connect(function()
				commit(input.Text)
				input.Text = text()
			end)
		end),
	})
end

--[=[
	@param children { any }
	@return Frame -- a horizontal strip of controls
]=]
function Kit.Strip(children: { any }): any
	table.insert(children, Kit.List(Style.Space.M, true))

	return create("Frame")({
		Size = UDim2.new(1, 0, 0, Style.Height.Inline),
		BackgroundTransparency = 1,
		LayoutOrder = Kit.NextOrder(),
		table.unpack(children),
	})
end

--[=[
	@param icon string -- an Icons name
	@param x number | () -> number -- distance from the right edge
	@param visible any -- boolean or a source of one
	@param activated () -> ()
	@param hint (string | () -> string)? -- shown on hover
	@param iconColor any? -- Color3 or a source of one; the text colour when nil
	@return TextButton -- a clear square button on the right of a row, filled on hover; Delete asks for a second click
]=]
function Kit.RowButton(
	icon: string,
	x: number | () -> number,
	visible: any,
	activated: () -> (),
	hint: any?,
	iconColor: any?
): any
	local armed = vide.source(false)
	local hovered = vide.source(false)
	local confirm = icon == "Delete"
	local disarm: thread? = nil

	--[[ Stops a pending disarm timer, so an old arm cannot cancel a new one. ]]
	local function cancelDisarm()
		if disarm then
			task.cancel(disarm)
			disarm = nil
		end
	end

	return create("TextButton")({
		Size = UDim2.fromOffset(Style.Button, Style.Button),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = function()
			return UDim2.new(1, -(if type(x) == "function" then x() else x), 0.5, 0)
		end,
		BackgroundColor3 = function()
			return if armed() then Style.Danger else Style.InputStroke
		end,
		BackgroundTransparency = function()
			return if armed() or hovered() then 0 else 1
		end,
		AutoButtonColor = false,
		Text = "",
		Visible = visible,
		MouseEnter = function()
			hovered(true)
		end,
		MouseLeave = function()
			hovered(false)
		end,
		Activated = function()
			if not confirm or armed() then
				cancelDisarm()
				armed(false)
				activated()
			else
				armed(true)
				cancelDisarm()
				disarm = task.delay(3, armed, false)
			end
		end,
		Kit.Corner(Style.Radius.M),
		Hint.On(function()
			if armed() then
				return "Click again to delete"
			end

			local base = hint or (if confirm then "Delete (click twice)" else icon)

			return if type(base) == "function" then base() else base
		end),
		Icon(icon, {
			Size = UDim2.fromOffset(Style.Icon.M, Style.Icon.M),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ImageColor3 = iconColor or Style.Text,
		}),
	})
end

--[=[
	@param color () -> Color3? -- nil shows an empty outlined square
	@param icon () -> string? -- an image asset id
	@return Frame -- the swatch at the left of a list row, centred: the tint, with the icon over it
]=]
function Kit.Preview(color: () -> Color3?, icon: () -> string?): any
	return create("Frame")({
		Size = UDim2.fromOffset(Style.Swatch, Style.Swatch),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, Style.Space.M, 0.5, 0),
		BackgroundColor3 = function()
			return color() or Style.Field
		end,
		BackgroundTransparency = function()
			return if color() then 0 else 1
		end,
		Kit.Corner(Style.Radius.S),
		create("UIStroke")({
			Color = Style.InputStroke,
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Enabled = function()
				return color() == nil
			end,
		}),
		create("ImageLabel")({
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = function()
				local id = icon()

				return if id then Rules.IconUri(id) else ""
			end,
		}),
	})
end

--[=[
	@param query vide.Source<string>
	@param placeholder string?
	@param onEnter (() -> ())? -- called when Enter is pressed in the box
	@return TextBox -- shows `query` and writes what is typed into it
]=]
function Kit.SearchBox(query: vide.Source<string>, placeholder: string?, onEnter: (() -> ())?): any
	return create("TextBox")({
		Size = UDim2.new(1, 0, 0, Style.Height.Inline),
		BackgroundColor3 = Style.Field,
		Text = query,
		PlaceholderText = placeholder or "Search...",
		PlaceholderColor3 = Style.TextFaint,
		TextColor3 = Style.Text,
		TextSize = Style.Size.Body,
		Font = Enum.Font.BuilderSans,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		LayoutOrder = Kit.NextOrder(),
		Kit.Corner(Style.Radius.S),
		Kit.FocusStroke(),
		create("UIPadding")({ PaddingLeft = UDim.new(0, 26), PaddingRight = UDim.new(0, Style.Space.M) }),
		Icon("Search", {
			Size = UDim2.fromOffset(Style.Icon.M, Style.Icon.M),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, -21, 0.5, 0),
			ImageColor3 = Style.TextFaint,
		}),
		vide.action(function(box: Instance)
			local input = box :: TextBox

			-- on the box's own signal, so Destroy of the box ends it
			input:GetPropertyChangedSignal("Text"):Connect(function()
				query(input.Text)
			end)

			if onEnter then
				input.FocusLost:Connect(function(enterPressed: boolean)
					if enterPressed then
						onEnter()
					end
				end)
			end
		end),
	})
end

--[=[
	@param text string
	@return TextLabel -- an editor row's label, in the Style.LabelWidth column
]=]
function Kit.FieldLabel(text: string): any
	return create("TextLabel")({
		Size = UDim2.fromOffset(Style.LabelWidth, Style.Height.Inline),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = Style.TextDim,
		TextSize = Style.Size.Body,
		Font = Enum.Font.BuilderSansMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = Kit.NextOrder(),
	})
end

return Kit
