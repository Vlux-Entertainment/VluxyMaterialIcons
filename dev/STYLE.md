# Style rules

The panel's look as it is now. Tokens live in `src/Ui/Style.luau` and `src/Ui/Kit.luau`.
Use a token, not a number. If no token fits, add one to Style.

## Spacing
- `Space.S` 4, `Space.M` 8, `Space.L` 12.
- Panel edge and card inset: M. Gap between rows: S. Top bar: L + 28 + S = 44 (`Kit.HeaderHeight`).
- Text starts at `Kit.TextX` (M + swatch + M) in rows that have a swatch.

## Radius
- `Radius.S` 4: inputs, tabs. `Radius.M` 6: buttons, toast, menus. `Radius.L` 8: cards.
- Pills and switches are full-round (half their height).

## Type (Builder Sans)
- 15 Bold (`Size.Title`): section titles ("Rules").
- 14 (`Size.Row`): row names (Bold for theme names, Medium for labels).
- 13 (`Size.Body`): body, buttons, tabs, inputs. Medium on buttons, Regular in inputs.
- 12 (`Size.Caption`): captions ("143 rules", "Theme").

## Fixed sizes
- Row 32 (`Height.Action`), inline control 24 (`Height.Inline`), icon button 28 (`Button`),
  swatch 20, icons 14 / 16 / 20 (`Icon.S/M/L`), Apply 72 wide, theme row 40 high.
- Label column 48 (`LabelWidth`). Hex field 88. Name input 120.
- `Kit.SearchAfter` = 8 is a count: a list shows its search box once it has more than 8 items.

## Colour
The panel has two palettes, Dark and Light. `Style.Use(name)` copies one onto `Style`; `Plugin.server.luau`
calls it from Studio's theme before it requires any Ui module (the Ui files read colours once, when they
load). The panel keeps its look until Studio restarts after a theme switch. The harness reads the
`Theme` attribute (see `dev/Preview.client.luau`). Values are grey levels unless shown as (r,g,b).

| Token | Dark | Light |
|---|---|---|
| Field (inputs, top bar) | 17 | 255 |
| Background | 21 | 248 |
| Card | 28 | 255 |
| Header (also hover fill) | 36 | 236 |
| Divider | 36 | 232 |
| Stroke (cards) | 44 | 216 |
| InputStroke (fields) | 64 | 160 |
| ButtonHover (icon button hover fill) | 64 | (222,216,242) |
| TooltipStroke | 80 | 150 |
| Tooltip | 52 | 255 |
| Text (primary) | 236 | 28 |
| TextDim (secondary) | 168 | 80 |
| TextFaint (placeholder, inactive) | 150 | 105 |
| Selected | (38,34,52) | (236,230,252) |
| Accent (state, text, icons) | (160,120,240) | (124,88,216) |
| AccentStrong (primary button) | (124,88,216) | (110,74,200) |
| Danger (delete only) | (220,70,70) | (200,50,50) |
| Off (switch track, scrollbar) | 66 | 190 |

- Surfaces, dark to light in Dark: Field < Background < Card < Header. In Light, Header is the darker step.
- In Dark, TextFaint is darker than TextDim; in Light, lighter. The names mean "less prominent". Do not rename yet.
- Light contrast on Background: Text and TextDim above 7:1, TextFaint about 5:1, Accent about 4.5:1.
  Light InputStroke is about 2.5:1 on Card; it is a border, not text.
- `White` is white in both.

## States
- Hover: a clear background becomes Header; text or icon may turn Accent.
- Selected row: `Selected` (38,34,52) fill plus a 2 px Accent bar on the left.
- Selected tab: Text colour plus a 2 px Accent underline. Hover: Header fill (`Kit.Tab`). The icon
  picker's five tabs use Caption size so "Widgets" and "In place" fit at the 330 px dock width.
- On a Tooltip or Header surface, hover is one step lighter: InputStroke.
- Open rule: Header fill plus a 1 px Accent stroke.
- On (checkbox, switch): Accent.
- Primary action already done (Apply when nothing changed): Card fill, Accent text, Accent stroke.
- Focus: a field's stroke becomes Accent (1 px). A borderless field shows the stroke only while focused
  (`Kit.FocusStroke`).
- Disabled: TextFaint text, no hover; a hint says why. `Off` stays for switch tracks only.
- No tint: an empty outlined square (InputStroke), never a dark colour.
- Delete asks for a second click within 3 s; moving the pointer away does not cancel.

## Words
- Short labels on screen. Explain on hover with `Hint.On(...)`, one sentence.
- A button that adds something reads "+ Add rule", "+ New theme": text, not a bare icon.
- Empty and no-result states say what is true and what to do next.

## Toast, tooltip, scrollbar
- Toast and tooltip: Tooltip 52 fill, TooltipStroke, Radius.M, 13 Medium, inset M.
- Tooltip shows after 0.4 s, under the pointer, and stays still.
- Scrollbars: 4 px, `ScrollBar` 66.
