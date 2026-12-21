# 2D Roblox idle game

A Roblox experience: a 2D pixel-art, side-scrolling idle RPG where the player collects a team of 4 heroes, clears endless waves, fights bosses, summons new heroes and hatches pets. The theme is still to be chosen (see `docs/reference-notes.md`).

## How to work here
- Read `docs/reference-notes.md` for the reference loop and HUD layout before designing features.
- Design specs live in `docs/design/`. Code lives in `src/` (Rojo layout, to be set up).
- Agents: `idle-game-designer` (features and loop), `roblox-luau-engineer` (all Luau and Studio work), `economy-balancer` (curves, prices, gacha math).
- Skills: `roblox-*` for engine facts, `rpg` / `game-feel` / `game-ui-ux` / `game-docs` for general game design. ECC (`ecc@ecc` plugin, enabled in `.claude/settings.json`) adds general planning, review, TDD and security workflows.
- Keep the game original: mechanics can follow genre conventions, but no names, characters, art or text from other games.
- Server-authoritative economy, strict Luau, data-driven configs.
