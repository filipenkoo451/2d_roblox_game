# Tests

These run the game's real server code outside Roblox, on a fake clock, in a few seconds. They need [Lune](https://github.com/lune-org/lune) 0.10.4. Run from the repo root:

- `lune run tests/run`: every test. Exits 1 if one fails.
- `lune run tests/sim/progression 24 1`: how far a player gets in 24 hours at 1x speed, tapping "level up all" every minute (a third number changes that, 0 is never).
- `lune run tests/sim/newplayer 30 1 all 12`: the first 30 minutes of a player who does what the tutorial says, 12 runs per starter. A fifth number sets the seconds between "level up all" taps (0 is never).

Every PR that touches `src/server` or `src/shared` should pass `tests/run` before it merges.

- `lib/FakeRoblox.luau` loads `src/` the way `default.project.json` lays it out and fakes the Roblox APIs the server uses, with ordered stores for leaderboards and friends (`world.befriend("A", "B")`). If new code uses an API it doesn't know, the test fails and names it.
- `specs/` holds the tests. `test(...)` must pass. `knownBug("BUG-001", ...)` marks an open bug from `docs/production/bugs.md`, so it doesn't fail the run.

GitHub also type-checks all of `src/` with luau-lsp 1.63.0 on every PR (the commands are in `.github/workflows/tests.yml`). It must report nothing.

The tests don't cover the client (drawing, buttons, phone layout). That is checked by playing in Studio.
