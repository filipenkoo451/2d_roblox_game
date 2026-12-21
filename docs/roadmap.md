# Roadmap: from prototype to launch

This is the order we build in. Each milestone ends with a playtest in Studio and a merged PR. We don't start a milestone until the one before it is done. The game rules live in `docs/game-design.md`, and the art rules live in `docs/art-pipeline.md`.

Status on 2026-12-21: milestone 0 is in review (PR 3 and PR 4). Milestone 1 is next.

## 0. Playable prototype (placeholder art)
Build the combat loop with code-drawn placeholder sprites.
**Done when:** a squad of 4 dragons auto-fights waves, gets gold and XP, levels up, has ultimates, and shows the full HUD layout. Status: PR 3 and PR 4.

## 1. Art pipeline and style lock
Follow `docs/art-pipeline.md`. Make the starter art: Ember, one mob, one world-1 background and the HUD frame.
**Done when:** Filip approves those sprites. They are uploaded to Roblox and shown in the game through `SpriteSheets` in place of the placeholders, crisp and pixel-perfect, with idle and attack animations.

## 2. Core combat polish
Give all 4 starter dragons real art. Add normal skills as well as ultimates, elements and their bonuses, the 3 roles, hit-stop and pooled damage numbers.
**Done when:** a 10-minute session feels good on PC and phone, and the frame rate holds on a mid-range phone.

## 3. Saving
Save player data with session locking: level, gold, gems (earned and bought tracked apart), best wave, dragons and items. Add offline gold.
**Done when:** leaving and rejoining keeps everything, two servers can't duplicate data, and a save survives a server shutdown.

## 4. Eggs and hatching
Add egg drops from waves, the Hatchery with nests and timers, the 3 starter choice, and the tutorial that ends in the Mythic reward.
**Done when:** a new player is guided to their first hatch, eggs hatch on time even while offline, and the rarity odds are shown.

## 5. Equipment
Add gear drops, gear slots that depend on dragon rarity, attunement, and 3 gear abilities.
**Done when:** gear changes stats in combat, locked slots show why they're locked, and drops follow `DropTables`.

## 6. Worlds and bosses
Build worlds 2 and 3, each with its own art set. Add the world boss at wave 50, the world boss timer, Boss Rush and the Secret Boss.
**Done when:** beating a world boss unlocks the next world with new eggs and gear, and 3x speed unlocks at world 3.

## 7. Summons, pets and retention
Add the Summon Altar with shown odds, pity and Star Dust, plus pets, daily quests and the friends boost.
**Done when:** the odds shown come from the same config the server rolls with, and pity is tested.

## 8. Monetization
Add game passes and developer products from the design doc, with the PolicyService checks for paid random items.
**Done when:** every purchase grants exactly once (receipts are tested), and the purchases pass the `roblox-monetization` checklist.

## 9. Launch
Add analytics funnels, run a security pass (`roblox-security`) and a publish checklist (`roblox-publish-checklist`), make the icon and thumbnails, then soft launch.
**Done when:** the game is public, with no critical errors in the first 48 hours, and we know our day-1 retention.
