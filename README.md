# VluxyMaterialIcons

A Roblox Studio plugin by Vlux Entertainment that gives your folders and models Explorer icons and
colours based on their names, like the Material Icon Theme does in VS Code.

## Use

1. Open the panel from the toolbar.
2. Pick a theme: **Material Icons** (folder icons), **Standard Colored** (colours only) or your own.
3. Press **Apply**. Every folder and model in the place is styled at once, as one undo step.
   Apply again after you add or rename folders; nothing runs in the background.

**None** removes everything the plugin set. Icons are saved in the place, so your whole team sees
them.

## Your own themes

Copy a built-in theme to edit it. A rule lists names (matched as whole words, so `SoundEffects`
matches "sound"), a colour and an icon; the first matching rule wins. Share a theme to make it
available to everyone who opens the place.

To make an exception, open the **Folders** page (top bar). It shows the place's folders and models
under each service, with search; it has its own selection and never changes the Explorer's. With folders or
models selected, the pane under the tree sets them to **Off** so Apply never changes them,
**Custom** to give them their own icon or colour, or **Auto** to hand them back to the theme. On
Custom and Off it also shows what the theme would give them.

The panel follows Studio's Light or Dark theme when the plugin loads. After you switch the theme in Studio,
the panel keeps its old look until Studio restarts.

## Develop

Setup: `rokit install`, `npm run packages:refresh`, `npm run verify`. Build the plugin with
`npm run plugin:build`.

## License

MIT, see `LICENSE`. The folder icons come from
[Material Icon Theme](https://github.com/material-extensions/vscode-material-icon-theme) (MIT); their
notice is in `assets/folders/LICENSE-material-icon-theme`.
