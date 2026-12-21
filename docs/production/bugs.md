# Bugs

Written by the testing chat. Each open bug names the area that fixes it. Bugs with a test fail as "open" in `lune run tests/run` until they're fixed, and the run then says FIXED.

Severity: **S1** loses progress or stops the game, **S2** players notice, **S3** small.

## Open

| ID | Sev | Area | Bug | Test |
|---|---|---|---|---|
| BUG-005 | S1 | Logic | One error in one player's fight stops every fight on the server for good | yes |
| BUG-006 | S2 | Logic | World 1 is far too fast, then hits a wall | `tests/sim/progression` |
| BUG-002 | S2 | Logic | Dragons attack slower than their numbers say, and slower still at 2x | yes |
| BUG-003 | S2 | Logic | A lagging server slows the whole game and what players earn | yes |
| BUG-004 | S2 | Logic | Tapping two ultimates quickly only fires the first | yes |
| BUG-001 | S2 | Logic | Some level-ups give a dragon no power | yes |
| BUG-007 | S2 | GUI | Buttons and text are too small on a phone | no, seen in Studio |
| BUG-011 to 016 | S1/S2 | Logic | Six save bugs in PR 14, not in main yet (below) | yes |
| BUG-017 | S3 | Logic | Ember is about 1.6x the size of the other dragons on a phone | no, seen in Studio |
| BUG-008 | S3 | Logic | Pausing or changing speed mid-wave puts the picture out of step with the fight | no, found by reading |
| BUG-009 | S3 | GUI | Big numbers read badly: 999,999 shows as "1000.0K", a billion as "1000.0M" | no, found by reading |
| BUG-010 | S3 | Enemies, Logic, Maps, GUI | Type checker errors in `--!strict` files | `luau-lsp analyze` |

### BUG-001: some level-ups give a dragon no power
- **Where:** `CombatConfig.dragonStats`. `math.floor` eats the small early gains.
- **Seen:** Terra has 7 power at level 1 and still 7 at level 2. Low-power dragons are hit most, right when a new player gets their first level-ups.
- **Expected:** every level-up is worth something.
- **Suggested fix:** keep power as a decimal and round only the final damage, or raise all base power and enemy health by 10x.

### BUG-002: attack speed is wrong, and worse at 2x
- **Where:** `CombatService.step`. One step is `TICK * speed`, so 2x moves in 0.2 s jumps, and `nextAttack = now + interval` throws away the leftover each time.
- **Seen:** Gale should attack every 0.50 s. The test measures 0.55 at 1x and 0.60 at 2x, so 2x is not really twice as fast and changes who wins.
- **Suggested fix:** at 2x, run two 0.1 s steps. Use `nextAttack += interval`, so leftovers carry over.

### BUG-003: server lag slows the game
- **Where:** the loop at the end of `CombatService`. It adds a fixed 0.1 s however long `task.wait` really took.
- **Seen:** five minutes at 7 server frames a second earned 1,493 gold, against 2,599 at 60.
- **Suggested fix:** add up the time `task.wait` returns and run as many 0.1 s steps as fit, with a cap (say 10 per loop).

### BUG-004: the second of two quick ultimate taps is lost
- **Where:** `OnServerEvent` uses one 0.1 s cooldown for every kind of request.
- **Seen:** two dragons at full energy, both tapped within 0.1 s: one ultimate fires, and the player gets no sign of the other.
- **Suggested fix:** a small budget per player (for example 10 requests, refilling 10 a second) instead of a fixed gap. Ultimates already need full energy, so they can't be spammed.

### BUG-005: one player's error freezes everyone
- **Where:** the `while true` loop at the end of `CombatService`. Nothing catches an error in `step`, so the loop dies for all players until the server restarts.
- **Seen:** no request a player can send triggers this today (the junk-request test tries over 100). It matters because every new feature that runs inside `step` can.
- **Suggested fix:** wrap each player's step in `xpcall`, log the error, and carry on with the next player.

### BUG-006: world 1 is over in minutes, then a wall
From `lune run tests/sim/progression 24 1`, one idle player at 1x, no taps:

| Time | Level | Best wave | Faints |
|---|---|---|---|
| 5 min | 16 | 32 | 0 |
| 15 min | 19 | 38 | 12 |
| 60 min | 23 | 40 | 62 |
| 6 h | 31 | 50 | 431 |
| 12 h | 33 | 52 | 774 |
| 24 h | 36 | 57 | 1,633 |

- The first boss falls in about 1 minute and boss 30 in 5, with no faints. Boss 40 then takes 73 minutes and boss 50 takes 12 hours.
- The design doc wants world 1 cleared on day 1 by someone who plays 1.5 h a day.
- **Why:** enemy health grows 12% a wave, and a level gives 12% power, so a player needs about one level per wave. Each level costs 30% more XP, but XP per kill only grows by 1 a wave.
- Gold has nothing to buy yet, so part of the wall goes away once gold levels dragons (design doc 4.4) and gear exists. Tune it again then.
- **Suggested direction:** let XP per kill grow by a percentage per wave, like health does, and make the first 10 waves harder.

### BUG-007: too small on a phone
Measured in Studio on 2026-12-21, with the HUD laid out in a 667 x 375 box:
- Pause, speed and Auto are 48 x 18 px, and the left menu buttons 46 x 30 px. Fingers need about 44 px.
- HP numbers on the cards, the role names and "Best" are 9 px high, and the left menu labels 10 px. Below about 12 px is hard to read.
- The HUD ignores Roblox's own top bar and phone notches (`IgnoreGuiInset = true`), so the menu and chat buttons may cover the level text. Still to be checked on a real phone or the device emulator.
- The skill banner slides over the "Team power" panel at every screen size.

### BUG-008: pause and speed don't reach the animations
- The client gets enemy walk times once, when the wave starts. If the player pauses or changes speed while enemies walk in, they keep walking at the old speed. The background also keeps scrolling if you pause between waves.

### BUG-011 to 016: save bugs in PR 14
Found by `tests/specs/saving.luau`, which plays two fake servers against one fake cloud. Each has a failing test there.

- **BUG-011 (S1): leaving while the save loads locks the player out for 30 minutes.** `onPlayerAdded` returns as soon as `player.Parent` is nil, after `loadOnce` already took the lock, and the later release path does nothing because `sessions[player]` isn't set. Release the lock whenever a load finishes for a player who has left.
- **BUG-012 (S1): one failed save on leaving loses progress.** `onPlayerRemoving` tries once. A 3-second DataStore outage cost 181 of 420 gold and left the lock in place. Retry with growing waits, also on shutdown.
- **BUG-013 (S2): a crashed server locks its players out for 30 minutes.** Locks are refreshed every 60 s, so 5 minutes without a refresh is enough to call one dead.
- **BUG-014 (S1): on a live server where `GetDataStore` fails, `saveNow` returns true without saving.** A Robux purchase would count as delivered and then be lost, and players would see a fresh level 1 account. Pretend only in Studio. On a live server, return false and don't let the player in with an empty save.
- **BUG-015 (S1): combat overwrites gold that other systems add or spend.** `CombatService` keeps its own `state.gold` and copies it over `data.gold` on every kill. Purchases that grant gold would vanish, and spent gold would come back. Read and write `DataService.getData(player)` directly, as its own header says.
- **BUG-016 (S2): being away pays more than playing.** At the wave an idle player reaches after 3 hours, an hour offline pays 122,099 gold and an hour online 75,170. The formula assumes the best wave is cleared every 12 s, but at the wall the squad mostly faints. Base it on gold really earned per minute online, or use a wave well below the best one.

### BUG-017: Ember is too big on a phone
- **Where:** `fitImageSprites` in `CombatView`. Real sprites use whole-number scales, and at 375 px high the smallest is 1x, or 128 px. The placeholders scale freely to 60 px. It fixes itself once all four dragons are real sprites, but check that four of them still fit the screen.

### BUG-010: type checker errors
- `Waves.luau` lines 72 to 89 (Enemies), `CombatService` (Logic), `Background.luau` lines 149 to 174 (Maps), `Hud.luau` lines 161 to 167 (GUI). None is a crash today. They hide real mistakes, so the check can't guard merges until they're gone.

## Cheating check of the combat code (2026-12-21)

No holes found. The server decides every hit, kill and reward, and the client can only ask for speed, auto, pause, an ultimate or the first start. Speeds that aren't offered, ultimates without energy, a second "Ready" and junk values are all refused, and each has a test. Check again when saving, drops and purchases land, because that's where cheating pays.

## Playtests

- **2026-12-21, Studio, the logic chat's working copy (PR 14 on top of main):** waves 1 to 14 at 1x and 2x. Speed, Auto, Pause, an ultimate tap and a menu button all worked. 60 fps on Filip's PC, no growth in UI objects over 10 seconds, and no errors in the output. Saving itself can't be tested in Studio until the place is published.

## Fixed

None yet.
