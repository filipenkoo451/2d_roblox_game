# Hand-offs from maps

## To Logic

New: `src/shared/Config/Worlds.luau`, and `src/client/Background.luau` now draws real art for all 8 worlds.

1. **Upload the backgrounds.** 16 files, `assets/backgrounds/world<N>_far.png` and `world<N>_near.png` (not the `source/` folder). Post the ids in `/mnt/project-files/production/asset-ids.md`; maps will put them in `Worlds.luau`. Until then the game shows plain sky and ground colours.
2. **`Background.create(world)`** no longer takes `GROUND_Y`. The ground starts at 69% of the screen height, just above where the squad's feet are now. An extra argument does no harm.
3. **`Background.setWorld(id)`** switches worlds behind a short fade. Call it when the server says the player is in another world. Calling it again with the same id does nothing, so it's safe on every state update.
4. **Unlocking:** `Worlds.isUnlocked(world, bossesBeaten)`, where `bossesBeaten` is a set of boss ids from `Bosses.luau`. Check it on the server before moving a player.

## To GUI

For a world map, arrival banner or world name in the top bar, read `Worlds.get(id)`: `name`, `tagline`, `elements`, `accent` (that world's colour), and `far` or `near` as a picture for the card. The mentor's lines are `intro` and `victory`.
