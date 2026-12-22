# Bugs

Written by the testing chat. Each open bug names the area that fixes it. Bugs with a test fail as "open" in `lune run tests/run` until they're fixed, and the run then says FIXED.

Severity: **S1** loses progress or stops the game, **S2** players notice, **S3** small.

## Open

| ID | Sev | Area | Bug | Test |
|---|---|---|---|---|
| BUG-010 | S3 | Enemies, Logic, Maps, GUI | Type checker errors in `--!strict` files | `luau-lsp analyze` |
| BUG-041 | S2 | Logic, Monetization | The first "Level up" only opens around wave 10, and the guide blames Gold | `tests/sim/newplayer` |
| BUG-042 | S2 | Logic, GUI | The Mythic gift stays out of a full squad, and "Join squad" is gray without a reason | played |
| BUG-043 | S2 | GUI, Enemies | On a phone, a boss's health bar hides behind Pause, speed and Auto | played |
| BUG-044 | S3 | Enemies | Health bars of enemies side by side touch and look like one long bar | played |
| BUG-045 | S3 | GUI | Summoning a dragon you own doesn't say it became a copy for its stars | played |
| BUG-046 | S3 | GUI, Logic | "Place egg" picks the rarest egg, so a 30 minute egg blocks the only nest | played |
| BUG-047 | S3 | GUI | The guide's arrow covers the title of an open window | played |

### BUG-010: type checker errors
- Rechecked 2026-12-22: most are in `Effects.luau` (103, one type that should have optional fields) and `CombatService` (83), then `Pets.luau`, `Collection` (16 each) and `Roster` (14). None is a crash today. They hide real mistakes, so the check can't guard merges until they're gone.

### BUG-041 to BUG-047: the new-player run of 2026-12-22
Played on main at c521b9b (after PR 89) at phone size, 667 x 375, from the starter pick with Sproutwing to wave 16, then jumped to wave 47 and on into World 2. Screenshots: `production/bug-shots/` in the project files, named by bug.

- **BUG-041:** level 2 needs 432 XP since PR 89 (313 before) and dragons can't pass the player's level, so nobody can level up before about wave 10. The Gold was there long before (133, a level costs 9), but the hint says "Win waves to earn gold". The squad lost its first wave 10 boss just as the button opened. The button is easy to find: arrow, hint and red dot. The hint is visible about half of the time, because skill banners hide it, but the arrow and the dot stay. Fix idea: much less XP for levels 2 to 4, and a hint that names the player's level.
- **BUG-042:** at wave 15 the squad already has 4 dragons, so Pyrecrest waits at level 1 outside it. The player has to find out alone that someone must be removed first. Fix idea: the gift takes the weakest dragon's place, or "Join squad" asks whom to replace.
- **BUG-043:** the bar sits at the top of the boss picture, which is behind the buttons for every 256 px boss. Skill banners also cover the boss's head. Fix idea: a wide boss bar with the name under the top bar.
- **BUG-044:** two Dewblobs in wave 2 show one bar, well above their heads.
- **BUG-045:** the free summon gave a second Mossling and the screen looked the same as for a new dragon.
- **BUG-046:** with one nest, the short eggs a new player finds wait behind a 30 minute Epic. Fix idea: the shortest egg first while there is one nest.
- **BUG-047:** seen on the login gifts while the guide pointed at Team.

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
- **2026-12-22, Studio, PRs 65, 66, 67, 70, 71, 72, 74 and 75:** a new player with Frostnip up to wave 6 at 1x with the guide, gift boxes and arrows, then a level 100 squad in world 3 with dragon skills and Burn. All 56 sounds load, at most 16 play at once, 60 fps, slowest frame 0.06 s, no errors. Phone size and the sound mix are not checked yet.
- **2026-12-22, `tests/sim/newplayer`, same PRs:** nobody gets stuck at wave 10 any more. All 36 players reached the Mythic at wave 15, most Emberling players within 4 minutes.

- **2026-12-22, Studio at phone size (iPhone 7, 667 x 375), everything on main up to PR 86:** every menu fits. The busiest World 3 fight at 3x runs at 60 fps, slowest frame 0.02 s, about 600 interface objects, 30 new ones a second (damage numbers are not reused, and it doesn't matter at this rate). This is Filip's PC with a phone-size screen, not a real phone. All 8 worlds with moving air, the arenas, World 2 to 4 dragons, pets, summons, the hatching cave and Gold levels were looked at. No errors.
- **2026-12-22, Gold levels (PR 82), `tests/sim/newplayer`, 8 runs per starter:** middle time to pass wave 10 is 1.1 min for Emberling, 2.5 for Frostnip and 3.0 for Sproutwing, slowest 4.7, about the same as before. A player who never taps "level up all" stays at wave 10 for up to 11 minutes, so the guide now points at it. A squad left alone for 24 hours without it never passes wave 10.
- **2026-12-22, world bosses, close fights simulated:** the warning shows in every fight that is close, and is missing only in wins that take under about 14 s.

## Fixed

Each has a regular test now.

- **PR 14 (2026-12-21):** BUG-001 level-ups without power. BUG-002 attack speed at 2x. BUG-003 server lag slowing the game. BUG-004 lost ultimate taps. BUG-005 one error stopping every fight. BUG-011 to 016, six save bugs: lockout after leaving mid-load, no retry of a failed save, 30-minute lockout after a crash, `saveNow` claiming saves that never happened, combat overwriting gold, and offline paying more than playing.
- **PR 30 (2026-12-22):** BUG-018 leaving at the moment of an autosave locked the save. BUG-019 playing on after losing the save. BUG-020 empty dragon cards right after joining.
- **PRs 20 and 32 (2026-12-22):** BUG-007 buttons and text too small on a phone, checked in a 667 x 375 box.
- **PRs 44, 46, 47 and 50 (2026-12-22):** BUG-021 Sproutwing stuck before the first egg. BUG-022 gear upgrades cheaper in an easy world. BUG-023 every world looked like world 1. BUG-024 health bars too high. BUG-026 repeating wave 1 after travelling away from a lost fight. BUG-027 secret bosses weak when called from an easy wave. BUG-028 travelling restarted a Boss Rush fight. BUG-029 the HUD stopped when Boss Rush data arrived. BUG-030 no rewards on the Boss Rush results.
- **PRs 49 and 55 (2026-12-22):** BUG-009 big numbers. BUG-025 skill banner over open windows. BUG-031 a login egg lost when the egg bag is full.
- **PR 67 (2026-12-22):** BUG-033 the wall at the wave 10 boss for new players. BUG-035 the first egg hint before there was an egg.
- **PR 66 (2026-12-22):** BUG-032 Boss Rush rewards missing from the results.
- **PRs 76, 81, 82 and 83 (2026-12-22):** BUG-034 the Mythic gift waited for a nest. BUG-036 four Elders hid each other. BUG-037 the boss warning never showed. BUG-038 the guide's hint covered the skill banner. BUG-039 "Level up all" kept old numbers.
- **Closed after a recheck (2026-12-22):** BUG-006 World 1 pacing: boss 50 now falls after 4 to 6 idle hours at 2x with one dragon; the monetization chat owns the final curve. BUG-008 pause and speed now reach the walk and the background. BUG-017 all dragons are real sprites, and four fit a phone.
- **2026-12-22, Studio at phone size, PRs 87, 89, 90, 94, 95 and 99:** a new player from the starter pick to World 2 (bugs 041 to 047), and two world boss fights: panel, countdown, one with a full minute, ranks Diamond and Gold, rewards and the top 5. Fight rules on the map, the first-visit banner and the wave names work. No errors in the output. Still untested: real leaderboard stores and two real friends, which need the published place.
- **2026-12-22, Studio at phone size, PRs 93, 96 and 103:** the Codex (pictures, silhouettes, drop chances, dragon rewards and the full gear reward), weekly quests with a full egg bag and with room, the weekly bonus, and the leaderboard screen without stores. No errors. The skill banner no longer slides under the World Boss button.
- **2026-12-22, saving (PR 100), on the fake cloud:** failed autosaves, a load during an outage, shutdowns with 8 players through outages of up to 5 s and a store that takes 3 s, a long outage, and a late save from an old server. No save was lost or overwritten. Real stores still need the published place, see `published-tests.md`.
