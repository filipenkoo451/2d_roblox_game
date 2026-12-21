# 2D Roblox idle game: dragon idle RPG (working title "Dragon Hatchers")

A Roblox experience: a 2D, 16-bit pixel-art, side-scrolling idle RPG. A squad of 4 dragons auto-fights endless waves and bosses; waves drop eggs and gear; worlds unlock as you beat world bosses.

Read first: `docs/game-design.md` (the plan), `docs/roadmap.md` (build order), `docs/art-pipeline.md` (art rules), `docs/production/ownership.md` (who edits what).

## Stack
- **Luau** (`--!strict`), synced into Roblox Studio with **Rojo** (`rojo build` must pass). Layout: `src/server` -> ServerScriptService.Server, `src/client` -> StarterPlayerScripts.Client, `src/shared` -> ReplicatedStorage.Shared.
- The game is 2D: drawn with ScreenGuis and sprite-sheet ImageLabels (`ResampleMode = Pixelated`), not a 3D world.
- Studio is reached through the Roblox Studio MCP. Without `rojo serve`, use the `studio-sync` skill. Only one chat uses Studio at a time: follow the lock in `docs/production/ownership.md`. Use only the one Studio window that is already open and connected to Rojo (Filip's rule): never open a second one, and never close or replace the open place.

## Rules
1. The server owns currency, drops, hatching, summons, time and saves. Validate and rate-limit every RemoteEvent.
2. Offline earnings are computed on the server from a saved timestamp, with a cap.
3. Phone first: every screen must work at 667 x 375 landscape.
4. Tunable numbers live in `src/shared/Config/`, never in logic.
5. Follow Roblox Community Standards and monetization policy: show odds for paid random items and respect PolicyService.
6. Keep the game original: genre mechanics are fine, but no names, characters, art or text from other games.
7. Run `lune run tests/run` (Lune 0.10.4, see `tests/README.md`) before merging anything in `src/server` or `src/shared`. GitHub runs it on every PR too; don't merge while it fails.
8. Edit only files your area owns (`docs/production/ownership.md`). Never publish the place without Filip's go-ahead.

## Agents (`.claude/agents/`)
- Lead: `producer`, `creative-director`
- Design: `game-designer`, `systems-designer`, `economy-designer`
- Build: `luau-programmer`, `roblox-backend-engineer`, `ui-ux-designer`, `gui-artist`, `technical-artist`
- Quality and growth: `qa-playtester`, `performance-engineer`, `liveops-growth`

## Skills (`.claude/skills/`)
- Parallel work: `swarm` (the studio team by role), `swarm-it` (any task split across subagents).
- Game design: `rpg`, `game-feel`, `game-ui-ux`, `game-docs`, `roblox-simulator-economy`.
- Code: `roblox-luau`, `roblox-architecture`, `roblox-networking`, `roblox-data`, `roblox-security`, `roblox-performance`, `roblox-code-review`, `roblox-debugging`, `roblox-tooling`.
- Studio: `roblox-studio-mcp`, `studio-sync`.
- Look and feel: `roblox-ui`, `roblox-animation-vfx`, `roblox-audio`, `roblox-camera`, `roblox-input`, `roblox-text`, `roblox-building`.
- Money and growth: `roblox-monetization`, `roblox-analytics`, `roblox-growth`, `roblox-publish-checklist`, `roblox-cloud`.
- ECC (`ecc@ecc` plugin, enabled in `.claude/settings.json`) adds general planning, review, TDD and security workflows.

Some skills mention related skills that aren't installed here. Ignore those pointers. Sources and licences: `README.md` and `third_party/licenses/`.
