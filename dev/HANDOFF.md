# Handoff

## State

Started 2026-12-06 from the FolderThemes scaffold (a local-only experiment, left untouched).
`npm run verify` is green. Never tried in Studio.

Built:

- `src/Pure/Rules.luau`: a rule has Text, Mode, CaseSensitive, Hex (tint) and an optional Icon
  (image asset id, digits). `Rules.Match` returns the winning rule.
- `src/Pure/Library.luau`: `Library.Match` asks the user's rules first, then the active theme.
- `src/Services/FolderTint.luau`: sweeps Folders and Models. Folders get `IconTint`; a rule with an
  Icon sets `ExplorerIconContent` on Folders and Models. Models have no tint, so only icon rules
  touch them. Old values are kept in `VluxyMaterialIcons_PrevIcon` / `_PrevTint`, owned instances are
  marked `VluxyMaterialIcons_Owned`.
- `src/Ui/Panel.luau`: purple vide panel in the style of a terrain-brush plugin: tabs Themes | Rules |
  Misc, a big Icons On/Off button, collapsible sections, searchable lists whose rows show a preview
  (tint + icon), a gear that opens the rule editor and a delete cross. Not yet viewed in Studio.

## Studio / Rojo-Hub

Project `vluxymaterialicons`, port 35775, place "TLS Building Tests - Dev" (88678433007729), the
same place VluxyBuildingTools uses and the only one that may be opened. On 2026-12-06 the place
was moved to this project with `request_place`; move it back for VluxyBuildingTools work.

## Assets

`assets/icon.png`: plugin icon (purple Material-style folder with a sparkle, 1024x1024,
transparent), generated with Codex. Not uploaded to Roblox yet, so toolbar buttons have no icon.

## Facts

- `ExplorerIconContent` (release 747) is a plain `Content`: one icon per image, no sprite sheets.
  Empty (`Content.none`) shows the normal class icon.
- `IconTint` (release 738) is Folder-only; only the hue is used.

- Interface Tools 2 (installed plugin 4500377880) holds 957 Google Material Icons on 15 public sprite
  sheets (96 px cells). `src/Ui/Icons.luau` maps the few the panel uses. Sheets can't feed
  `ExplorerIconContent` (one whole image), so Explorer icons still need single uploads.

- Default theme "Material": 109 Material Icon Theme folder icons (language icons left out but lua, luau) (MIT; PNGs and licence in
  `assets/folders/`), uploaded 2026-12-06 as Image assets to the Vlux group (34374368) through
  Studio's Open Cloud (`open_cloud_invoke`, `asset:write`). Ids live in `src/Pure/Themes.luau`.
  "Standard" is the same groups with colours only.

## Next

1. In Studio: check both properties write as expected and view the panel.
2. Built-in Material icon set: pick ~50 folder icons from Material Icon Theme (MIT; skip brand
   logos), convert SVG to PNG, upload to the Vlux group (needs the owner's go-ahead), add their ids
   to a theme, ship the MIT notice.
3. Toolbar icons, a real colour picker, place-level rules.
