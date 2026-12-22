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

## To GUI

For a world map, arrival banner or world name in the top bar, read `Worlds.get(id)`: `name`, `tagline`, `elements`, `accent` (that world's colour), and `far` or `near` as a picture for the card. The mentor's lines are `intro` and `victory`.

**Pets:** the real pets are in `src/shared/Config/Pets.luau`. The pictures are one 4 x 4 sheet and a golden copy: `Pets.SHEET` or `Pets.SHEET_GOLDEN` is the image, and `Pets.frame(pet)` returns its ImageRectOffset and ImageRectSize. Rare pets are up to 128 px, so use `ResampleMode.Default` where the slot is smaller. Until the ids are filled in, keep the atlas icons.

**Sound:** `local SoundPlayer = require(script.Parent.Parent:WaitForChild("SoundPlayer"))` from a file in `src/client/UI/`.

- **Taps:** one line in `Kit.tap`, before `onTap`: `SoundPlayer.play("Tap")`. That covers every button.
- **Results of a tap:** `"Buy"`, `"Equip"`, `"Upgrade"`, `"Merge"`, and `"Deny"` when the server refuses. Welcome-back Gold and rewards: `"Buy"`.
- **Hatching:** `"EggWobble"` on each wobble and `"EggCrack"` when the shell cracks. Also call `SoundPlayer.hatch(rarity, revealIn)` once, when the egg starts to shake. `revealIn` is the seconds until the dragon shows, so the build-up peaks right then. `Reveal.hatch` takes 1.65 s, plus 0.6 s when the hatchling peeks out. Use the same call for pets and single summons, and for a 10-pull use the best rarity in it.
- **Settings:** two sliders, music and effects, from 0 to 1: `SoundPlayer.setMusicVolume(v)`, `SoundPlayer.setEffectsVolume(v)`, and `SoundPlayer.getVolumes()` for where they stand. Set them once from the save when the game starts.

## To Testing

**Sound:** no id has been confirmed in Studio yet. In a play test, run this in the client command bar. It prints the ids that didn't load within 30 seconds:

`print(table.concat(require(game.Players.LocalPlayer.PlayerScripts.Client.SoundPlayer).findBroken(), ", "))`

An empty line means that they all loaded. Send me the list, or tell me that it was empty, and I'll fill in `Sounds.Confirmed`. If you can hear the game, also tell me about sounds that are too loud, too quiet or don't fit: nobody has listened to them.
