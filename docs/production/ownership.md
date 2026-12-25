# Who owns what: the area chats

Each area is one chat (one thread). An area edits only the paths it owns, so two chats never change the same file. Everyone may **read** everything.

Every chat branches from the newest `main`, works on a branch named `area/<area>-<topic>` (for example `area/gui-hud-frame`), keeps PRs small, and updates from `main` before asking to merge.

## The areas

| Area | Owns (may edit) | Main agents |
|---|---|---|
| **1. Logic** (game code, the only regular Studio user) | `src/server/**` except `src/server/Monetization/**`; `src/client/CombatView.client.luau`, `src/client/Controllers/**`; `src/shared/CombatConfig.luau`, `src/shared/PixelSprites.luau`, `src/shared/Net/**`; `default.project.json`, `rokit.toml`, `selene.toml`, `stylua.toml`, `tools/studio_sync.py` | `luau-programmer`, `roblox-backend-engineer`, `performance-engineer` |
| **2. Dragon design** (dragons, eggs, gear, skills) | `docs/design/dragons/**`; `src/shared/Config/Dragons.luau`, `Eggs.luau`, `Gear.luau`, `Skills.luau`; `src/shared/SpriteSheets.luau`; `assets/sprites/dragons/**` | `game-designer`, `systems-designer`, `technical-artist` |
| **3. Maps** (worlds, backgrounds, wave themes, pets, sound, store page) | `docs/design/worlds/**`; `src/shared/Config/Worlds.luau`, `src/shared/Config/Ambient.luau`, `src/shared/Config/Arenas.luau`, `src/shared/Config/Winter.luau`; `src/client/Background.luau`; `assets/backgrounds/**`; egg and gear pictures: `docs/design/items/**`, `assets/sprites/eggs/**`, `assets/sprites/gear/**`; painted menu icons: `assets/sprites/icons/**`, `src/shared/Config/Icons.luau`; pets: `docs/design/pets/**`, `src/shared/Config/Pets.luau`, `assets/sprites/pets/**`; music and sounds: `docs/design/sound/**`, `src/shared/Config/Sounds.luau`, `src/client/SoundPlayer.luau`; store page: `docs/design/store/**`, `assets/store/**` | `technical-artist`, `game-designer` |
| **4. GUI** (HUD, menus, banners, popups) | `docs/design/ui/**`; `src/client/UI/**`; `src/shared/Config/UiTheme.luau`; `assets/ui/**` | `ui-ux-designer`, `gui-artist` |
| **5. Monetization** (passes, products, summons, odds, pity) | `docs/design/monetization/**`; `src/server/Monetization/**`; `src/shared/Config/Products.luau`, `Summons.luau` | `economy-designer`, `liveops-growth` |
| **6. Enemies and bosses** (mobs, wave mixes, world bosses, Boss Rush, Secret Boss, attack effects) | `docs/design/enemies/**`; `src/shared/Config/Enemies.luau`, `Bosses.luau`, `Waves.luau`; `assets/sprites/mobs/**`, `assets/sprites/bosses/**`; attack effects: `docs/design/effects/**`, `src/shared/Config/Effects.luau`, `src/client/EffectPlayer.luau`, `assets/sprites/effects/**` | `game-designer`, `systems-designer`, `technical-artist` |
| **7. Testing** (playtests, bug reports, automated tests) | `tests/**`; `.github/**`; `docs/production/playtests/**`; `docs/production/bugs.md` | `qa-playtester`, `performance-engineer` |

**Shared files** (`CLAUDE.md`, `README.md`, `docs/game-design.md`, `docs/roadmap.md`, `docs/production/*.md` other than the ones above, `.claude/**`) change only through the project's lead thread, never from an area chat.

New file not in this table? It belongs to the area whose folder it sits in. If it fits no area, ask the lead thread before creating it.

## Needing a change in someone else's file

Don't edit it. Write the request in your own hand-off file, `docs/production/handoffs/<your-area>.md` (one file per area, so these never collide): which file, what change, and why. The owning chat picks it up.

Known first hand-off: `src/client/CombatView.client.luau` still holds the HUD. Logic's first task is to split the HUD out into `src/client/UI/` and hand it to GUI. Until then GUI designs and builds new screens in `src/client/UI/` and doesn't touch `CombatView`.

Config files are read by logic code. Areas 2, 3, 5 and 6 agree the table shape with logic in a hand-off before the first version, and after that only add or retune entries.

## Roblox Studio: taking turns

There is one Studio on Filip's PC, and two chats need it: **Logic** (sync code, quick checks) and **Testing** (full playtests). No other area uses Studio; they hand Studio steps to Logic.

**One window only (Filip's rule).** Use the Studio window that is already open and connected to Rojo. Never open a second one, not even for a quick test, and never close or replace the open place: Filip then has to connect Rojo again.

1. **The lock.** Before using Studio, read `/mnt/project-files/production/studio-lock.md`. If it is empty or says `free`, write `in use: <area>, since <time>, for <task>`, then re-read it 10 seconds later to make sure your line is still there. When done, write `free`.
2. **One session at a time, at most 30 minutes.** End every session by stopping any play test and leaving Studio in Edit mode.
3. **Logic goes first.** Testing plays the newest `main` after a merge. If Logic needs Studio while Testing holds it, Logic waits for the current play test to finish.
4. **Stale lock.** A lock older than 60 minutes counts as free; note that in your report.
5. **Never publish.** Nobody saves to Roblox or publishes the place without Filip saying so.
