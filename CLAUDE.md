# CLAUDE.md

Guidance for Claude Code in this repository. Read `dev/HANDOFF.md` (the design and what is next)
before starting work.

## Usage

Usage runs out fast, so keep it low.

- **Agents run on named models, never Fable unless the user asks.** Sessions default to Sonnet.
  Haiku for lookups and research, Sonnet for building and checking (`.claude/agents/`).
- **No Workflow tool, no `ultracode`, no multi-agent fan-outs.** One cheap subagent at a time.
- **Keep output small.** Send `npm run verify` logs to a file and show only failures or the last
  ~30 lines. Grep and read line ranges before opening a file.
- **Briefs state the files, a "done when" and a stop rule** (at most 2 fix rounds, then report).
- Keep sessions to one job; when it ends, update `dev/HANDOFF.md`.

## Non-negotiables

1. **`main` changes only through a pull request.** Work on branches; never force-push; never commit
   to `main` directly. Claude may open and merge its own PRs once `npm run verify` is green.
2. **`npm run verify` before every commit.** Green means well-formed, not working.
3. **Never start a Studio play-test unless the user asks.**
4. **Pure means pure.** Nothing under `src/Pure/` touches a Roblox API; it is tested under Lune.
5. **Never hand-edit generated files:** `Packages/`, `sourcemap.json`.
6. **Clean up every connection.** Functions that connect return their cleanup; Trove holds the rest.
7. **Touch only what the plugin owns in the place.** It sets `ExplorerIconContent`, `IconTint` and
   its own `VluxyMaterialIcons_*` attributes, and the one `ServerStorage.VluxyMaterialIconsConfig`
   (shared themes and the applied theme), written only on Share and Apply. Every change is one undo step.
8. **Public repo.** No personal names, emails or local paths in committed files.

## Project

**VluxyMaterialIcons**, a public Roblox Studio plugin by Vlux Entertainment that gives folders and
models Explorer icons and tints by name, using themes plus the user's own rules. Luau, `--!strict` everywhere. Rojo
(`default.project.json` serves the source into `ServerStorage.VluxyMaterialIcons`; `plugin.project.json`
builds the installable plugin). Wally packages: Signal, Trove, vide. Tools are pinned in
`rokit.toml`; run `rokit install`, then `npm run packages:refresh`.

This is a sibling of VluxyBuildingTools (`../VluxyBuildingTools`) and shares its layout, gates and
conventions; look there for working examples (Services, Store, vide panel, Controls).

## Commands

| Task | Command |
|---|---|
| All gates (format, lint, Lune tests, both Rojo builds, strict types) | `npm run verify` (`--fix` reformats first) |
| Install packages, sourcemap and package types | `npm run packages:refresh` |
| Tests alone | `npm test` or `lune run tests/runner [pattern]` |
| Build the plugin file | `npm run plugin:build` |

## Conventions

- Folders PascalCase. Locals camelCase, constants PascalCase, never-changing constants UPPER_SNAKE.
  Exported functions PascalCase, local ones camelCase, private `_camelCase`.
- Attributes the plugin writes into the place are named `VluxyMaterialIcons_<Purpose>`.
- Name a cleanup method `Destroy` so Trove picks it up.
- Every function gets a block comment: `--[[ ]]` for locals, Moonwave `--[=[ ]=]` with `@class` for
  exported modules. Three sentences or fewer. No trailing `--` comments.
- Never cast away a nil you then check: write `:: BasePart?`.
- Commits: loose conventional commits, `feat(Scope): ...` and `fix(Scope): ...`.
