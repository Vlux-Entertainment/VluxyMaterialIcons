--!strict

--[=[
	The panel's colours and sizes, shared by the panel and its controls: a dark and a light palette, with purple as
	the only accent. `Style.Use` picks one before any Ui module is required.

	@class Style
]=]

--[[ The two palettes. `Style.Use` copies one onto `Style`. ]]
local Palettes = {
	Dark = {
		Background = Color3.fromRGB(21, 22, 25),
		Card = Color3.fromRGB(28, 30, 34),
		Header = Color3.fromRGB(36, 38, 44),
		Field = Color3.fromRGB(17, 18, 21),
		Stroke = Color3.fromRGB(44, 46, 52),
		InputStroke = Color3.fromRGB(64, 67, 74),
		ButtonHover = Color3.fromRGB(64, 67, 74),
		Text = Color3.fromRGB(236, 237, 240),
		TextFaint = Color3.fromRGB(150, 153, 161),
		TextDim = Color3.fromRGB(168, 171, 180),
		Divider = Color3.fromRGB(36, 38, 44),
		Selected = Color3.fromRGB(38, 34, 52),
		Tooltip = Color3.fromRGB(52, 54, 62),
		TooltipStroke = Color3.fromRGB(80, 83, 92),
		ScrollBar = Color3.fromRGB(66, 69, 76),
		Accent = Color3.fromRGB(160, 120, 240),
		AccentStrong = Color3.fromRGB(124, 88, 216),
		Danger = Color3.fromRGB(220, 70, 70),
		Off = Color3.fromRGB(66, 69, 76),
	},
	Light = {
		Background = Color3.fromRGB(248, 248, 250),
		Card = Color3.fromRGB(255, 255, 255),
		Header = Color3.fromRGB(236, 237, 241),
		Field = Color3.fromRGB(255, 255, 255),
		Stroke = Color3.fromRGB(216, 218, 224),
		InputStroke = Color3.fromRGB(160, 163, 174),
		ButtonHover = Color3.fromRGB(222, 216, 242),
		Text = Color3.fromRGB(28, 29, 33),
		TextFaint = Color3.fromRGB(105, 108, 118),
		TextDim = Color3.fromRGB(80, 83, 92),
		Divider = Color3.fromRGB(232, 233, 238),
		Selected = Color3.fromRGB(236, 230, 252),
		Tooltip = Color3.fromRGB(255, 255, 255),
		TooltipStroke = Color3.fromRGB(150, 153, 164),
		ScrollBar = Color3.fromRGB(190, 193, 202),
		Accent = Color3.fromRGB(124, 88, 216),
		AccentStrong = Color3.fromRGB(110, 74, 200),
		Danger = Color3.fromRGB(200, 50, 50),
		Off = Color3.fromRGB(190, 193, 202),
	},
}

local Style = {
	Theme = "Dark",
	White = Color3.new(1, 1, 1),
	Background = Palettes.Dark.Background,
	Card = Palettes.Dark.Card,
	Header = Palettes.Dark.Header,
	Field = Palettes.Dark.Field,
	Stroke = Palettes.Dark.Stroke,
	InputStroke = Palettes.Dark.InputStroke,
	ButtonHover = Palettes.Dark.ButtonHover,
	Text = Palettes.Dark.Text,
	TextFaint = Palettes.Dark.TextFaint,
	TextDim = Palettes.Dark.TextDim,
	Divider = Palettes.Dark.Divider,
	Selected = Palettes.Dark.Selected,
	Tooltip = Palettes.Dark.Tooltip,
	TooltipStroke = Palettes.Dark.TooltipStroke,
	ScrollBar = Palettes.Dark.ScrollBar,
	Accent = Palettes.Dark.Accent,
	AccentStrong = Palettes.Dark.AccentStrong,
	Danger = Palettes.Dark.Danger,
	Off = Palettes.Dark.Off,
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

--[[
	Copies the named palette's colours onto `Style`; an unknown name means Dark. Call it before any Ui
	module is required, because they read the colours once when they load.
	shortcut: no live theme switch, after a Studio theme change the panel keeps its look until Studio restarts.
]]
function Style.Use(name: string)
	local palette: { [string]: Color3 } = if name == "Light" then Palettes.Light else Palettes.Dark
	for key, color in palette do
		(Style :: any)[key] = color
	end
	Style.Theme = if name == "Light" then "Light" else "Dark"
end

return Style
