# Handoff

## State

Release plan stages 0-6 are merged; the owner checklist under stage 6 remains. `npm run verify` is green.

How it works now:

- Themes: "MaterialIcons" (default; 143 Material Icon Theme folder icons), "StandardColored" (the
  same rules, tints only), "Default" (shown as "None": clears what the plugin set), plus the
  user's custom themes and teammates' shared themes ("From place", read-only).
- Nothing runs in the background. The user picks a theme and presses Apply (on the row or the
  toolbar); one sweep, one undo step, because icons are saved in the place for everyone.
- Rules: words-based matching (`Rules.Match`, word-indexed and cached); the first matching rule
  wins, an exact whole-name match beats a partial one.
- Settings: "Style inside packages" and "Style models" (both off by default). With models off,
  Apply and Refresh skip models and give back the own icons of models styled before.
- A folder rule without a colour writes the untinted black, so the icon shows plain; the
  folder's colour from before the plugin comes back only on release (Default theme or Off).
- Each styled instance keeps its previous look in one attribute, `VluxyMaterialIcons_Prev`
  (`""` = no icon and no tint, else `icon|RRGGBB`). Re-applying the same theme writes nothing.
- Overrides: `VluxyMaterialIcons_Override` on a folder or model (`Pure/Override`): absent = Auto
  (the theme decides), `"off"` = opt out (released like Default; `"off|icon|RRGGBB"` also keeps the custom look for when it is turned back on), `"icon|RRGGBB"` = custom look
  (either part may be empty); junk counts as Auto. Set from the Folders page's properties pane
  (`Ui/OverridePane`, follows the Folders page's own selection; drag its top edge to resize, the size is saved) through `ThemeActions.SetOverride`,
  which restyles just those via `FolderTint.Refresh` in one undo step; a mixed selection gets only
  the changed part. The pane hides Colour unless a Folder is selected (IconTint is Folder-only) and
  shows "Theme gives" (`Library.Match` on the applied theme; none when no theme is applied) for Custom and Off.
- Folders page: header toggle `Themes | Folders`. `Ui/FolderTree` shows the roots Apply sweeps,
  folders and models only, windowed rows, lazy budgeted scans (`Services/PlaceTree`,
  `Pure/Tree`), search, and its own selection (never Studio's Selection); it writes nothing itself.
- Sharing: `ServerStorage.VluxyMaterialIconsConfig` holds the shared themes (each with its
  sharer's Roblox user id as `Owner`) and the applied theme, as JSON in one attribute. Written only
  by Share and Apply, editing only the user's own entries at write time; a corrupt or newer config
  is never overwritten.

Code map: `src/Pure` (Rules, Library, Themes, Lists, Hex, Text, Window; Lune-tested),
`src/Services` (FolderTint = the sweep, PlaceConfig, ThemeActions = what the buttons do),
`src/State/Store.luau`, `src/Ui` (Panel = layout, ThemeList, RuleList (windowed), RuleEditor,
IconPicker, ColorWheel, Controls, Hint, Kit, Style, Icons).

## Studio / Rojo-Hub

Project `vluxymaterialicons`; the dev place is the same one VluxyBuildingTools uses. Move the place
back with `request_place` for VluxyBuildingTools work. Pressing Play shows the panel:
`default.project.json` (dev only) copies `src` to `ReplicatedStorage.VMI_PreviewSource` and runs
`dev/Preview.client.luau`, which mounts the panel at plugin size with the real `ThemeActions` and
printing stubs for FolderTint and PlaceConfig. Click with Studio MCP `user_mouse_input` at
AbsolutePosition (it adds the top-bar inset itself); `_G.VMI` holds `store` and `actions`. The plugin build never includes it. Studio MCP
`execute_luau` caches `require` results between calls: test code must clone the source folder and
require the clone.

## Release plan (started 2026-12-06)

Goal: a clean, easy, modern plugin that other developers can use. The look is about 90% done, so
polish it rather than redesign it; reviewers may simplify any part of the UI, or make a part richer when there is a clear reason. Each stage is one PR.
Every round: 3 Opus reviewers (designer, first-time Roblox dev, critic) use the panel in a play-test
and suggest changes -> an Opus lead chooses -> Sonnet builds -> verify -> Opus Studio check -> a Fable
gate passes the stage or lists the changes for the next round (at most 3 rounds, then ask the user).

0. Play-test harness. Done.
1. Style rules (`dev/STYLE.md`), first run and navigation. Done.
2. Themes flow. Done. Owner hand check: the armed-delete hint with a real mouse; the shared hint and
   Reapply toast in a real place.
3. Folders page. Done. Opt-out keeps the custom look (`off|icon|hex`); override toasts say
   "Ctrl+Z undoes it" (no Undo button: it could not be proven through Studio MCP). Stage 6 must
   hand-test Ctrl+Z and the "Custom" tag hint in the real plugin.
4. Visual polish. Done. Focus rings, hover per STYLE, delete arm, scroll into view; a Light palette
   chosen once at load from Studio's theme (a theme switch needs a plugin reload; harness:
   `ReplicatedStorage` attribute `VMI_Theme = "Light"`). No `UserInputService`: input in a dock widget
   does not reach it. Stage 6 hand-checks in the real widget: hint over a focused field, menu close
   (pane click, focus release), Light and Dark at Studio start, menu hover in Light.
5. Robustness. Done (round 1): play data models load nothing; no write when no undo recording can
   start; rename, delete and share are one undo step (`PlaceConfig.Batch`); `find` skips same-named
   non-Configurations; toast timer clears only its own message; `CleanIcon` anchored; Apply skips
   deleted and re-picks renamed instances; Escape cancels theme rename and a hidden new row no longer
   grabs focus; big menus, ranges and reveals are capped or batched. Still for the hand check: Escape on
   the Folders right-click menu (Play mode eats Escape); every Studio test gets one Light pass; Light
   toast is white on near-white.
   Stage 5 deferred: Swords pane-vs-tree icon (first check Packages folders or rules changed since
   Apply, then label the pane "after Apply"); PlaceTree incremental rescans; unknown override values
   from newer builds (keep `off`, `off|...` and `icon|RRGGBB` readable); search results keep a
   destroyed folder's row, and the "N found" count, until the query changes when its root is collapsed;
   stale rows after a hidden container is removed; tree cost in a big place;
   owner decision: Undo after delete restores only the plugin copy (the toast says to share again).
6. Release: toolbar icon, README and screenshots, public-repo check, final Fable gate.
   Release blocker (owner hand check, real plugin in Edit mode; Studio MCP cannot click a dock
   widget): rename an applied, shared custom theme, press Ctrl+Z once, and check the name and the
   applied theme go back together in one step. Also hand-check every "Stage 6 hand-check" above.
   Owner checklist before publishing (real plugin in Edit mode: `npm run plugin:build`, restart Studio):
   1. The toolbar icon is approved and shows on both buttons; recheck folder icons still "Reviewing".
   2. Release blocker: rename an applied, shared custom theme, Ctrl+Z once: name and applied theme
      go back together.
   3. Themes: armed-delete hint with a real mouse; shared hint and Reapply toast in a real place.
   4. Delete a shared theme, Ctrl+Z: the toast says to share it again.
   5. Folders: set an Icon, a Colour, untick Styled; Ctrl+Z undoes each; the "Custom" tag hint shows.
   6. Folders: Escape, a pane click and a focus release close the right-click menu.
   7. A hint over a focused field does not show.
   8. Start Studio in Dark, then Light: the panel matches; in Light check menu hover and toast text;
      one Light pass of checks 2-7.
   9. Distribution is local for now (no Creator Store): GitHub pre-release `v0.1.0` holds the
      `npm run plugin:file` output. After checks 1-8 pass, mark it a full release.

## Assets

- `assets/icon.png`: plugin icon, uploaded to the Vlux group as `rbxassetid://71315213123814`
  (both toolbar buttons; moderation was "Reviewing" on 2026-12-06).
- `assets/folders/`: the Material Icon Theme folder PNGs (MIT, licence beside them), uploaded as
  Image assets to the Vlux group; ids live in `src/Pure/Themes.luau`.

## Facts

- `ExplorerIconContent` is a plain `Content`: one icon per image, no sprite sheets.
- `IconTint` is Folder-only; only the hue is used; an untinted folder reads black (0, 0, 0).
- `ChangeHistoryService` recordings: `Cancel` keeps the changes but drops the undo step, so the
  plugin always commits.
- Apply's write phase never yields: one atomic undo step (lead decision, stage 5).
- A nil `TryBeginRecording` means no write; `PlaceConfig.Batch` groups several config writes into one step.

## Next

1. Recheck moderation on icons that were still "Reviewing" at upload time.
2. Commit a generator for the MaterialIcons/StandardColored rule rows under `dev/` (they were made
   by a throwaway script: extension `folderIcons.ts` names + Roblox extras).
3. Known limits: Ctrl+Z of a delayed shared-theme write undoes the place copy only; two teammates
   sharing one name at the same moment in Team Create can still write two entries.
4. Follow-ups from the final gate: drop the unused `nameWords` parameter of `Rules.Match` once
   callers stop passing it (`IconPicker` and `RuleList` still use it); specs for `Hex`, `Lists.Move/Remove` and Themes data sanity; confirm unmount destroys
   every UI connection; owner to judge the wally scope in `wally.toml` and the dev place details in
   `default.project.json` for a public repo.
5. Ideas: toolbar icons; an icon picked from a folder's contents (all Sounds, all Scripts).
