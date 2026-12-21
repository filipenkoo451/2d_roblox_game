# Bugs

Written by the testing chat. Each open bug names the area that fixes it. Bugs with a test fail as "open" in `lune run tests/run` until they're fixed, and the run then says FIXED.

Severity: **S1** loses progress or stops the game, **S2** players notice, **S3** small.

## Open

| ID | Sev | Area | Bug | Test |
|---|---|---|---|---|
| BUG-006 | S2 | Logic | World 1 is far too fast, then hits a wall | `tests/sim/progression` |
| BUG-007 | S2 | GUI | Buttons and text are too small on a phone | no, seen in Studio |
| BUG-018 | S2 | Logic | Leaving at the moment of an autosave locks the player out for up to 5 minutes | yes |
| BUG-019 | S2 | Logic | A server that lost a save lets the player keep playing, and nothing is saved | yes |
| BUG-017 | S3 | Logic | Ember is about 1.6x the size of the other dragons on a phone | no, seen in Studio |
| BUG-008 | S3 | Logic | Pausing or changing speed mid-wave puts the picture out of step with the fight | no, found by reading |
| BUG-009 | S3 | GUI | Big numbers read badly: 999,999 shows as "1000.0K", a billion as "1000.0M" | no, found by reading |
| BUG-010 | S3 | Enemies, Logic, Maps, GUI | Type checker errors in `--!strict` files | `luau-lsp analyze` |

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

### BUG-018: leaving at the moment of an autosave
- **Where:** `DataService`. The autosave loop still saves a player whose final save is running. If it lands second, it puts the lock back after it was released.
- **Seen:** leaving within about 0.2 s of the 60-second autosave leaves the save locked. The next server then says "Your save is still open" for up to 5 minutes. No progress is lost.
- **Suggested fix:** mark the session as leaving, and make `writeSave(player, false)` do nothing for it.

### BUG-019: playing on without a save
- **Where:** `writeSave` returns `lockLost`, but autosave and `saveNow` ignore it.
- **Seen:** after another server takes the save over (possible once an outage lasts 5 minutes), the player keeps playing on the old server and loses all of it.
- **Suggested fix:** kick the player with a clear message as soon as the lock is lost.

### BUG-017: Ember is too big on a phone
- **Where:** `fitImageSprites` in `CombatView`. Real sprites use whole-number scales, and at 375 px high the smallest is 1x, or 128 px. The placeholders scale freely to 60 px. It fixes itself once all four dragons are real sprites, but check that four of them still fit the screen.

### BUG-010: type checker errors
- `Waves.luau` lines 72 to 89 (Enemies), `CombatService` (Logic), `Background.luau` lines 149 to 174 (Maps), `Hud.luau` lines 161 to 167 (GUI). None is a crash today. They hide real mistakes, so the check can't guard merges until they're gone.

## Cheating check of the combat code (2026-12-21)

No holes found. The server decides every hit, kill and reward, and the client can only ask for speed, auto, pause, an ultimate or the first start. Speeds that aren't offered, ultimates without energy, a second "Ready" and junk values are all refused, and each has a test. Check again when drops land, because that's where cheating pays.

**Purchases with saving (2026-12-21):** `tests/specs/purchases.luau` buys Gems through the real save code. A purchase is saved before it's confirmed, pays once through an outage and a server crash, and junk requests give nothing. Still untested: a real test purchase on Roblox, which needs the place published and product ids.

## Playtests

- **2026-12-21, Studio, the logic chat's working copy (PR 14 on top of main):** waves 1 to 14 at 1x and 2x. Speed, Auto, Pause, an ultimate tap and a menu button all worked. 60 fps on Filip's PC, no growth in UI objects over 10 seconds, and no errors in the output. Saving itself can't be tested in Studio until the place is published.

## Fixed

Each has a regular test now.

- **PR 14 (2026-12-21):** BUG-001 level-ups without power. BUG-002 attack speed at 2x. BUG-003 server lag slowing the game. BUG-004 lost ultimate taps. BUG-005 one error stopping every fight. BUG-011 to 016, six save bugs: lockout after leaving mid-load, no retry of a failed save, 30-minute lockout after a crash, `saveNow` claiming saves that never happened, combat overwriting gold, and offline paying more than playing.
