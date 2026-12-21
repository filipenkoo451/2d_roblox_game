# The 8 worlds

Names, story lines, elements, colours and scrolling live in `src/shared/Config/Worlds.luau`. This page is the design behind them. Mobs and bosses are in `docs/design/enemies/roster.md`.

## The story, one world at a time

The dragons vanished one night, and only eggs were left. Each world gives one piece of the answer, told in two short mentor lines: one when you arrive, one after the world boss.

| # | World | What you learn |
|---|---|---|
| 1 | Greenvale Meadows | The nests are empty, but eggs are turning up again |
| 2 | Frostfang Peaks | Keepers froze their eggs to hide them from a hunter |
| 3 | Emberforge Hell | The dragons were being armed for a war |
| 4 | Tidecrown Depths | A dragon queen sank her palace to keep something out |
| 5 | Crystal Fae Woods | On one night, every egg in the world went silent |
| 6 | Storm Spires | The dragons made their last stand here |
| 7 | Skyhaven Heaven | The guardians were holding a door shut |
| 8 | The Void Rift | The thing behind the door eats eggs before they hatch |

## The look

Every world has the same layout, so fights read the same everywhere: open sky at the top (the HUD sits there), three or four big landmarks in the middle, and plain ground from 68% of the height down, where the squad stands. Something in every scene points back to the dragons: an egg, a statue or their bones.

| # | World | Landmarks | Drifting pixels |
|---|---|---|---|
| 1 | Greenvale Meadows | windmill, hatchery barn, cottages; sleeping stone dragons on the hills | pollen |
| 2 | Frostfang Peaks | keeper lodge, frozen egg arch, watchtower; aurora | snow |
| 3 | Emberforge Hell | great forge, giant anvil, chained pillars, dragon-rib gate; lava rivers | rising embers |
| 4 | Tidecrown Depths | sunken temple, clam with a pearl egg, coral tower | bubbles |
| 5 | Crystal Fae Woods | mushroom house, crystal cluster, hollow nest tree | fairy lights |
| 6 | Storm Spires | copper lightning tower, wind temple, dragon-head statue | rain, lightning flashes |
| 7 | Skyhaven Heaven | golden gates, domed egg shrine, fountain | gold motes |
| 8 | The Void Rift | broken rune gate, stone dragon skull, cracked egg altar | void sparks |

## How a background is built

1. `source/world<N>_scene.png` is the full picture, 480 x 270. `_far` is the same picture with only the sky and distance. `_near` is the rest on a flat key colour (magenta, or green for the Void Rift). They were drawn with Gemini from our own prompts, then read back at one colour per art pixel.
2. `python3 assets/backgrounds/build_backgrounds.py` cuts out the near layer, lines the ground up, and puts each layer next to its mirror image. The result is 960 x 270, repeats with no seam, and fits Roblox's 1024 px limit.
3. The two finished files are uploaded to Roblox, and their ids go in `Worlds.luau` (`far` and `near`).

The far layer scrolls at 12 to 20% of the ground's speed. Pictures are never re-coloured or smoothed, and always drawn with `ResampleMode = Pixelated`.

## Adding a world

Add the three source pictures, a line in `build_backgrounds.py`, an entry in `Worlds.luau`, and the mobs and bosses with the same world number.
