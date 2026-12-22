# New player play-through, 2026-12-22

Studio at phone size (667 x 375), main with PR 118's base plus the type fixes. Starter: Frostnip. Played by hand from the starter pick to wave 21 (about 9.5 minutes). After that a test command raised the levels to reach the World 1 boss, the trip to World 2 and its first ten waves. No errors in the output.

Pace (1x speed to wave 15, then 2x): wave 5 at 1:08, boss 10 at 2:11, boss 15 beaten at 4:29, first loss at boss 20 at 5:43, boss 20 beaten at 9:39 on the third retry. In the simulation (2x, leveling every 2 minutes) boss 30 falls after 30 minutes, boss 40 after 84 and the World 1 boss after 3 h 46 min.

Screenshots: `/mnt/project-files/screenshots/2026-12-22-new-player/`.

## What a player would notice, most noticeable first

| # | What happens | Suggested fix | Area |
|---|---|---|---|
| 1 | The skill banner is on screen almost all the time and covers the heads of bosses 10 and 15 and the World 1 boss (screenshot 1). | On phones make it a slim strip or a small label by the dragon's card, and show the full banner only for ultimates and boss attacks. | GUI |
| 2 | After a loss the squad repeats the wave before the boss until the next player level. Nothing says so. "Squad fainted! Back to wave 19" is all the player sees, and at higher levels this lasts many minutes (screenshot 2). | Show "Boss 20 again at level 7" by the wave plate, with a "Try now" button. | Logic, GUI |
| 3 | Too much at once in waves 3 to 5 and around wave 10: gift scenes, world banner, altar hint, login gift and ultimates. A scene that opens swallows the tap meant for a menu (an Equip tap was lost). | Show one at a time, wait while a menu is open, and leave a second between them. | GUI, Logic |
| 4 | The login gift opens during the first boss fight, closes 3 seconds later for the boss gift and comes back. It hides the first boss win. | Open it only between waves and after the boss gift. | GUI |
| 5 | Beating the World 1 boss, after nearly 4 hours, gets one line of text, no Gems, and the skill banner over it (screenshot 3). | A full victory scene with the reward and the new world. | GUI, Logic |
| 6 | The Mythic gift is spoiled: Pyrecrest already stands in the squad, with its card, before its egg hatches. | Add it to the squad when the scene ends. | GUI, Logic |
| 7 | Tapping an ultimate is never really taught: the hint appears under a hatch scene and auto fires it. The level-up hint then replaces the egg and gear steps, which don't come back. Four eggs waited beside an empty nest and the saddle stayed unworn. | Pause the hints during scenes, and keep each step until it is done. | Logic, GUI |
| 8 | Gear opens on a rare helm that "needs an Epic dragon", with a dead Equip button, next to a saddle that fits (screenshot 5). Early drops are mostly gear no early dragon can wear. | Select the best wearable item first and dim the rest. Drop more saddles in World 1. | GUI, Dragons |
| 9 | The World 2 banner lies over the middle of the fight for about 5 seconds while the fight goes on. It also covers the menu buttons (screenshot 4). | Hold the first wave until it closes, or make it a small strip at the top. | GUI, Logic |
| 10 | The menus on the right cover the last enemy and its health bar. | Move the enemies a little to the left on phones. | Logic |
| 11 | Everything is open from the first second. Pets shows 16 black shapes and an egg for 5.60K when the player has 700 Gold. Boss and Ranks have nothing to do yet. | Open the buttons one by one as they start to matter. | GUI, Logic |
| 12 | "Level 1/200" though the real limit is the player's level. "Level up all" stops with Gold left. | Show "1/6", with the reason under it. | GUI |
| 13 | A free summon is waiting but the Summon button has no red dot. | Add the dot. | GUI, Logic |
| 14 | An egg can drop in wave 2, before the "Your first egg" gift, so that text is wrong. | No egg drops until the gift is given. | Logic |
| 15 | The altar hint box covers the enemies. | Move it up. | GUI |
| 16 | A tap next to the login gift closes it and it doesn't open again by itself. | Close it only with the button. | GUI |
| 17 | Frostnip's shield ring isn't centred on it when it fights alone. | Centre it on the squad that is there. | Effects |
| 18 | The Summon screen is wordy: two odds columns and a "10th*" footnote. The Pets text touches its frame. | Put the full odds behind an "Odds" button. | GUI |

The Shop is empty until the products exist, and Ranks shows "The board is taking a nap" until the game is published. Both are expected.

## What works well

The starter pick, the hatch and summon scenes, the world map, the Codex, World 2's look, and the pace up to wave 15.
