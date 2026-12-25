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

| # | World | Landmarks | What moves |
|---|---|---|---|
| 1 | Greenvale Meadows | windmill, hatchery barn, cottages; sleeping stone dragons on the hills | petals, leaves, slow clouds |
| 2 | Frostfang Peaks | keeper lodge, frozen egg arch, watchtower; aurora | snow |
| 3 | Emberforge Hell | great forge, giant anvil, chained pillars, dragon-rib gate; lava rivers | rising embers and ash |
| 4 | Tidecrown Depths | sunken temple, clam with a pearl egg, coral tower | bubbles, passing fish |
| 5 | Crystal Fae Woods | mushroom house, crystal cluster, hollow nest tree | fairy lights, petals |
| 6 | Storm Spires | copper lightning tower, wind temple, dragon-head statue | rain, dark clouds, lightning flashes |
| 7 | Skyhaven Heaven | golden gates, domed egg shrine, fountain | feathers, gold sparkles, slow clouds |
| 8 | The Void Rift | broken rune gate, stone dragon skull, cracked egg altar | rising crystal shards, void sparks |

## How a background is built

1. `source/world<N>_scene.png` is the full picture, 480 x 270. `_far` is the same picture with only the sky and distance. `_near` is the rest on a flat key colour (magenta, or green for the Void Rift). They were drawn with Gemini from our own prompts, then read back at one colour per art pixel.
2. `python3 assets/backgrounds/build_backgrounds.py` cuts out the near layer, lines the ground up, and puts each layer next to its mirror image. The result is 960 x 270, repeats with no seam, and fits Roblox's 1024 px limit.
3. The two finished files are uploaded to Roblox, and their ids go in `Worlds.luau` (`far` and `near`).

The far layer scrolls at 12 to 20% of the ground's speed. Pictures are never re-coloured or smoothed, and always drawn with `ResampleMode = Pixelated`.

## What moves

`src/shared/Config/Ambient.luau` says what is in the air of each world. `src/client/Background.luau` draws it.

- **Small things** (petals, snow, embers, bubbles): at most 30 per world. Every third one is drawn twice as big, so it looks closer.
- **Drifters** (clouds, fish): at most 5 per world, between the far and the near layer, so they pass behind the buildings.
- **Travelling:** 12 columns in the new world's colour rise over the screen and carry on upwards, about 1.2 seconds in all. The world a player joins in just appears.
- **Cost:** labels are reused from world to world, and things move in whole art pixels, so most of them don't change on most frames.
- **Low setting:** `Background.setAmbient(false)` turns off the small things, the drifters, the lightning and the columns. Travelling is then a plain fade. It starts off for players who asked their device for less motion.

The pictures are one sheet, `assets/backgrounds/ambient/ambient.png`, made by `build_ambient.py` in the same folder. They are white and grey, and each world tints them.

After a change, run `lune run docs/design/worlds/ambient-check`.

## Christmas look

While the winter event runs, every world and arena gets snow on roofs and ground, light strings, wreaths, fir trees, candy canes, presents, snowmen and a snow sculpture of one of its own dragons. Emberforge has stockings over the forge, and stone dragons wear Santa hats. Everything stands along the walls, so the ground in front stays calm for the fight. `src/shared/Config/Winter.luau` holds the numbers.

- **Picture:** one see-through layer per place over the near layer, `assets/backgrounds/winter/`, made by `build_winter.py` in that folder from our own art. An empty id means it isn't uploaded yet: then only the snow falls and the tint shows. The bulbs that glow are listed in `Winter.Places`; the script prints them.
- **Falling snow:** 12 small flakes behind the buildings, 18 behind the dragons, and 14 in front of the fight (`src/client/UI/Snow.luau`). Not more than 44 in all. Frostfang has its own snow already, and over Storm Spires it replaces the rain.
- **On and off:** `Background.setWinter(on)`. `Snow.luau` calls it when the season starts and ends. On the low setting the picture and the tint stay, and nothing falls or glows.

## Special places

`src/shared/Config/Arenas.luau` holds them.

| Where | Look | How it is made |
|---|---|---|
| Server world boss | ruined temple above the clouds at dusk, two dragon statues with braziers, a ring of old portals | its own far and near layer, `arena_worldboss` |
| Boss Rush | sandstone stadium at night, iron gate under a golden dragon head | its own far and near layer, `arena_bossrush` |
| Secret boss | the world it appears in goes dark and violet, with rising sparks | the world's own layers, tinted in code |
| Summon | dark temple with a rune platform, dragon statues and purple crystals | one picture, `backdrop_altar`, 480 x 270 |
| Legendary or better egg | old dragon nest in a cave, under a ray of light | one picture, `backdrop_rarehatch`, 480 x 270, in greys so the UI can tint it by rarity |

`Background.setArena(name)` draws an arena in place of the world, behind the same curtain. `Arenas.forFight(bossTier, mode)` picks the name. An arena without uploaded pictures is skipped, and the fight stays in the ordinary world. The two backdrops belong to UI screens. Their middle is dark and calm, for the dragon and the text.

## Adding a world

Add the three source pictures, a line in `build_backgrounds.py`, an entry in `Worlds.luau` and one in `Ambient.luau`, and the mobs and bosses with the same world number.
