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
- Surfaces, dark to light: Field 17 (inputs, top bar) < Background 21 < Card 28 < Header 36
  (also hover fill and `Divider`).
- Strokes: Stroke 44 (cards), InputStroke 64 (fields), TooltipStroke 80.
- Text: Text 236 (primary), TextDim 168 (secondary), TextFaint 150 (placeholder, inactive).
  Note: Faint is darker than Dim; the names are inverted. Do not rename yet.
- Accent: one purple. `Accent` (160,120,240) shows state, text and icons. `AccentStrong`
  (124,88,216) fills the primary button (Apply).
- `Danger` (220,70,70) only for delete. `Off` 66 for a switch that is off.

## States
- Hover: a clear background becomes Header; text or icon may turn Accent.
- Selected row: `Selected` (38,34,52) fill plus a 2 px Accent bar on the left.
- Selected tab: Header fill plus a 2 px Accent underline.
- Primary action already done (Apply when nothing changed): Card fill, Accent text, Accent stroke.
- Focus and disabled: not defined yet (stage 4).

## Words
- Short labels on screen. Explain on hover with `Hint.On(...)`, one sentence.
- A button that adds something reads "+ Add rule", "+ New theme": text, not a bare icon.
- Empty and no-result states say what is true and what to do next.

## Toast, tooltip, scrollbar
- Toast and tooltip: Tooltip 52 fill, TooltipStroke, Radius.M, 13 Medium, inset M.
- Scrollbars: 4 px, `ScrollBar` 66.
