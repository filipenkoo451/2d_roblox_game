# Bugs

Written by the testing chat. Each open bug names the area that fixes it. Bugs with a test fail as "open" in `lune run tests/run` until they're fixed, and the run then says FIXED.

Severity: **S1** loses progress or stops the game, **S2** players notice, **S3** small.

## Open

| ID | Sev | Area | Bug | Test |
|---|---|---|---|---|
| BUG-006 | S2 | Logic | World 1 is far too fast, then hits a wall | `tests/sim/progression` |
| BUG-032 | S3 | GUI | The Boss Rush results list only the first few rewards, so the best drop can be missing, and Gold is not shortened | no, seen in Studio |
| BUG-034 | S2 | Logic | The free Mythic egg should hatch at once, but waits while another egg is in the only nest (up to 5 minutes behind a Rare egg) | no, seen in Studio |
| BUG-036 | S3 | Logic | Four Elder dragons (level 100) hide each other: the back one is mostly behind the third, and they reach the skill banner | no, seen in Studio |
| BUG-037 | S3 | Enemies | The boss warning never shows, because no boss skill sets `windUp` | no, found by reading |
| BUG-017 | S3 | Logic | Ember is about 1.6x the size of the other dragons on a phone | no, seen in Studio |
| BUG-008 | S3 | Logic | Pausing or changing speed mid-wave puts the picture out of step with the fight | no, found by reading |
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

### BUG-008: pause and speed don't reach the animations
- The client gets enemy walk times once, when the wave starts. If the player pauses or changes speed while enemies walk in, they keep walking at the old speed. The background also keeps scrolling if you pause between waves.

### BUG-017: Ember is too big on a phone
- **Where:** `fitImageSprites` in `CombatView`. Real sprites use whole-number scales, and at 375 px high the smallest is 1x, or 128 px. The placeholders scale freely to 60 px. It fixes itself once all four dragons are real sprites, but check that four of them still fit the screen.

### BUG-010: type checker errors
- `Waves.luau` lines 72 to 89 (Enemies), `CombatService` (Logic), `Background.luau` lines 149 to 174 (Maps), `Hud.luau` lines 161 to 167 (GUI). None is a crash today. They hide real mistakes, so the check can't guard merges until they're gone.

## Cheating check of the combat code (2026-12-21)

No holes found. The server decides every hit, kill and reward, and the client can only ask for speed, auto, pause, an ultimate or the first start. Speeds that aren't offered, ultimates without energy, a second "Ready" and junk values are all refused, and each has a test. Check again when drops land, because that's where cheating pays.

**Purchases with saving (2026-12-21):** `tests/specs/purchases.luau` buys Gems through the real save code. A purchase is saved before it's confirmed, pays once through an outage and a server crash, and junk requests give nothing. Still untested: a real test purchase on Roblox, which needs the place published and product ids.

## Playtests

- **2026-12-21, Studio, the logic chat's working copy (PR 14 on top of main):** waves 1 to 14 at 1x and 2x. Speed, Auto, Pause, an ultimate tap and a menu button all worked. 60 fps on Filip's PC, no growth in UI objects over 10 seconds, and no errors in the output. Saving itself can't be tested in Studio until the place is published.
- **2026-12-22, Studio, PRs 30, 35 and 37 with the real enemy pictures:** starter pick, an egg hatched into a new dragon that joined the squad, gear equipped, the Gear, Worlds and Summon windows, normal waves, a boss and a lost boss fight. No errors in the output.
- **2026-12-22, Studio, PRs 37, 44, 46 and 47 together:** hits, ultimates and gear attacks with their effects (soft circles until the pictures are uploaded), the wave 2 egg, pet eggs, travel, a Boss Rush that ended at the second boss, and every window. 60 fps throughout, slowest frame 0.02 s. The only errors were BUG-029 and BUG-030, fixed since; the rush results screen has not been seen again after that fix.
- **2026-12-22, Studio, PRs 49 and 55:** the login gift opened by itself, the gift, three quests and the bonus paid once each, new icons are in place, and the Boss Rush results show rewards. No errors.
- **2026-12-22, Studio, PRs 60 and 61:** a new player with Emberling from the starter pick: first egg, first Saddle, the wave 10 gift and the Mythic at wave 15 all arrive and are shown as gifts. The waves to 9 were played normally at 2x, then the level was raised to reach 10 and 15. No errors, slowest frame 0.06 s. Found BUG-034 and BUG-035.
- **2026-12-22, `tests/sim/newplayer`, 12 runs per starter at 1x:** middle time to pass wave 10 is 4.7 min for Emberling, 7.6 for Sproutwing and 11.7 for Frostnip. PR 60 is faster than before (6.7, 12.6 and 17.0), but see BUG-033.
- **2026-12-22, Studio, PRs 65, 66, 67, 70 and 71:** a new player with Frostnip up to wave 6 at 1x with the guide, gift boxes and arrows, then a level 100 squad in world 3 with dragon skills and Burn. All 56 sounds load, at most 16 play at once, 60 fps, slowest frame 0.06 s, no errors. Phone size and the sound mix are not checked yet.
- **2026-12-22, `tests/sim/newplayer`, same PRs:** nobody gets stuck at wave 10 any more. All 36 players reached the Mythic at wave 15, most Emberling players within 4 minutes.

## Fixed

Each has a regular test now.

- **PR 14 (2026-12-21):** BUG-001 level-ups without power. BUG-002 attack speed at 2x. BUG-003 server lag slowing the game. BUG-004 lost ultimate taps. BUG-005 one error stopping every fight. BUG-011 to 016, six save bugs: lockout after leaving mid-load, no retry of a failed save, 30-minute lockout after a crash, `saveNow` claiming saves that never happened, combat overwriting gold, and offline paying more than playing.
- **PR 30 (2026-12-22):** BUG-018 leaving at the moment of an autosave locked the save. BUG-019 playing on after losing the save. BUG-020 empty dragon cards right after joining.
- **PRs 20 and 32 (2026-12-22):** BUG-007 buttons and text too small on a phone, checked in a 667 x 375 box.
- **PRs 44, 46, 47 and 50 (2026-12-22):** BUG-021 Sproutwing stuck before the first egg. BUG-022 gear upgrades cheaper in an easy world. BUG-023 every world looked like world 1. BUG-024 health bars too high. BUG-026 repeating wave 1 after travelling away from a lost fight. BUG-027 secret bosses weak when called from an easy wave. BUG-028 travelling restarted a Boss Rush fight. BUG-029 the HUD stopped when Boss Rush data arrived. BUG-030 no rewards on the Boss Rush results.
- **PRs 49 and 55 (2026-12-22):** BUG-009 big numbers. BUG-025 skill banner over open windows. BUG-031 a login egg lost when the egg bag is full.
- **PR 67 (2026-12-22):** BUG-033 the wall at the wave 10 boss for new players. BUG-035 the first egg hint before there was an egg.
