# Logic hand-offs and data contract

This is what logic code exposes, for the GUI, monetization, dragon and enemy areas. Logic keeps it up to date. If you need something that isn't here, add a request at the bottom.

## Player save (`src/server/Data/`)

- `DataService` gives every player one save with session locking. Studio uses its own store (`PlayerData_v1_Studio`). An unpublished place plays without saving and prints a warning.
- Server API:
  - `getData(player)` returns the live table, or nil until it has loaded.
  - `waitForData(player)` yields until the save has loaded.
  - `saveNow(player)` yields until the save is written, then returns true or false.
  - `onLoaded(fn)` calls `fn(player, data)` once each save loads.
  - `newUid()` returns a fresh id.
- The player gets the attribute `DataLoaded = true` once their save is ready.
- Autosave runs every 60 s, plus on leave and on shutdown. Every player is saved at once, and the final save retries through short outages.
- Offline gold is paid when the save loads: up to 8 h, nothing for under 2 minutes, at 25% of the 1x rate at the current wave. Tune it in `CombatConfig.Offline`. The client gets `CombatEvent("OfflineEarnings", { gold, seconds })`.

### Save shape (`Schema.luau`, version 1)

| Field | Meaning |
|---|---|
| `level`, `xp`, `gold` | Player progress. The level is capped at 50 x `worldsOpened` |
| `world`, `wave` | Where the squad fights: the world, and the wave inside it |
| `worldsOpened` | Highest world unlocked. Beating a world's wave 50 boss opens the next and moves the squad there |
| `bestWave` | Best wave counted across worlds (`(world - 1) * 50 + wave`) |
| `bestByWorld` | `["1"] = best wave inside world 1`, and so on |
| `lastSeen`, `createdAt` | `os.time()` values |
| `settings` | `{ speed, auto }` |
| `dragons` | `[uid] = { id, rarity, stars, gear = { [slot] = gearUid }, gotAt }` |
| `team` | 1 to 4 dragon uids, front to back |
| `eggs` | `[uid] = { rarity, dragonId, world, source, gotAt, instant? }`. The dragon is rolled when the egg drops |
| `nests` | `[i] = { eggUid, startedAt, readyAt }` or `false` |
| `gear` | `[uid] = { id, slot, rarity, level, bonuses }` (the gear milestone) |
| `counters` | `essence`, `starterUid`, `starterChosen`, tutorial flags |
| `monetization` | Owned and created by `src/server/Monetization`. Saved whole, and logic never edits it |

## Player attributes the HUD can read

`Level`, `XP`, `XPNeeded`, `Gold`, `World`, `Wave`, `BestWave` (best inside the current world), `WorldsOpened`, `DataLoaded`. `Gems` and `StarDust` are set by monetization. `SaveFailing` is true after two failed saves in a row and false again after the next good one (the controller shows a toast both times). `FriendsHere` (Roblox friends in this server) and `FriendBoost` (0 to 0.3) come from `src/server/Social/FriendsService.luau`: +10% damage per friend here, at most +30% (`CombatConfig.FriendsBoost`). It applies at once, also mid-fight. `Controllers/Collection` patches it into `social.friendsBoost`.

## Dragons and eggs (`src/server/Dragons/Roster.luau`)

### Requests: RemoteFunction `ReplicatedStorage.CollectionRequest`

`InvokeServer(action, payload)` returns `{ ok = true, ... }` or `{ ok = false, error }`. Calls less than 0.2 s apart return `TooFast`.

| Action | Payload | Gives back |
|---|---|---|
| `GetState` | none | `state` (below), or `Loading` until the save holds its starter (ask again) |
| `ChooseStarter` | `{ dragonId = "Ember" \| "Frostnip" \| "Sproutwing" }` | ok, or `NotAllowed` |
| `SetTeam` | `{ team = { uid, ... } }`, 1 to 4 owned dragons, front to back | ok, or `BadTeam` |
| `Travel` | `{ world }`, any world up to `worldsOpened` | ok, or `Locked`. The squad starts that world at wave 1, and the fight restarts at once (`WaveRestart`) |
| `SwapSquad` | `{ outUid, inUid }` | ok, or `BadRequest`, `NotOwned`, `BadTeam`. `inUid` takes `outUid`'s place in the squad (same position); if both are in the squad they swap places. `Hud.actions.swapTeam(outUid, inUid)` |
| `PlaceEgg` | `{ eggUid }`, or `{}` for the egg that hatches soonest (BUG-046) | ok, or `NoFreeNest`, `AlreadyInNest`, `NotOwned` |
| `MergeDragon` | `{ dragonUid }` | ok, or `NotOwned`, `NotEnoughCopies`, `MaxMerge`. One tier up: 5 copies Golden, 25 Diamond, 125 Rainbow (`CombatConfig.MergeTiers`). `copyLimit` is the most copies a dragon can reach now (nil = no limit): the client hides merges past it. Copies are counted, never used up; level, stars, gear and squad place stay. Pushes `("DragonMerged", { uid, dragonId, tier })`. Each dragon in the state has `tier` (0 to 3) and `copies` |
| `LevelDragon` | `{ dragonUid }` | ok, or `NotOwned`, `NeedsStars` (at its star cap), `AtPlayerLevel`, `NotEnoughGold`. One level for Gold |
| `LevelAll` | none | `{ ok, levels }`, or `AtPlayerLevel`, `NotEnoughGold`. Squad only, cheapest level first, as far as the Gold goes |
| `SetAmbient` | `{ on = true \| false }` | ok, or `BadRequest`. Saves the moving-worlds choice in `settings.ambient` |

**Starter.** A new player gets Ember the moment their save loads, so the first fight can start. While `state.canChooseStarter` is true (world 1, best wave 3 or lower, no choice made yet), `ChooseStarter` turns that dragon into the chosen starter once, and the current wave restarts with it (`CombatEvent` `WaveRestart`). The starter screen should open when `canChooseStarter` is true.

The squad changes take effect at the next wave.

### Pushes: RemoteEvent `ReplicatedStorage.CollectionEvent` (server to client)

| Kind | Data |
|---|---|
| `State` | The whole state (below). Sent on join and after every change |
| `EggDropped` | `{ uid, rarity, source }` (`Wave`, `Boss`, `Tutorial`) |
| `EggHatched` | `{ eggUid, dragonUid, dragonId, rarity, outcome = "new" \| "star" \| "copy", stars, copies, tier, replaced? }` |
| `SquadChanged` | `{ added, replaced, text }`: the tutorial Mythic took a squad place (`text` like "Pyrecrest took Cinderpup's place in your squad"; the controller shows it as a toast) |
| `DragonsGranted` | `{ source, results = { { uid, dragonId, outcome } } }` (summons, products) |

### State

```lua
{
	now = os.time(), -- the server clock (nests use it)
	dragons = { [uid] = { id, rarity, stars, level, levelCost, maxLevel, stage, gear = { [slot] = gearUid } } }, -- id is the key in Config/Dragons and SpriteSheets
	levelCap = 12, -- the player level: no dragon passes it
	levelAll = { levels = 6, gold = 950 }, -- what one Level-all tap buys for the squad now; { levels = 0, gold = 0 } = nothing to buy (never nil, BUG-039)
	team = { uid, ... }, -- front to back
	eggs = { [uid] = { rarity, source, gotAt } }, -- the dragon inside stays secret
	nests = { { eggUid, startedAt, readyAt } or { empty = true }, ... }, -- one per unlocked nest
	essence = 0,
	canChooseStarter = true,
	settings = { ambient = nil }, -- moving worlds: true, false, or nil when the player never chose
	world = 1, worldsOpened = 1, wave = 1, bestByWorld = { ["1"] = 7 },
}
```

- **Nests.** 1 to start, plus 1 at wave 30, 1 at world 3, plus the pass bonus (4 at most). Free players tap a waiting egg to put it in a free nest (`PlaceEgg`). With the Auto-Hatch pass (`passEffect autoHatch`), waiting eggs go in by themselves, oldest first. The instant tutorial Mythic always goes in by itself. They hatch when `readyAt` passes, also while the player is offline. Hatch times are `Dragons.Rarity[rarity].hatchSeconds`.
- **Duplicates.** A duplicate adds a star, up to 5. After that it turns into Essence.
- **Dragon levels (design doc 4.4).** The squad's XP level is the player level; it only raises the cap. Each dragon has its own `level`, bought with Gold: `CombatConfig.dragonLevelCost(level)` = `ceil(levelCost(Enemy.baseGold x DragonLevels.goldShare, level) / 4)`, with `goldShare = 0.4`. A dragon stops at the lower of the player level and its cap `dragonMaxLevel(stars, rarity)`: a base by rarity (Common and Uncommon 150, Rare 200, Epic 250, Legendary 300, Mythic 350, Secret 400) + 50 a star. New dragons start at level 1; dragons in saves from before start at the player level. Evolution stages follow the dragon's own level. The server checks the cost and both caps. After a purchase the fight refreshes the squad's stats at once and sends `CombatEvent` `DragonLevel { changes = { { uid, from, to } }, team }`, plus `Evolved { uid, stage, size, level }` when a stage changes.
- **Eggs** are stored up to 40. Past that, drops are skipped.
- **Tutorial step `LevelUp`** (`Tap TEAM and level up your dragons with Gold!`) sits between `FirstGear` and `MiniBoss`. It opens as soon as a first level is affordable, even if earlier steps are still open, and closes on any `LevelDragon` or `LevelAll`. It is skipped for anyone who already bought a level. Old saves move over (`counters.tutorialVersion = 2`): finished players stay finished, and anyone before the wave 10 gift who never bought a level lands on it.
- **The tutorial Mythic** starts at the player's level and joins the squad: in a free spot, or in place of the weakest member (lowest power). The only Guardian or the only Mystic is never replaced.
- **First levels:** XP for levels 1 to 3 is `CombatConfig.EarlyXp` (0.23, 0.3, 0.5) of the curve, and levels 4 to 9 cost a bit more, so the total to level 10 is unchanged. Level 2 comes at about wave 5, so the first Gold level opens there. The `LevelUp` hint names the blocker: Gold, or the player level.
- **Tutorial, version 3 (playtest 2026-12-22):** every step stays until it is really done; `counters.tutorialDone` records them. Order: Starter, Fight, FirstEgg, LevelUp, FirstGear, MiniBoss, NestThief. A step whose gift hasn't come yet (egg, saddle), or LevelUp before a level is affordable, waits, and the next open step shows instead; `tutorial.step` is 0 while nothing is open. LevelUp comes before FirstGear, and FirstGear shows again after it. The Fight step is closed only by a tapped ultimate (or after wave 6): while Starter or Fight is open, auto does not fire ultimates. Gift scenes (`Gift`) are sent at least 4 s apart. Old saves keep every step before their old place as done, except LevelUp unless the tutorial was finished or the wave 10 gift was had.
- **Tutorial eggs:** a Common egg after wave 5. Beating the wave 15 tutorial boss gives the world 1 Mythic as an instant hatch, once.
- **Egg skips** go through monetization (`QuoteHatchSkip` / `SkipHatch`). `egg uid` is the same id.

### What reaches the HUD (`src/client/Controllers/Collection.client.luau`)

This controller turns every `State` push into `Hud.patch` parts with the shapes in `src/client/UI/Types.luau`:

- `dragons`: every owned dragon as `Types.Dragon`. `art` is the dragon id. `level` is the dragon's own level, and HP and power come from it and the stars. `levelCost` is the Gold for the next level, `maxLevel` the cap from rarity and stars (the screen also compares with `player.level`).
- `levelAll`: `{ levels, gold }` for the Level-all button; `levels = 0` means nothing to buy.
- `team`: the squad uids, front to back. `teamSize = 4`.
- `eggs`: eggs waiting for a nest. `nests`: 4 entries, either locked (`unlockText`), empty, or holding an egg. `readyAt` is already converted to `workspace:GetServerTimeNow()` time.

It also fills these actions:
- `Hud.actions.toggleTeam(uid)` adds a dragon to the squad, or takes one out (the squad keeps at least 1).
- `Hud.actions.chooseStarter(dragonId)` is the starter screen's button. The patch also has `needsStarter` (true while the pick is open).
- `Hud.actions.placeEgg(eggUid)` puts a waiting egg into a free nest.
- `Hud.actions.levelDragon(uid)` and `Hud.actions.levelAll()` buy dragon levels with Gold.
- `Hud.actions.setAmbient(on)` switches moving worlds at once (`Background.setAmbient`) and saves it. On join the saved choice is applied; nil keeps the default.

Hatches open `Hud.app().showHatch(...)`. The battle view's skill banner calls `Hud.app().showSkill(name, by, target, color, art, element)` with the real dragon, so `Hud.showSkillBanner(index)` and `CombatConfig.Team` are no longer needed for it.

## Gear (`src/server/Gear/GearService.luau`, numbers in `src/shared/Config/Gear.luau`)

`Config/Gear.luau` is a first version written by Logic so gear can run. The Dragon design area owns it from now on: retune freely, keep the shape.

- **Slots.** A dragon uses the first N slots of `Gear.SlotOrder` (Saddle, Armor, Helm, Claws, Tail, Wings, Charm), where N is `Dragons.Rarity[rarity].gearSlots`.
- **Stats** are percentages: Health, Power, Defense (cut from hits, max 60%), AttackSpeed, CritChance, CritDamage, Energy (gain), GoldFind and GearFind (summed over the squad). Main stats come from the slot x the rarity multiplier x (1 + 8% per level). Bonuses roll at drop and grow 25% at +5, +10 and +15.
- **Attunement:** gear rarer than its dragon works at 60%, and gear of the same rarity gets +10%.
- **Drops:** `Waves.GEAR_CHANCE` per mob kill (raised by gear find), and bosses use `Waves.BossDrops` (`gear`, `gearMin`, `mythicGearChance`). `EnemyDied.drops` lists `{ kind = "gear", rarity }`. The bag holds 150 pieces.
- **Upgrade** costs Gold and Gear Essence, up to +15. **Salvage** gives Gear Essence. **Fuse** turns 3 pieces of the same slot and rarity into 1 of the next rarity, same slot.

Requests (`CollectionRequest`):

| Action | Payload | Errors |
|---|---|---|
| `EquipGear` | `{ dragonUid, gearUid }` | `SlotLocked`, `NotOwned` |
| `UnequipGear` | `{ gearUid }` | `NotWorn` |
| `UpgradeGear` | `{ gearUid }` | `NotEnoughGold`, `NotEnoughEssence`, `MaxLevel` |
| `SalvageGear` | `{ gearUid }` | `NotOwned` |
| `FuseGear` | `{ gearUids = { a, b, c } }` | `Mismatch`, `MaxRarity`, `Full` |

`State` adds `gear = { [uid] = { slot, rarity, level, maxLevel, charm?, main = { [stat] = value }, bonuses = { { stat, value } }, stats, wornBy, upgradeGold, upgradeEssence, salvage } }` and `gearEssence`. Pushes: `GearDropped { uid, slot, rarity, source }`.

`Controllers/Collection` patches `gear` as `Types.Gear`: `stat` and `bonuses` are ready text, like "+12% HEALTH". `player.essence` is the Gear Essence. It also fills `equipGear`, `unequipGear`, `upgradeGear` and `salvageGear`. It also fills `fuseGear(uids)` and `travel(worldId)`, and adds `upgradeEssence`, `ability` and `abilityText` to each gear card.

**Gear abilities** (`Gear.Abilities`, design doc 5.4). They work only when the gear isn't rarer than its dragon. From Epic, each slot has a passive: a stat, `BossDamage` or `BossGuard`. From Legendary, each slot also has a timed attack: `Single`, `AOE` (with `hits` and `energy`) or `Shield`. Mythic is x1.5 and Secret x2.2. Attack timers keep running across waves. A gear attack sends `CombatEvent` `GearSkill { dragon, name, target, slot, rarity, hits, shields?, energy? }`, and the battle view plays it like an ultimate. In `State`, each gear piece adds `passive`, `active` and `abilityLocked`.

## Pets (`src/server/Pets/PetService.luau`, numbers in `Config/Pets.luau`, owned by Maps)

- Save: `pets = { [petId] = { count, golden } }` and `petTeam = { petId, ... }`.
- **Pet eggs** cost `Pets.eggCost` (`EGG_COST_KILLS` normal kills at the best wave) in Gold, and are rolled on the server with `Pets.roll`. The Pet Nest opens with the first slot (wave 20). A new pet takes a free slot by itself.
- **Slots:** `Pets.slots(bestWave)`. Each pet can be equipped once. **Merge:** 5 of one pet turn it golden (x1.5 buff).
- **Buffs** (`Pets.teamBuffs`): Power and AttackSpeed apply to all squad dragons. Gold applies to kill, wave and offline gold. EggFind applies to the egg chance per kill.

Requests (`CollectionRequest`):

| Action | Payload | Gives back |
|---|---|---|
| `BuyPetEgg` | none | `pet = { petId, name, rarity, isNew, count }`, or `Locked` or `NotEnoughGold` |
| `TogglePet` | `{ petId }` | ok, or `SlotsFull` or `NotOwned` |
| `MergePet` | `{ petId }` | ok, or `NotEnough` or `AlreadyGolden` |

`State` adds `pets = { pets = { [petId] = { count, golden, equipped } }, petTeam, petSlots, petEggCost }`. Push: `PetHatched`.

`Controllers/Collection` patches `pets` (`uid` is the pet id, `buff` comes from `Pets.buffText`, and `icon` is an atlas name until `Pets.SHEET` is filled in), plus `petSlots`, `petEgg = { cost, odds = Pets.odds() }` and `petMerge`. It fills `buyPetEgg`, `togglePet` and `mergePet`.
## Bosses: secret bosses and Boss Rush (`CombatService`, `Roster`)

- **Secret boss:** after any normal wave of 40 or more, `Waves.SECRET_CHANCE` % that the world's secret boss (`Bosses.forWorld(world, "Secret")`) comes next. A Secret Key (`data.counters.secretKeys`, from daily quests later) calls it at once: `CombatEvent` `UseSecretKey(bossId)`, for an opened world. Losing costs nothing.
- **Fragments:** a win drops `Waves.BossDrops.Secret.fragments` of the Secret dragon with the boss's name, kept in `data.counters.fragments`. 100 (`CombatConfig.FRAGMENTS_TO_HATCH`) hatch it with `CollectionRequest` `HatchFragments { dragonId }`, as an instant egg.
- **Boss Rush:** `CombatEvent` `StartBossRush`. One ticket per UTC day (`CombatConfig.BossRush.ticketsPerDay`). It fights the world bosses already beaten, in `Bosses.RushOrder`, each at its own world's wave 50, back to back. It ends at the first loss or after the last boss. The normal waves carry on afterwards. The best run is `data.counters.rushBest`.
- **Events:** `WaveStart` carries `mode = "rush" | "secret"`, `rushStage` and `rushTotal`. Other events: `SecretBossAppears { bossId, name }`, `SecretBossBeaten`, `SecretBossEscaped { keyReturned? }` (a lost Secret Key fight gives the key back, BUG-053), `RushEnd { beaten, total, best, rewards = { gold, drops } }`. `EnemyDied.drops` can hold `{ kind = "fragments", dragonId, count }`. Push: `Fragments { dragonId, have, need }`.
- `State` adds `rush = { tickets, nextTicketAt?, lineup, best }` and `secret = { keys, fragments, needed }`.
- **HUD** (`Controllers/Collection`): patches `rush` (with `stage` during a run, and `nextTicketAt` on the UI clock) and `secret`. It fills `startRush`, `useSecretKey` and `hatchFragments`, and calls `Hud.app().showRush(beaten, total, rewards)` on `RushEnd`.
## Codex (`src/server/Codex/CodexService.luau`, numbers in `Config/Codex.luau`)

- **What counts.** Every dragon of a world once it was ever owned. Of the three starters only the one the player chose counts, in world 1 (`Codex.dragonsOf(world, starterId)`), and every gear piece of the world's set: one per slot, any rarity (`"<set>:<slot>"`), once ever owned. Nothing is lost by salvaging, fusing or anything else. Save: `data.codex = { dragons, gear, claimed }`.
- **Rewards per world**, claimed by the player once each:
  - half the dragons: 20 Gems
  - all the dragons: 100 Gems and an Epic egg
  - half the gear: 20 Gems
  - all the gear: 100 Gems and a Legendary piece of that world's set

  Gems are earned Gems.
- **Request:** `ClaimCodex { world, kind = "dragons" | "gear", tier = "half" | "full" }` gives back ok, or `NotDone`, `AlreadyClaimed`, `EggsFull`, `Full` (gear bag), `BadRequest`.
- **State:** `codex = { worlds = { [w] = { dragons = { have, total, owned = { id } }, gear = { have, total, owned = { "set:slot" } }, rewards = { { kind, tier, need, reward = { gems, egg?, gear? }, ready, claimed } } } } }`. The full lists come from `Codex.dragonsOf(w)` and `Codex.gearOf(w)`, and the drop odds from `Waves`.
- **HUD:** patched as `codex`. `Hud.actions.claimCodex(world, kind, tier)`.

## Server world boss (`src/server/WorldBoss/WorldBossService.luau`, `CombatService`, numbers in `Config/WorldBoss.luau`)

- **Clock.** The boss comes every 2 hours (UTC, so every server agrees) and stays 45 minutes. `WorldBoss.window(t)` gives `id, startsAt, endsAt, here, nextAt`. The world bosses take turns (`Bosses.RushOrder`).
- **Fight.** One fight per player per visit, started with `CombatEvent` `StartWorldBoss` (`Hud.actions.startWorldBoss()`). The visit is marked used when the fight starts, so a rejoin gives no second try. The boss has `HP_MULTIPLIER` (12) times a normal world boss's health at the player's best wave, so every player can reach every rank. It deals `DAMAGE_SCALE` (0.25) of its normal damage, so most fights last the full minute. The fight lasts at most `FIGHT_SECONDS` (60 s of game time from the boss's arrival), or until the squad faints or the boss falls. Then the normal waves carry on. Travel is refused during it.
- **Ranks** by the share of its health taken off: Bronze (any damage) 5 Gems + Uncommon gear, Silver 5% 10 Gems + Rare gear, Gold 12% 15 Gems + Epic gear, Diamond 25% 20 Gems + Epic gear + Rare egg, Mythic 50% 25 Gems + Legendary gear + Epic egg. These full rewards are for the first `FULL_REWARDS_PER_DAY` (2) fights of a UTC day, counted in the save (`counters.wbDay`, `counters.wbFull`). Later fights that day give no Gems and no egg, only 1 Uncommon gear piece (`LATE_REWARD`), and still count for the boards. Gems are earned Gems through monetization. Paid once, at the end of the fight. `counters.wbBestDamage` keeps the best damage for the leaderboard.
- **Events:** `WaveStart` has `mode = "worldBoss"` and `fightSeconds` (real seconds at the current speed). `WorldBossEnd { bossId, damage, share, rank, rewards = { gems, gear, egg, gearEssence, eggGold }, full, rewardsLeft, rewardsPerDay }` (`gearEssence` and `eggGold`: the reward found a full bag with nothing spare weaker, so it was paid out; see Full bags). `WorldBossRefused { error = "NotHere" | "AlreadyFought" }`. Full bags never block the fight. On `CollectionEvent`: `WorldBossBoard { board }` after anyone in the server fights, and `WorldBoss { here, endsAt, nextAt, bossId }` when the boss comes or goes (a `State` push follows).
- **State:** `worldBoss = { here, startsAt, endsAt, nextAt, bossId, canFight, fought, lastRank, lastDamage, rewardsLeft, rewardsPerDay, board = { { name, damage, rank } } }` (server clock). The HUD patch `worldBoss` has `endsAt` and `nextAt` on the UI clock, for "World boss is here, 42:31 left" and the countdown to the next one.
- **Screens:** `Hud.app().showWorldBoss({ rank, damage, share, bossId, rewards = { { icon, text } } })` is called after the fight if the GUI has it; otherwise a toast. The battle view switches to the `WorldBoss` arena on every `WaveStart` through `Arenas.forFight`.

## Full bags (`Roster.giveEgg`, `GearService.give`, numbers in `Config/Gear.luau` `Gear.FullBag` and `Config/Waves.luau` `Waves.FullEggBag`)

- **Finds** (wave, boss and World Boss drops, plus world-clear eggs) make room in a full bag (150 gear or 40 eggs). For gear, the weakest spare piece becomes Gear Essence at its salvage value. Strength is rarity first, then level. If the find is no stronger, the find itself becomes Essence. For eggs, the lowest-rarity spare egg is paid out as `goldSeconds` of 1x online Gold at the best wave. If the find is no rarer, the find itself is paid out. `GearService.give` returns `(uid?, essence?)` and `Roster.giveEgg` returns `(uid?, gold?)`.
- **Spare** means: gear that isn't worn and comes from a drop (`spare` sources), or an egg that is in no nest, comes from a drop, and isn't fixed or instant. Gifts, fused gear, rewards and fixed eggs are never touched.
- **Rewards** (quests, season, Codex) call `Roster.makeEggRoom(player, rarity)` or `GearService.makeRoom(player, rarity)`. These pay out a spare item that is no better than the reward. Otherwise the reward waits (`EggsFull`, `Full`).
- **Notice:** a `CollectionEvent` `BagFull { bag = "gear" | "eggs" }` is sent once per bag per server visit, and CombatView toasts it. `State` has `eggsFull` and `gearFull`, which drive the red FULL on the Eggs and Gear windows.

## Leaderboards (`src/server/Social/LeaderboardService.luau`)

- **Boards:** `Wave1` to `Wave8` (the best wave in each world, from `bestByWorld`) and `WorldBoss` (the best damage in one world boss fight, `counters.wbBestDamage`). There is one OrderedDataStore each (`LB_v1_<board>`, plus `Studio_` in Studio), keyed by user id.
- **Writes** are batched: once a minute, when leaving and at shutdown, only when a score went up, and only while there is write budget. A failed write is tried again at the next flush. Scores stop at 2^53, because ordered stores refuse 2^63 and more (BUG-040). The WorldBoss board stores `floor(log10(1 + damage) x 1e13)` instead (BUG-057) and turns it back into damage for `entries[].value`, so late-game damage keeps its order and its number.
- **Reads:** the top 50, cached and re-read every 2 minutes, only for boards asked for in the last 10 minutes.
- **Request:** `GetLeaderboard { board }` gives back `{ ok, leaderboard = { board, entries = { { rank, userId, name, value } }, mine = { value, rank? }, enabled } }`, or `BadRequest`. `enabled = false` means ordered stores are off (for example in tests).
- **HUD:** `Hud.actions.loadLeaderboard(board)` asks and patches `leaderboard`.
- `WaveStart` also carries `lineupName` (`Waves.lineupName`, for example "Dewblob Parade") on normal waves.
## Daily login and daily quests (`src/server/Daily/DailyService.luau`, numbers in `Config/Daily.luau`)

`Config/Daily.luau` is a first version by Logic, aimed at the free-player gem targets in `docs/design/monetization/plan.md`. Days change at 00:00 UTC on the server clock.

- **Login calendar:** 7 days, then it repeats. Day 7 gives an Epic egg and 60 Gems. A missed day never resets it: the next claim is simply the next day. `ClaimLogin` pays once per UTC day.
- **Daily quests:** 3 a day from `Daily.QuestPool`: defeat enemies, clear waves, use ultimates, hatch eggs, beat bosses. They are rolled per player and day, and the goals grow a little with the best wave. Progress is counted on the server. `ClaimQuest { questId }` pays each finished quest once. `ClaimDailyBonus` pays `Daily.AllDoneReward` (30 Gems and a **Secret Key**) once every quest is claimed.
- **Safe claims:** each claim is recorded in the save before it pays, in the same server step, so double taps and rejoining can't pay twice. Gems go through `MonetizationService.addEarnedGems` (earned gems), eggs through `Roster.giveEgg`, and gold is minutes of 1x online gold at the best wave.
- **Save:** `login = { lastDay, claims }` and `daily = { day, quests = { { id, goal, progress, claimed } }, allClaimed }`.
- `State` adds `daily = { resetsAt, login = { canClaim, day, claimedToday, calendar }, quests = { { id, text, goal, progress, done, claimed, reward } }, allDone = { reward, claimed } }`.
- **Weekly quests:** 3 a week from `Daily.WeeklyPool`, with the same kinds and bigger goals. Weeks start Monday 00:00 UTC. They are rolled per player and week, and counted from the same events. `ClaimWeeklyQuest { questId }` pays each once (15 to 20 Gems with Gold minutes, or a Rare egg). `ClaimWeeklyBonus` pays `Daily.WeeklyAllDoneReward` (50 Gems, an Epic egg and a Secret Key) once all three are claimed. Save: `weekly = { week, quests, allClaimed }`. State: `daily.weekly = { resetsAt, quests, allDone }`, with the same shapes as the daily ones. `state.eggsFull` (and the HUD's `eggsFull`) is true while the egg bag has no room, so egg rewards would be refused with `EggsFull`.
- **Progress pushes:** quest progress goes out as `CollectionEvent` `Daily { now, daily }` (at most every 10 s, and when a quest finishes) instead of the whole State; the controller patches only `daily`.
- **HUD:** `Controllers/Collection` patches `daily` (with `resetsAt` on the UI clock) and fills `claimLogin`, `claimQuest(questId)` `claimDailyBonus`, `claimWeeklyQuest(questId)` and `claimWeeklyBonus`. The GUI chat's field names can replace this shape.
## Skills, roles and enemy effects (`CombatService`, numbers in `CombatConfig`)

- **Normal skills** (design doc 4.5): every dragon fires one on a cooldown, with a short banner. A dragon's own `special` in `Config/Dragons` wins, otherwise `CombatConfig.RoleSkills[role]` applies:
  - Striker: Piercing Bite, single target x2.5 every 6 s
  - Breath: Sweeping Breath, every enemy x1.2 every 7 s
  - Guardian: Stand Guard, taunts for 5 s and shields itself for 10% of its max HP, every 9 s
  - Mystic: Mending Song, heals the weakest ally for 15% of its max HP, every 8 s, only when someone is hurt

  Skills start `SKILL_FIRST_DELAY` seconds into a wave. Event: `Skill { dragon, name, target, hits, heals?, shields?, taunt? }`.
- **Roles** (`CombatConfig.RoleTraits`): Breath basic attacks splash every other enemy for 35% (`Hit` with `splash = true`). Guardians take 15% less damage. While a Guardian taunts, every single-target enemy attack hits it.
- **Elements both ways:** enemy hits use `Dragons.elementMultiplier(enemyElement, dragonElement)`.
- **Effects** from mob `effect` (`Enemies.luau`) and boss skill `effect`, matching the enemies chat's rules:
  - **Slow:** attack interval / (1 - amount).
  - **Weaken:** damage dealt x (1 - amount), ultimates and skills included.
  - **Stun:** no attacks, skills or ultimates.
  - **Burn:** amount x the hit's damage, spread over `seconds` in `BURN_TICK` ticks. Ticks give no energy and arrive as `DragonHit` with `burn = true`.
  - The same kind never stacks: the newest hit refreshes the time, and the stronger amount stays.
  - Effects end with the wave, and a hit fully blocked by a shield applies nothing.
  - After a stun ends, the dragon is immune to stuns for `STUN_IMMUNE_SECONDS` (3).
  - Slow and Weaken are capped at `EFFECT_MAX_AMOUNT`.
  - Event: `Effect { dragon, kind, seconds }`.
- **Boss skills:** optional `start` (seconds after arriving before the first use) and `windUp` (sends `BossWarn { id, name, target, seconds }`, then the skill lands). Without them, behaviour is unchanged.
## Squad formation (`src/shared/SquadLayout.luau`)

- The battle view places the squad with `SquadLayout.layout`: tanks in front (right), damage dealers behind, healers at the back; each post further left stands a little nearer (feet 0.02 lower), so the dragon drawn on top is always the nearer one; small dragons on the ground stand nearest of all; dragons with `SpriteSheets.flies` hover above their row (back-row fliers higher still) with a shadow. The dragon further left is drawn on top and keeps a head's width clear of its neighbour's `bust` point, so no head is covered. Small dragons (under 0.8 of the squad's tallest) are drawn in front of the big ones, which then keep clear of the small one's body and their own heads stay clear of it. The front dragon stays left of x = 0.46 and the squad right of the menu column. Spare room spreads them out; otherwise all four shrink in quarter steps, never below 0.75x, and then the gaps close up evenly.
- A dragon for which `Hud.app().isSurprise(id)` is true (the Mythic gift before its hatch scene) is not drawn and takes no place; it joins at the first `WaveStart` after the scene (GUI item 31).
- Effects, heal rings and pop-up numbers use each dragon's real spot (the squad member's `x`, `y` and `height`).
- `tests/specs/formation.luau` checks the four biggest dragons of every world on phone and PC sizes.
## After a loss: the retry note

- When the whole squad faints, it drops back one wave and replays it until the next player level, then tries again. `TeamDown` now has `{ wave, lostWave, retryAtLevel }`.
- While that lasts, `Controls.retry = { wave, atLevel, boss }` (the lost wave, the level it tries again at, and whether that wave is a boss). It is nil again once the squad moves on, buys a dragon level, travels or picks a starter. The battle view patches it into the HUD as `retry = { wave, level, boss }`, and `false` when it is over (GUI item 29).
- "Try now": `CombatEvent` `RetryNow` (`Hud.actions.retryWave()`, also `retryNow()`) goes back to the lost wave at once. Ignored during special fights.

## Beating a world boss

- The first clear of a world pays `CombatConfig.WorldClear.gems[world]` earned Gems, once (`counters.worldRewards`, recorded in the same step). Worlds 1 to 8 pay 100, 100, 100, 100, 150, 150, 200, 300 (balance chat). The last world (8) has no next world: its boss pays once too, the squad stays in World 8, and the events say `finalWorld = true` with no `nextWorld`. Saves that beat a world before this change get nothing for it. The next world's first wave waits `pauseSeconds` (6 s), so its banner and the victory scene never cover a fight.
- `CombatEvent` `WorldCleared { cleared, nextWorld?, finalWorld?, bossId, rewards = { gems?, egg? }, pauseSeconds }` (real seconds). The battle view calls `Hud.app().showWorldCleared(data)` if the GUI has it, otherwise a toast. `WaveCleared` also carries `worldCleared` and, when beating the boss paid something, `rewards = { gems, egg }` (GUI item 30).
- No wave egg drops in World 1 before the "Your first egg" gift. Boss eggs still drop.
- On phones (screens under 500 points tall) enemies stand 0.055 apart instead of 0.065, so the right-hand menus don't cover the last one.

## Moving dragons: drawn frames (`src/shared/SpriteAnim.luau`)

- Uses the dragon chat's layout (handoffs/dragons.md, PR 155): `frames = { idle = { cells }, walk = { cells } }` and `fps` (default 8) in a SpriteSheets entry. A frame's `ImageRectOffset` is `(offset or 0) + cell * size`; cell (0, 0) is the still picture, so portraits and `bust` keep working. A sheet without `frames` looks exactly as before.
- The battle view plays all squad dragons from one shared Heartbeat loop. `idle` loops all the time (wing beats, breathing); `walk` plays only while the squad walks between waves, and fliers without a walk row keep their idle loop. Each dragon starts at a different point of its loop (`SpriteAnim.phaseOf`). Body and flash always show the same frame; the aura stays a still. Pause stops the frames; 2x and 3x don't speed them up. The 2 px breathing bob stays on top.
- `tests/specs/anim.luau` checks the frame maths with a made-up 4 x 2 sheet, and that every real sheet's frames fit in a 1024 px image.

## VIP pass perks

- **Offline:** `DataService.setOfflinePerks` (wired in Main) reads `passEffect(player, "offlineCapHours", 8)` and `passEffect(player, "goldMultiplier", 1)` after `waitForPasses` (at most 10 s), before the load's UpdateAsync, which never waits. VIP: 10 hours instead of 8, and offline Gold x1.1.
- **Fights:** enemy Gold and the wave bonus are multiplied by `goldMultiplier`, read again at every wave start (a pass bought mid-session counts from the next wave).
- **Chat tag:** `src/client/Controllers/ChatTags.client.luau` puts a gold `[VIP]` before the name of players whose `Pass_VIP` attribute is true (TextChatService).
- `tests/specs/vip.luau`: VIP offline Gold is 1.375x and XP 1.25x a plain player's after 12 hours; 1.1x Gold after 4 hours; wave bonus 1.1x.

## Combat events (`ReplicatedStorage.CombatEvent`, server to client)

| Kind | Data |
|---|---|
| `WaveStart` | `{ world, wave, boss, bossTier?, enemies = { { id, kind, name, title?, tier?, role?, element, sprite, flying, maxHp, spawnIn, walkTime } }, team = { { uid, id, hp, maxHp, energy, shield } } }` |
| `Hit` | `{ dragon (slot), id, damage, crit, element (1.25 strong / 0.85 weak / 1), hp, maxHp, energy }` |
| `Ultimate` | `{ dragon, name, target ("Single" \| "AOE" \| "Heal" \| "Shield"), hits = { {id, damage, crit, hp, maxHp, element} }, heals? = { [slot] = hp }, shields? = { [slot] = shield } }` |
| `DragonHit` | `{ dragon, id, damage, blocked (soaked by a shield), hp, maxHp, shield, energy }` |
| `BossSkill` | `{ id, name, target, hits = { { dragon, damage, blocked, hp, maxHp, shield, energy } } }` |
| `EnemyDied` | `{ id, gold, drops = { { kind = "egg", rarity } } }` |
| `WaveCleared` | `{ gold, nextWave, world, worldCleared? }` |
| `TeamDown` | `{ wave }`. After a loss, the squad farms the last cleared wave until its next level-up, then tries again |
| `LevelUp` | `{ level, team }` |
| `Controls` | `{ speed, auto, paused }` |
| `OfflineEarnings` | `{ gold, seconds }` |

Client to server: `Ready`, `SetSpeed(n)`, `SetAuto(bool)`, `SetPaused(bool)`, `Ultimate(slot)`. These are type-checked and rate-limited.

## Monetization hook (`src/server/Main.server.luau`)

`MonetizationService.start(deps)` is called once at boot with `getData`, `saveNow`, `getPool`, `grantDragons`, `getEgg` and `skipHatch` (from `Roster`). `Roster.setExtraNests` reads `passEffect(player, "extraNests", 0)`.

## Requests to other areas

- **GUI:**
  - `LiveState.squad` still builds prototype cards from `CombatConfig.Team` (the 3 starters) until the first `State` push arrives. It can go once the controller above is in.
  - Add the starter-pick screen (`canChooseStarter`).
- **Enemies:** mob and boss art can go in `SpriteSheets` under the `sprite` name (for example `mob_dewblob`). The battle view uses it as soon as it's there. Until then it draws placeholders by role.
- **Testing:** the combat specs need a full squad in `begin()`. A new player has only the starter. Logic posted the exact change to the coordinator.

## Shadows, haze and edges (2026-12-26, asked by Filip)

`src/client/Grounding.luau` lays a shadow under every fighter and draws a thin dark edge around it; `Background.luau` puts a light haze between the scenery and the fighters. All numbers are in `src/shared/Config/Depth.luau`; `strength = 0` turns a world's haze off. After adding or redrawing a dragon, mob or boss, run `python3 tools/build_sprite_feet.py` so its shadow sits under its feet. Merged dragons keep the edge of `MergeLook`.
