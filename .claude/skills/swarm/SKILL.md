---
name: swarm
description: Run the whole studio agent team on one goal in parallel. Use for any request that touches more than one discipline, such as a new feature, a game concept, a vertical slice or an update.
---

# Swarm: run the studio in parallel

1. **Plan.** Start the `producer` agent with the goal. It returns a task list: one agent per task, dependencies, and the files each task writes. Save it to `docs/production/backlog.md`.
2. **Fan out.** Launch every task that has no unfinished dependency at the same time, each as its own subagent (one Agent call per task, all in one message). Give each agent: the goal, its task, the files to read, the file to write, and the pillars.
3. **Wave by wave.** When a wave finishes, launch the tasks it unblocked. Typical waves:
   - Wave 1 (vision): `creative-director`
   - Wave 2 (design): `game-designer`, `systems-designer`, `economy-designer`, `ui-ux-designer` (spec), `technical-artist` (art direction)
   - Wave 3 (build): `luau-programmer`, `roblox-backend-engineer`, `ui-ux-designer` and `gui-artist` (build)
   - Wave 4 (verify): `qa-playtester`, `performance-engineer`, plus `roblox-backend-engineer` security review
   - Wave 5 (ship): `liveops-growth`
4. **Merge.** Collect every agent's Result / Open questions / Hand-offs. Resolve conflicts with the `creative-director`. Log decisions in `docs/production/decisions.md`.
5. **Report.** Summarise what was built, what is playable, and the open questions for the human. Never present a design choice that changes the game's vision as settled: ask.

Pick only the agents the goal needs, and say how many you will start before you start them: every agent uses up plan usage. For work that does not fit the studio roles (research, bug lists, tests), use `swarm-it`.

Rules: agents that write code must not edit the same file in the same wave. Prefer small vertical slices that are playable in Studio over big plans.
