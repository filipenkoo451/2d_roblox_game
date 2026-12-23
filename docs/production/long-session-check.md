# Long-session check (FPS and memory over hours)

An idle game runs for hours. What the code check found and fixed is in the logic PR "Long sessions"; what only Studio can show is below. Write the results in `docs/production/bugs.md` under the playtest log.

## Found in the code and fixed

- **Enemy pictures kept forever (client).** `CombatView` remembered every enemy picture it ever drew for screen resizes, and only forgot them on a resize. Over hours that keeps thousands of destroyed enemies in memory. Now they are forgotten when the enemy goes (and the table has weak keys).
- **The whole State every 10 seconds (server to client).** Quest progress sent the whole State (gear bag, Codex, quests, everything) every 10 s while fighting, and the client rebuilt every screen from it. Now it sends a small `Daily` push with the quests only. In a 30-minute test at 3x: 195 whole-State pushes before, 40 after (`tests/specs/longrun.luau` checks it).
- **Pop-up numbers without a limit (client).** At 3x with a big squad, hits come faster than anyone can read. At most 24 small numbers are on screen at once now; big ones (crits, ultimates, rewards) always show.
- **A per-player entry never removed (server).** `DailyService` kept one entry per player who ever joined the server. It is removed when they leave.

Checked and fine: per-player tables in `CombatService`, `Main`, `TutorialService`, `FriendsService` and `LeaderboardService` are cleared on leave; effects use a pool with a cap (`EffectPlayer`); dead enemies, shadows and pop-ups are destroyed; screen shake reuses one loop.

## For Studio (testing chat)

One Studio, one test place, phone size (667 x 375) and PC size, after the PR is merged.

1. **One hour at 3x speed**, a level 150+ squad of big dragons in World 3 or later (many hits, ultimates on auto, Burn and other effects), with the world boss once if it is up.
2. Every 10 minutes, write down from the Developer Console (F9):
   - **Memory:** Client memory total and `GuiObjects` / `Instances` (Memory tab).
   - **Instances:** run `print(#game:GetService("Players").LocalPlayer.PlayerGui:GetDescendants())` in the console.
   - **Frame time:** the worst frame in the last minute (MicroProfiler, Ctrl+F6, or the Performance stats).
   - **Network:** received KB/s (Network tab).
3. **Expected:** after the first 10 minutes, memory and the instance count stay flat (no steady climb), the worst frame stays under about 33 ms (30 fps) on PC and phone size, and received data stays steady.
4. **Also try:** open and close Team, Gear and Codex 20 times each during the hour; leave the game paused for 10 minutes and resume; travel between two worlds 10 times. Each should leave the instance count where it was.
5. If anything climbs, note which number, how fast, and what was on screen, and send it to Logic.
