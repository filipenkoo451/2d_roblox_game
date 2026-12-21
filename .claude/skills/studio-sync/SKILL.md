---
name: studio-sync
description: Push the repo's Luau scripts into the open Roblox Studio through the Studio MCP and play-test them without Rojo. Use when a cloud agent needs to test code in Studio.
---

# Studio sync and play test (no Rojo)

Cloud agents can't run `rojo serve` on the user's PC. Instead, recreate the scripts in Studio with the Roblox Studio MCP.

## 1. Pick the Studio
- `list_roblox_studios` and use the place the user has open. Never touch a published place without asking.
- Check it is in Edit mode (`get_studio_state`); stop any play test first.

## 2. Generate chunks
```
python3 -I tools/studio_sync.py /tmp/studio-sync                  # everything
python3 -I tools/studio_sync.py /tmp/studio-sync --files src/client/Hud.luau   # only what changed
```
It writes `chunkN.luau` files of about 40 KB, comment lines removed, init files before their children.

## 3. Send each chunk
Read each chunk file and pass its whole text as `code` to `execute_luau` with `datamodel_type: "Edit"`. It returns `ok chunkN: <files>`.
Send chunks in order (shared, then server, then client). Re-send only changed files on later rounds.

## 4. Play test
- `start_stop_play` (true), then `get_console_output`: expect `[Server] all services started` and only the DataStore memory-fallback warning.
- Drive the game with the Studio MCP mouse and keyboard input tools: tap the main button, buy an upgrade, open and close each window.
- Read state with `execute_luau` in the Client or Server datamodel by inspecting `PlayerGui`, `Players.<p>.leaderstats` and player attributes.
- `screen_capture` with `datamodel_type: "Client"` for a screenshot.
- Always `start_stop_play` (false) at the end.

## Gotchas
- `execute_luau` runs in its own Luau VM: `require` of a game module returns a *fresh copy* with empty state. Inspect instances instead of calling service functions.
- To test late-game quickly you may set a test player's currency on the Server; say in your report that you did.
- Keep each chunk under ~40 KB; Studio freezes while a chunk runs.
- Write findings to `docs/production/playtest-<date>.md`.
