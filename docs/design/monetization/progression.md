# Pacing: waves, Gold, XP and levels

Fixes BUG-006 (world 1 flies by, then wave 50 takes 12 hours) and the same problem in every later world. For Logic to copy. The functions are in `progression-curve.luau`.

## What is wrong

- Enemy HP grows 12% per wave for 400 waves. A level gives 12% power, so a player needs about one level per wave.
- XP per kill grows by 1 per wave, but each level costs 30% more. Playing 10 times longer adds only about 9 levels.
- A level cap of 100 can't work either. Even with 100x from rarity, stars, gear and pets, the wall is around wave 140, in world 3.
- Tuning the two curves by hand won't hold. In a simple model, changing the level cost growth by 0.01 moved the endgame from day 77 to day 10 or day 1,033.

## The fix

Set how long each world should take, and work out the level cost from that. `WORLD_HOURS` is the main knob for pacing:

| World | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|
| Hours | 5 | 5 | 15 | 60 | 84 | 74 | 70 | 64 |

These are the 1x hours spent earning levels. An hour at 2x counts as 2, an hour offline as 0.25. The real time also depends on dragons, gear and pets, so check it with `player-sim`.

| Number | Before | Use |
|---|---|---|
| Enemy base HP / base damage | 45 / 6 | **90 / 12** |
| Enemy HP per wave | x1.12 | x1.12 |
| Enemy damage per wave | x1.08 | **x1.12** |
| Dragon HP per level | x1.10 | **x1.12** |
| Dragon Power per level | x1.12 | x1.12 |
| Gold per kill, per wave | x1.08 | x1.08 |
| XP per kill | 3 + wave | **10 x 1.08^(wave - 1)** |
| Cost of the next level | 20 x 1.3^(level - 1) | **`Curve.levelCost(10, level)`** |
| Level cap | 100 (design doc) | **50 per world opened, 400 at the end** |
| Offline earnings | full rate | **25% of the 1x rate, up to 8 h** |

## With dragons, gear and pets (December 22)

The first version of these numbers was tuned without gear, eggs or pets. With them in the game, a regular player cleared world 8 on **day 18 instead of day 77**. Three things caused it:

1. Good early dragons put a squad 13 to 20 waves ahead of its level, and the level cost didn't know that.
2. Eggs and gear dropped so often that fusing filled every slot with Mythic and Secret gear.
3. At 100 kills an egg, pets came at about 137 eggs a day, against the 23 a day they were designed for.

### Numbers to use

Final set, tuned again after skills, evolution stages, Gold levels, an easier start and the server world boss made squads stronger.

| Where | Number | Use |
|---|---|---|
| `CombatConfig.Curve` | `WORLD_HOURS` | **5, 5, 15, 60, 84, 74, 70, 64** |
| `CombatConfig.Curve` | `KILLS_PER_HOUR` | **2000** |
| `CombatConfig.Curve` | `OTHER_POWER_AT_END` | **50** |
| `CombatConfig.Curve` | `HEAD_START`, `HEAD_START_LEVELS` | **13, 40** |
| `CombatConfig` | `OFFLINE_WAVE_SECONDS`, at 25% | **12**, for Gold and XP |
| `CombatConfig.DragonLevels` | `goldShare` | **0.4** |
| `CombatConfig.DragonLevels` | Level cap with no stars | Common and Uncommon **150**, Rare **200**, Epic **250**, Legendary **300**, Mythic **350**, Secret **400**, and +50 a star |
| `Waves` | Egg chance per kill, worlds 1 to 8 | **1.5%, 1.5%, 0.8%, then 0.5%** |
| `Waves` | Gear chance per kill, worlds 1 to 8 | **3%, 2%, 0.8%, then 0.3%** |
| `Pets` | `EGG_COST_KILLS` | **700** |
| `Gear` | everything | **no change** |

The Codex must show the drop chance of the player's world.

**Dragon levels.** XP levels the player, and no dragon can pass the player's level. Gold levels each dragon: `ceil(levelCost(baseGold x goldShare, level) / 4)`. XP keeps the pace, and Gold gets a use besides pets. With a `goldShare` of 0.7 or more, new dragons stay about 30 levels behind and the game takes clearly longer.

**Why the cap depends on rarity.** With one cap of 150 for every dragon, players still finish on time by using 5-star dragons. But a new Mythic would stop at world 4, and a first Secret dragon would be about 210 levels behind at the endgame.

**Server world boss.** The first 2 fights a day (UTC) pay in full. Later fights that day give 1 Uncommon gear piece.

| Rank | Gems | Gear | Egg |
|---|---|---|---|
| Bronze | 5 | Uncommon | |
| Silver | 10 | Rare | |
| Gold | 15 | Epic | |
| Diamond | 20 | Epic | Rare |
| Mythic | 25 | Legendary | Epic |

**Free Gems** for a regular player: about 130 a day from quests, 26 from login gifts, 12 to 14 from the world boss and up to about 22 from the Codex. That is close to the 200 a day in `plan.md`.

### Day each world is cleared

`player-sim` plays the real server code like a person would: it hatches eggs, fields the best squad, levels dragons, equips, fuses and upgrades gear, buys pets, claims daily rewards and fights the world boss. It assumes 2x speed and one 8-hour offline payout a day.

| Player | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|
| Regular, target | 1 | 2 | 5 | 14 | 28 | 42 | 56 | 77 |
| Regular, random run 1 | 1 | 3 | 6 | 14 | 32 | 51 | 73 | 88 |
| Regular, random run 2 | 1 | 3 | 5 | 15 | 33 | 50 | 61 | 73 |
| Regular, random run 3 | 1 | 3 | 5 | 13 | 25 | 34 | 44 | 55 |
| Regular, random run 4 | 2 | 3 | 5 | 10 | 26 | 44 | 56 | 72 |
| Regular, spends all earned Gems on summons | 1 | 3 | 5 | 14 | 35 | 53 | 62 | 73 |
| Casual, target | 2 | 5 | 14 | 28 | 49 | 70 | 98 | 120 to 150 |
| Casual, random run 1 | 2 | 5 | 10 | 23 | 52 | 79 | 111 | 136 |
| Casual, random run 2 | 3 | 5 | 10 | 22 | 53 | 80 | 98 | 128 |
| Hardcore, target | 1 | 1 | 3 | 7 | 14 | 21 | 28 | 35 to 42 |
| Hardcore, random run 1 | 1 | 2 | 2 | 7 | 16 | 23 | 28 | 35 |
| Hardcore, random run 2 | 1 | 2 | 3 | 7 | 17 | 26 | 37 | 46 |

These runs are from December 23, with all eight worlds' dragons, the World 1 gear weights, the Codex, weekly quests, the world clear Gems, and the new secret boss and Boss Rush numbers. They need `Waves.SECRET_CHANCE = 0.1`.

- **Keep secret bosses rare.** At the old 0.5% a wave, a regular player beat 3 to 4 a day once they became beatable, hatched the first Secret dragon after as little as 11 days, and finished on day 44 to 67.
- **Boss Rush is not a farm.** A full win pays at most about 2 minutes of normal Gold and 4 minutes of XP, once a day.
- **Luck moves the result by about two weeks either way.** Run 3 was the fastest and got a Mythic dragon with a star early, which is probably why.
- An older run where 3 friends were always online (+30% damage) finished about 11 days sooner. It wasn't repeated with these numbers.
- **Accounts end up richer than design doc 17.3 says:** usually 1 Legendary with 5 stars, a Mythic or two, and Epics with 5 stars, with Legendary, Mythic and Epic gear at about +7 to +13. The timeline already includes that power.
- To make the whole game slower or faster, change `KILLS_PER_HOUR`: 10% more makes it about 10% longer. For one world, change its `WORLD_HOURS`.

### With merging (December 26)

Golden, Diamond and Rainbow dragons (5, 25 and 125 copies; x1.2, x1.45 and x1.8 HP and Power). Regular player, 1.5 hours a day, the free daily summon and all earned Gems spent at the Summon Altar, dragons of all 8 worlds in it. Day World 8 is cleared:

| Seed | 1 | 2 | 3 | 4 | Average |
|---|---|---|---|---|---|
| Without merging | 53 | 63 | 37 | 66 | 55 |
| With merging | 59 | 50 | 59 | 55 | 56 |

- **Merging makes no difference that four runs can show.** The gap is much smaller than the luck between runs.
- Both rows are faster than the 77 day target. That comes from the other changes in these runs: the bigger altar and a sim that picks its squad better (it now counts gear slots).
- First Golden: a Common or Rare on day 1 to 3, an Epic on day 3 to 5, a Legendary on day 10 to 28. First Diamond Epic: day 10 to 17. First Rainbow Rare: day 36 to 47, in three of the four runs.
- The first numbers tried (x1.25, x1.6, x2.2) made a Rainbow Rare look better than dragons with more gear slots. Keep a Rainbow below a dragon two rarities up.
- Compare with `MERGE=0 SUMMON=1 lune run docs/design/monetization/player-sim 1.5 120 1 <seed>`.

### Limits

- Robux purchases aren't in it. They make players faster. The Summon Altar is only in the run that names it.
- It is a simulation, not a play-test.

## First test: levels only

This test and the next one used the first version of the numbers (`WORLD_HOURS` 5, 5, 15, 45, 70, 70, 70, 105, no head start). I put them into a copy of the game and ran the real fight code with `tests/sim/progression`, one idle player at 1x:

| World boss beaten | Target | Simulated |
|---|---|---|
| World 1 | 5 h | 4.5 h |
| World 2 | 10 h | 10.5 h |
| World 3 | 25 h | 23.9 h |
| World 4 | 70 h | 64.1 h |
| World 5 | 140 h | 143.2 h |
| World 6 | 210 h | 223.7 h |
| World 7 | 280 h | 304.2 h |

Within about 10% everywhere. That run reached wave 400 within its 400 hours (target 385), but had not beaten the last boss. In world 1, the first four elite bosses fall after about 10, 37, 74 and 145 minutes. At 2x the times are roughly half.

Day each world is cleared, if the targets hold:

| Player | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | Design doc |
|---|---|---|---|---|---|---|---|---|---|
| Casual | 2 | 3 | 8 | 23 | 47 | 70 | 93 | 128 | 4 to 5 months |
| Regular | 1 | 2 | 5 | 14 | 28 | 42 | 56 | 77 | 10 to 12 weeks |
| Hardcore | 1 | 1 | 3 | 7 | 14 | 21 | 28 | 39 | 5 to 6 weeks |

This assumes 2x speed and one 8-hour offline payout a day. The 25% offline rate matters: at 100%, a casual player would finish only 1.2x later than a regular one, instead of 1.7x.

## Second test: real dragons

A second run used the real stats from `Dragons.luau`: the starter alone, then Cinderpup from wave 5, Bramblefang from wave 10 and the tutorial Mythic (Pyrecrest) from wave 15. It used the replay rule from "Also worth changing" and `KILLS_PER_HOUR = 2300`. Minutes at 1x until each boss is beaten:

| Squad | 10 | 20 | 30 | 40 | 50 | 100 | 150 |
|---|---|---|---|---|---|---|---|
| Ember first | 8 | 15 | 47 | 104 | 200 | 591 | 1,355 |
| Frostnip first | 5 | 17 | 48 | 113 | 202 | 588 | 1,296 |
| Sproutwing first | 41 | 46 | 92 | 185 | 329 | 884 | not in 30 h |
| Ember first, Clovertail instead of the Mythic | 8 | 23 | 50 | 90 | 167 | 428 | 995 |
| Target | | | | | 300 | 600 | 1,500 |

- **World 1 comes out about a third faster than its target, and that is fine.** The design doc wants a fast start, and a regular player still clears it on day 1 or 2. Worlds 2 and 3 are close to target with the tutorial Mythic. No other numbers need to change.
- **Without the replay rule**, keep 1650. World 1 then takes 201 minutes, world 2 takes until 613 and world 3 until 1,438 (Ember first).
- **Sproutwing is too weak alone.** Its first boss takes 41 minutes, against 5 to 8 for the other starters. Raising its `basePower` from 7 to 11 brings that to 16 minutes. The Dragon area decides.
- A squad with strong healing pushes further but kills more slowly, so it levels more slowly. That is why the Mythic squad isn't faster here.

Gear, more hatched dragons and stars aren't in this run, and it still used the old slimes and bats.

## Also worth changing

- **Fainting.** A stuck player faints about 100 times an hour, because the squad drops one wave and walks straight back. After a loss, replay the wave below until the next level-up, then try again. The game does this now, and the numbers above assume it.
- **Big numbers.** Gold reaches about 2 x 10^18 by world 8. Lua keeps about 16 digits, so that is fine to store, but the HUD needs K, M, B, T and further suffixes (BUG-009).
- **BUG-001.** Early levels give no power because of rounding. Keep decimals and round only the damage.
