# VluxyMaterialIcons

A Roblox Studio plugin by Vlux Entertainment that gives your folders and models Explorer icons and
colours based on their names, like the Material Icon Theme does in VS Code.

## Install

- **From a file:** download `VluxyMaterialIcons.rbxmx` from
  [Releases](https://github.com/Vlux-Entertainment/VluxyMaterialIcons/releases) and put it in Studio's
  Plugins folder (Plugins tab, then Plugins Folder). Restart Studio.
- **From source:** clone the repo, run `rokit install` and `npm run packages:refresh`, then
  `npm run plugin:build`. It installs the plugin into Studio's Plugins folder.

## First use

1. Click **Material Icons** in the Plugins toolbar to open the panel.
2. Pick a theme: **Material Icons** (folder icons and colours), **Standard Colored** (colours only), **Studio Classes** or **Studio Glyphs** (Studio's own icons) or
   one of your own.
3. Press **Apply** (in the panel or on the toolbar). Every folder and model in the place is styled at
   once.
4. Do not like it? Press **Ctrl+Z**. One Apply is one undo step.

Apply again after you add or rename folders; nothing runs in the background. To remove everything the
plugin set, pick **None** and press **Clear**. Icons are saved in the place, so your whole team sees
them.

## Settings

Open it with the gear. **Style inside packages** is off by default, so Apply skips Wally `Packages`,
`_Index` and Roblox packages.

## Your own themes

Press **Duplicate** on a theme to make an editable copy. A rule has names, a colour and an icon. Names
match whole words, so `SoundEffects` matches "sound". The first matching rule wins.

## Folders page

Open **Folders** in the top bar to change single folders or models. Select them in the tree (it has
its own selection and does not change the Explorer's). Then use the pane below:

- **Icon** and **Colour**: give them their own look. Without one, the theme decides.
- **Styled**: untick it and Apply never changes them.

The pane also shows what the theme would give. Ctrl+Z undoes each change.

## Share with your team

Press **Share** on a theme. Everyone who opens the place sees it as "From place" (read-only). Edits to
a shared theme reach your team as you make them. Press **Share** again to stop.

## Light and Dark

The panel matches Studio's theme when the plugin loads. If you switch Studio's theme, restart Studio to
update the panel.

## Known limits

- Colours work on Folders only. Models get an icon but no colour (a Roblox limit).
- Apply writes every folder at once, so the first Apply in a very large place can pause Studio for a
  second or two. Applying again only changes what differs.
- Once the plugin styles a folder, Apply owns its icon. To keep an icon you set by hand, untick
  **Styled** for that folder on the Folders page.
- Team Create: shared themes and the applied theme live in one place setting. If you press Ctrl+Z on a
  share after a teammate shared something, their change is undone too. Two teammates sharing at the
  same moment, or sharing the same theme name, can hide one share; share again to fix it.
- If you delete a shared theme and press Ctrl+Z, your copy comes back but it is no longer shared.
  Share it again.
- If Studio cannot start an undo step (a play-test runs or another plugin is busy), Apply, sharing and
  the Folders page change nothing and say so. Try again.
- The plugin does not load inside a play-test.

## Contributing

1. Install the pinned tools: `rokit install`.
2. Install packages and types: `npm run packages:refresh`.
3. Check everything (format, lint, tests, builds, types): `npm run verify`. It must pass before a PR.
4. Try the panel without installing: `rojo serve`, connect Studio, press Play. The dev harness
   (`dev/Preview.client.luau`) shows the panel with Apply stubbed out. Set the ReplicatedStorage
   attribute `VMI_Theme = "Light"` to see the Light look. `servePlaceIds` in `default.project.json`
   limits `rojo serve` to the owner's place; remove it locally.
5. Install your build into Studio: `npm run plugin:build`. Make a release file in the repo folder:
   `npm run plugin:file`.

Code rules are in `CLAUDE.md`. Send changes as a pull request to `main`.

## License

MIT, see `LICENSE`. The folder icons come from
[Material Icon Theme](https://github.com/material-extensions/vscode-material-icon-theme) (MIT); their
notice is in `assets/folders/LICENSE-material-icon-theme`.
