--!strict

--[=[
	The panel's colours and sizes, shared by the panel and its controls: dark greys, with purple as
	the only accent.

	@class Style
]=]

local Style = {
	Background = Color3.fromRGB(21, 22, 25),
	Card = Color3.fromRGB(28, 30, 34),
	Header = Color3.fromRGB(36, 38, 44),
	Field = Color3.fromRGB(17, 18, 21),
	Stroke = Color3.fromRGB(44, 46, 52),
	InputStroke = Color3.fromRGB(64, 67, 74),
	Text = Color3.fromRGB(236, 237, 240),
	TextFaint = Color3.fromRGB(150, 153, 161),
	TextDim = Color3.fromRGB(168, 171, 180),
	White = Color3.new(1, 1, 1),
	Divider = Color3.fromRGB(36, 38, 44),
	Selected = Color3.fromRGB(38, 34, 52),
	Tooltip = Color3.fromRGB(52, 54, 62),
	TooltipStroke = Color3.fromRGB(80, 83, 92),
	ScrollBar = Color3.fromRGB(66, 69, 76),
	Accent = Color3.fromRGB(160, 120, 240),
	AccentStrong = Color3.fromRGB(124, 88, 216),
	Danger = Color3.fromRGB(220, 70, 70),
	Off = Color3.fromRGB(66, 69, 76),
	Space = { S = 4, M = 8, L = 12 },
	Radius = { S = 4, M = 6, L = 8 },
	Size = { Title = 15, Row = 14, Body = 13, Caption = 12 },
	Height = { Inline = 24, Action = 32 },
	Icon = { S = 14, M = 16, L = 20 },
	Button = 28,
	ButtonInset = 6,
	RowPadding = 5,
	Swatch = 20,
	LabelWidth = 48,
	HexWidth = 88,
	NameInputWidth = 120,
	ApplyWidth = 72,
}

return Style
