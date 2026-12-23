# Hand-offs from maps

## To Logic

New: `src/shared/Config/Worlds.luau`, and `src/client/Background.luau` now draws real art for all 8 worlds.

1. The backgrounds are uploaded and their ids are in `Worlds.luau`.
2. **`Background.create(world)`** no longer takes `GROUND_Y`. The ground starts at 69% of the screen height, just above where the squad's feet are now. An extra argument does no harm.
3. **`Background.setWorld(id)`** switches worlds behind a short curtain. Call it when the server says the player is in another world. Calling it again with the same id does nothing, so it's safe on every state update.
4. **Unlocking:** `Worlds.isUnlocked(world, bossesBeaten)`, where `bossesBeaten` is a set of boss ids from `Bosses.luau`. Check it on the server before moving a player.

### Pets (after gear)

`src/shared/Config/Pets.luau` holds the 16 pets, odds, buffs, slots and price. Rules are in `docs/design/pets/pets.md`.

- **Save:** `pets = { [petId] = { count, golden } }` and `petTeam = { petId, ... }`. Both only need a default in `Schema.luau`.
- **Buying an egg:** take `Pets.eggCost(goldPerKill)`, where `goldPerKill` is what a normal mob pays at the player's best wave. Then `Pets.roll(random, random)` on the server.
- **Merging:** needs `count >= Pets.MERGE_COUNT` and not golden yet. Take 5 away and set `golden`.
- **Equipping:** at most `Pets.slots(bestWave)`, and each pet once.
- **Buffs:** `Pets.teamBuffs(equipped)` returns multipliers. `Power` and `AttackSpeed` apply to all four dragons, `Gold` to kill, wave and offline Gold, `EggFind` to the egg chance per kill.
- **UI data:** `petEgg.odds = Pets.odds()`, `buff = Pets.buffText(pet, golden)`, `petMerge = Pets.MERGE_COUNT`.

### Sound

`src/client/SoundPlayer.luau` plays everything in `src/shared/Config/Sounds.luau`. In `CombatView`: `local SoundPlayer = require(script.Parent:WaitForChild("SoundPlayer"))`. You can call it as often as things happen, since it drops repeats that come too fast.

| Where in `CombatView` | Call |
|---|---|
| `WaveStart` | `SoundPlayer.fight(data.world, data.bossTier, data.mode == "rush")` on every wave. For a boss also `SoundPlayer.play(if data.bossTier == "World" or data.bossTier == "Secret" then "WorldBossArrives" else "BossArrives")` |
| `Hit`, in the callback where the shot lands | `SoundPlayer.play(if data.crit then "Crit" else "Hit")` |
| `playSkill` (ultimates and gear attacks) | `SoundPlayer.ultimate(def.element)`, when `def` exists |
| `EnemyDied`, inside the 0.2 s delay | `"Coin"`, and `"EggDrop"` or `"GearDrop"` per drop |
| `dragonHurt` | `"DragonHurt"` |
| `BossSkill` | `"BossSkill"` |
| `WaveCleared` | `"WorldCleared"` if `data.worldCleared`, otherwise `"WaveCleared"` |
| `TeamDown`, `LevelUp` | `"TeamDown"`, `"LevelUp"` |

**Save:** two numbers from 0 to 1, `musicVolume` and `effectsVolume` (default 1), next to the player's other settings. Clamp them on the server.

### Arenas

Boss Rush, secret bosses and the server world boss get their own place. In `CombatView`, one line in `WaveStart`, next to `SoundPlayer.fight`, on every wave:

`Background.setArena(Arenas.forFight(data.bossTier, data.mode))`

`Arenas` is `Config/Arenas`. It returns nil for ordinary fights, which brings the world back, so there is nothing to call when a fight ends. For the server world boss, send `mode = "worldBoss"` in `WaveStart`. If that boss gets its own screen instead, call `Background.setArena("WorldBoss")` when it opens and `Background.setArena(nil)` when it closes.

### Moving worlds

Nothing to call: `CombatView` already does it. **Save:** one boolean, `ambient` (default nil, meaning the player never chose), next to the player's other settings.

## To GUI

For a world map, arrival banner or world name in the top bar, read `Worlds.get(id)`: `name`, `tagline`, `elements`, `accent` (that world's colour), and `far` or `near` as a picture for the card. The mentor's lines are `intro` and `victory`.

**Pets:** the real pets are in `src/shared/Config/Pets.luau`. The pictures are one 4 x 4 sheet and a golden copy: `Pets.SHEET` or `Pets.SHEET_GOLDEN` is the image, and `Pets.frame(pet)` returns its ImageRectOffset and ImageRectSize. Rare pets are up to 128 px, so use `ResampleMode.Default` where the slot is smaller. Until the ids are filled in, keep the atlas icons.

**Sound:** `local SoundPlayer = require(script.Parent.Parent:WaitForChild("SoundPlayer"))` from a file in `src/client/UI/`.

- **Taps:** one line in `Kit.tap`, before `onTap`: `SoundPlayer.play("Tap")`. That covers every button.
- **Results of a tap:** `"Buy"`, `"Equip"`, `"Upgrade"`, `"Merge"`, and `"Deny"` when the server refuses. Welcome-back Gold and rewards: `"Buy"`.
- **Hatching:** `"EggWobble"` on each wobble and `"EggCrack"` when the shell cracks. Also call `SoundPlayer.hatch(rarity, revealIn)` once, when the egg starts to shake. `revealIn` is the seconds until the dragon shows, so the build-up peaks right then. `Reveal.hatch` takes 1.65 s, plus 0.6 s when the hatchling peeks out. Use the same call for pets and single summons, and for a 10-pull use the best rarity in it.
- **Settings:** two sliders, music and effects, from 0 to 1: `SoundPlayer.setMusicVolume(v)`, `SoundPlayer.setEffectsVolume(v)`, and `SoundPlayer.getVolumes()` for where they stand. Set them once from the save when the game starts.

**Backdrops:** `Arenas.Backdrops.Altar` goes behind summon reveals and the "awakens soon" scene. `Arenas.Backdrops.RareHatch` goes behind `Reveal.hatch` from Legendary up. Both are 480 x 270: full screen, `ScaleType.Crop`, `ResampleMode.Pixelated`. The rare-hatch picture is grey, so set `ImageColor3` to a light version of the rarity colour. An empty id means that it isn't uploaded yet: keep the plain dark layer then.

**Menu icons:** `src/shared/Config/Icons.luau` has `SHEET`, `FRAME` (64 x 64) and `Frames[name]`, the top left corner of each icon, under the atlas names. While `SHEET` is empty, keep the atlas. The dark outline is part of the picture and touches the frame's edge. Below 32 px on screen, `ResampleMode.Default` reads better than `Pixelated`, which drops whole rows of pixels. `nest` is only the front rim, for an egg behind it, in the same place as the old one. These stay in the atlas: arrow, plus, close, lock, check, dot, star, select, rays, pointer, the eggs by rarity and the pets.

**Moving worlds:** one switch in the settings, "World effects": `Background.setAmbient(on)`, and `Background.getAmbient()` for where it stands. When the game starts, call `setAmbient` only if the save has a choice. Otherwise leave it, because it already follows the player's own reduced-motion setting.

## To Testing

**Arenas:** the six pictures are uploaded. To look at an arena without playing up to it, call `Background.setArena("WorldBoss")`, `"BossRush"`, `"Secret"` and then `nil`.

**Sound:** all 56 ids loaded in Studio on 2026-12-22. Nobody has listened yet, so tell me about sounds that are too loud, too quiet or don't fit.
