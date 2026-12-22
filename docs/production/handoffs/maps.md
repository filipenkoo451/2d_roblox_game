# Hand-offs from maps

## To Logic

New: `src/shared/Config/Worlds.luau`, and `src/client/Background.luau` now draws real art for all 8 worlds.

1. The backgrounds are uploaded and their ids are in `Worlds.luau`.
2. **`Background.create(world)`** no longer takes `GROUND_Y`. The ground starts at 69% of the screen height, just above where the squad's feet are now. An extra argument does no harm.
3. **`Background.setWorld(id)`** switches worlds behind a short fade. Call it when the server says the player is in another world. Calling it again with the same id does nothing, so it's safe on every state update.
4. **Unlocking:** `Worlds.isUnlocked(world, bossesBeaten)`, where `bossesBeaten` is a set of boss ids from `Bosses.luau`. Check it on the server before moving a player.

### Pets (after gear)

`src/shared/Config/Pets.luau` holds the 16 pets, odds, buffs, slots and price. Rules are in `docs/design/pets/pets.md`.

- **Save:** `pets = { [petId] = { count, golden } }` and `petTeam = { petId, ... }`. Both only need a default in `Schema.luau`.
- **Buying an egg:** take `Pets.eggCost(goldPerKill)`, where `goldPerKill` is what a normal mob pays at the player's best wave. Then `Pets.roll(random, random)` on the server.
- **Merging:** needs `count >= Pets.MERGE_COUNT` and not golden yet. Take 5 away and set `golden`.
- **Equipping:** at most `Pets.slots(bestWave)`, and each pet once.
- **Buffs:** `Pets.teamBuffs(equipped)` returns multipliers. `Power` and `AttackSpeed` apply to all four dragons, `Gold` to kill, wave and offline Gold, `EggFind` to the egg chance per kill.
- **UI data:** `petEgg.odds = Pets.odds()`, `buff = Pets.buffText(pet, golden)`, `petMerge = Pets.MERGE_COUNT`.

## To GUI

For a world map, arrival banner or world name in the top bar, read `Worlds.get(id)`: `name`, `tagline`, `elements`, `accent` (that world's colour), and `far` or `near` as a picture for the card. The mentor's lines are `intro` and `victory`.

**Pets:** the real pets are in `src/shared/Config/Pets.luau`. The pictures are one 4 x 4 sheet and a golden copy: `Pets.SHEET` or `Pets.SHEET_GOLDEN` is the image, and `Pets.frame(pet)` returns its ImageRectOffset and ImageRectSize. Rare pets are up to 128 px, so use `ResampleMode.Default` where the slot is smaller. Until the ids are filled in, keep the atlas icons.
