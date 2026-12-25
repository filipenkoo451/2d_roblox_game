# Bugs

Written by the testing chat. Each open bug names the area that fixes it. Bugs with a test fail as "open" in `lune run tests/run` until they're fixed, and the run then says FIXED.

Severity: **S1** loses progress or stops the game, **S2** players notice, **S3** small.

## Open

None.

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

- **2026-12-22, Studio at phone size, PRs 105, 110, 111 and 112:** a fight with four mobs, bosses 30, 40 and 50, a lost Boss Rush, a world boss fight to the end, the squad choice and a Secret hatch. The boss bar disappears after a win and a loss. No errors. Found BUG-048 to BUG-051. After the fix the world boss bar went from 98% to 80% without a jump. The text for a summoned copy was only seen in the GUI preview.
- **2026-12-22, `tests/sim/newplayer` with PR 105, 8 runs per starter at 1x:** middle time to pass wave 10 is 1.1 min for Emberling, 2.5 for Frostnip and 1.9 for Sproutwing, slowest 2.7. Without a single tap on "level up all", Sproutwing needs 9.4 min and one of 8 was still below wave 15 after 20.
- **2026-12-22, Studio at phone and PC size, PRs 113 and 115:** starters stay at full size on a phone, four big dragons at levels 60 and 100 are all visible, and heals land on the right dragon. The login gift stayed closed through a world boss fight and opened after the reward and gift scenes. No errors.
- **2026-12-23, one-hour session (plan: `long-session-check.md`), PR 150, Filip's PC, 65 minutes at 3x in World 7:** Solmane, Dawnfeather, Pegasyr and Empyrix at level 306 repeating wave 29, 30 minutes at phone size, then 34 at 1920 x 1080. Memory is Studio's own total, so a real phone uses far less.

  | | Minute 2 | Minute 18 | Minute 33 (PC size) | Minute 61 | Minute 65 |
  |---|---|---|---|---|---|
  | Average FPS | 60 | 60 | 60 | 60 | 60 |
  | Worst frame in that minute | 39 ms | 27 ms | 30 ms | 21 ms | 20 ms |
  | Memory, whole Studio | 2208 MB | 2165 MB | 2159 MB | 2088 MB | 2101 MB |
  | Lua memory, whole Studio | 814 MB | 822 MB | 801 MB | 835 MB | 861 MB |
  | Instances, whole game | 63085 | 63111 | 63108 | 63113 | 63101 |
  | Instances in the interface | 502 | 512 | 507 | 510 | 498 |
  | Received | 3.3 KB/s | 4.0 KB/s | 4.0 KB/s | 13.2 KB/s | 3.8 KB/s |

  - Object counts are flat. Total memory did not grow. Lua memory went up and down and drifted up by about 40 MB in the hour; it includes Studio's own scripts, so this can't say whose it is. Worth a look in the published game.
  - At phone size most minutes had 0 to 2 frames over 33 ms (up to 61 ms). At PC size nearly every minute stayed at 20 to 23 ms, with single frames of 114 ms (switching the screen size) and 84 ms.
  - Not explained: for about a minute, at minute 62, FPS dropped to about 20 (worst frame 72 ms), then went back to 60. The same fight had run 28 minutes at 60 before, and memory and objects didn't change, so something else on the PC is likely, but that is a guess. Watch for it in Filip's own check.
  - Opening Team and Gear 11 times and Codex 10 times, 10 trips between Worlds 5 and 7 and a 10-minute pause each left the object count where it was. Paused: 0.4 KB/s. The first opening of the menus costs a few frames of up to 58 ms.
  - Not covered: a real phone. The world boss timer wasn't up in the hour; a boss fight in a later short session (phone size, level 100 squad, won in under 40 s) ran at 60 FPS, worst frame 20 ms, with a flat object count. No errors in the output.
- **2026-12-23, Studio at phone size, PRs 150, 152, 154 and 156:** quest progress updates live in the open Quests window; the Secret Bosses hint fits for open and locked worlds; Prismoth is fully visible in World 5; dragons without drawn frames look as before. Nullhound was still hard to see on World 8's dark ground (outline in PR 159).
- **2026-12-23, first play on a real Roblox server (private game, main `6ca766a`, PC browser):** all pictures show. Starter, tutorial, gift dragons, gear and the login gift work. After leaving at wave 13 and rejoining, wave, level and Gold were there and no starter screen came. The World 1 leaderboard listed the account with its wave. Found BUG-058 and BUG-059: Studio's `screen_capture` leaves out Roblox's own windows, so check those on a real server. Not finished: offline earnings, the world boss board, and everything that needs a second account or a phone (`published-tests.md`).
- **2026-12-23, Studio with real test purchases, PR 167:** all 14 names and prices match the shop. A Gem pack and an Instant Hatch each paid once, with one receipt. The perks of all five passes are on. Buying a pass during play is untested, because the test account already owns all of them.
- **2026-12-25, Studio and the private real server, PRs 169, 170 and 172:** the World 1 walks and four World 2 dragons move in the fight with all frames right. Roblox's chat starts closed and no longer covers TEAM, and the player list is gone. Offline earnings paid exactly the 10 hours of the VIP cap after 45 hours away. Waves 19 to 40 at 3x, a lost boss 40, and every window opened once: quest, codex and login rewards paid once each, the free summon worked, the pity counters went down, the shop shows owned passes. Found BUG-060 to BUG-063.
- **2026-12-25, Studio at phone size, PRs 173 to 176:** a tour of all 8 worlds at level 60 to 340 with their biggest dragons, up to 3x: 60 FPS, worst frame 20 ms, 440 to 620 interface objects, no errors. Night blue windows, and four nests stay open back in World 1. Found BUG-064.

- **2026-12-25, private real server, main `ca3cf29`:** the World Boss came at 12:00 UTC to the second and the timer was right from the first frame after joining. One fight at level 33: Bronze, 5 Gems and one gear piece paid once, "1 left" today, no second fight this visit. The server list and the World Boss leaderboard show the damage. Found BUG-065.
- **2026-12-25, Studio, PRs 179, 180 and 182:** six more World 2 walks and four World 3 walks, all frames cycle, 60 FPS, worst frame 19 ms.
- **2026-12-25, Studio, main `97d22f4` (season server side, switched off):** a save from before the season loads. One level and "level all" cost exactly what is shown, quests, Gold and the daily bonus pay once, every season request answers "NoSeason", and the Season 1 pass answers "NotForSale". The event dragons fight and look right; their battle card portraits and long names still need fixing (told the dragon and menus chats).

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
- **PRs 105, 110, 111 and 112 (2026-12-22):** BUG-041 the first level only opened around wave 10. BUG-042 the Mythic gift left out of a full squad. BUG-043 boss health behind the buttons. BUG-044 merged health bars. BUG-045 a copy that didn't say so. BUG-046 a long egg in the only nest. BUG-047 the arrow over window titles. BUG-048 the boss bar showing a dragon's health, and BUG-050 the Bosses window over the Boss Rush, both found and fixed before the merge.
- **PRs 113 and 115 (2026-12-22):** BUG-049 big dragons hiding the rest of the squad. BUG-051 the login gift over a world boss fight.
- **Type checker (2026-12-22):** BUG-010, 258 type errors. GitHub now checks types on every PR.
- **PRs 122, 129 and 131 (2026-12-22):** BUG-052 special bosses hit for the player's own wave. BUG-053 secret bosses that nobody could beat at their newest wave, and a Secret Key lost with the fight. BUG-054 a Boss Rush that was over in 0 to 3 seconds. In a simulated run to World 4 a rush now takes 4 to 23 seconds and older worlds' secret bosses fall; the secret boss of the newest world still wins against a squad below about wave 50.
- **PRs 124, 126, 127 and 130 (2026-12-23):** the fixes from `playtests/2026-12-22-new-player.md`, played together at phone size from the starter pick to World 2 with no errors. Found and fixed before the merge: menu buttons that stayed tiny when they appeared, and an Eggs button that came and went.
- **PRs 144 and 145 (2026-12-23):** BUG-055 a long Gold number touched the Gem icon. BUG-056 numbers past 1000 SP written out in full (seen by Filip at level 2000, which only a test command can set: levels stop at 400, and the strongest possible squad meets at most 271 SP in normal waves and about 6100 SP in a world boss). BUG-057 the world boss leaderboard capped damage at 9 QA, so late-game ranks were random.
- **PR 170 (2026-12-25), checked on the real server, no test:** BUG-058 Roblox's chat over the TEAM button. BUG-059 Roblox's player list over the Gems and the + button.
- **PRs 173, 174 and 175 (2026-12-25):** BUG-060 the welcome-back window showed the whole time away, not the paid hours. BUG-062 a locked nest asked for the Extra Nest pass from someone who owns it. BUG-063 Secret Bosses showed the squad's level as if it were the player's. Also nests that closed after travelling back.
- **PRs 174 and 178 (2026-12-25):** BUG-061 the World Boss tile said "0:00 LEFT" right after joining (seen fixed on a real server). BUG-064 the retry note and FIGHT BOSS button stayed after travelling.
- **PR 187 (2026-12-25):** BUG-065 between visits the World Boss window named the boss that had just left as the next one.
