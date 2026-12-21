# Logic hand-offs and data contract

This is what logic code exposes, for the GUI, monetization, dragon and enemy areas. Logic keeps it up to date. If you need something that isn't here, add a request at the bottom.

## Player save (`src/server/Data/`)

- `DataService` gives every player one save with session locking. Studio uses its own store (`PlayerData_v1_Studio`). An unpublished place plays without saving and prints a warning.
- Server API:
  - `getData(player)` returns the live table, or nil until it has loaded.
  - `waitForData(player)` yields until the save has loaded.
  - `saveNow(player)` yields until the save is written, then returns true or false.
  - `loaded` is a signal that fires with `(player, data)`.
  - `newUid()` returns a fresh id.
- The player gets the attribute `DataLoaded = true` once their save is ready.
- Autosave runs every 60 s, plus on leave and on shutdown (all players saved at once).
- Offline gold is paid when the save loads: up to 8 h, nothing for under 2 minutes, at 50% of the online rate for the player's best wave. Tune it in `CombatConfig.Offline`. The client gets `CombatEvent("OfflineEarnings", { gold, seconds })`.

### Save shape (`Schema.luau`, version 1)

| Field | Meaning |
|---|---|
| `level`, `xp`, `gold`, `wave`, `bestWave` | Player progress |
| `lastSeen`, `createdAt` | `os.time()` values |
| `settings` | `{ speed, auto }` |
| `dragons` | `[uid] = { id, rarity, level, stars, gear = { [slot] = gearUid } }`, filled in by the egg system |
| `team` | Up to 4 dragon uids, front to back |
| `eggs` | `[uid] = { rarity, dragonId, source, gotAt }`. The dragon is rolled when the egg drops |
| `nests` | `[i] = { eggUid, startedAt, readyAt }` |
| `gear` | `[uid] = { id, slot, rarity, level, bonuses }` |
| `counters` | Pity counters, tutorial flags, one-time rewards |
| `monetization` | Owned and created by `src/server/Monetization`. Saved whole, and logic never edits it |

## Player attributes the HUD can read

`Level`, `XP`, `XPNeeded`, `Gold`, `Wave`, `BestWave`, `DataLoaded`. `Gems` is set by monetization.

## Combat events (`ReplicatedStorage.CombatEvent`, server to client)

`WaveStart`, `Hit`, `Ultimate`, `EnemyDied`, `DragonHit`, `WaveCleared`, `TeamDown`, `LevelUp`, `Controls`, `OfflineEarnings`. The payloads are in `src/server/CombatService.server.luau`.

Client to server: `Ready`, `SetSpeed(n)`, `SetAuto(bool)`, `SetPaused(bool)`, `Ultimate(index)`. These are type-checked and rate-limited.

## Monetization hook (`src/server/Main.server.luau`)

`MonetizationService.start(deps)` is called once at boot if `Server.Monetization.MonetizationService` exists. Today `deps` has `getData` and `saveNow`. `grantDragons`, `getEgg` and `skipHatch` are added with the egg system.

## Requests to other areas

- **GUI:** show a "Welcome back" popup for `OfflineEarnings`. For now the battle view uses `Hud.showToast`.
