# Dragon roster: starters and World 1 (Greenvale Meadows)

World 1 leans Nature and Fire (`docs/game-design.md`, section 7). Sprites are in `assets/sprites/dragons/`, one 128 x 128 still per dragon plus a white `_flash` silhouette for the hit flash. All are Hatchling stage.

## Starters (all Rare, pick 1 of 3)

| Dragon | Element | Role | Look |
|---|---|---|---|
| Emberling | Fire | Striker | Crimson cub, charcoal horns with lava cracks, spade tail |
| Frostnip | Frost | Guardian | Ice-blue cub, navy horns with cyan ice cracks, icicle spade tail |
| Sproutwing | Nature | Mystic | Leaf-green cub, twig antlers with a pink bud, leaf wings and tail tip |

## World 1 egg pool

| Dragon | Rarity | Element | Role | Look |
|---|---|---|---|---|
| Mossling | Common | Nature | Guardian | Round wingless cub, moss and mushrooms on its back |
| Cinderpup | Common | Fire | Striker | Charcoal pup with glowing orange speckles and frills |
| Clovertail | Uncommon | Nature | Mystic | Mint cub, butterfly wings, four-leaf clover tail |
| Hearthscale | Uncommon | Fire | Guardian | Brick-red cub with glowing cobblestone armour, stone club tail |
| Bramblefang | Rare | Nature | Striker | Dark-green cub wrapped in thorny vines with berries |
| Sunpetal | Epic | Nature | Breath | Golden cub with a sunflower-petal mane and flower tail |
| Blazehorn | Legendary | Fire | Breath | Tall crimson-and-gold dragon, molten golden horns, blazing wings |
| Pyrecrest | Mythic | Fire | Mystic | Not drawn yet: towering phoenix-dragon with a mane and wings of living flame feathers. The tutorial Mythic egg |
| Goldenroot | Secret | Nature | Breath | Not drawn yet: ancient living gold-statue dragon overgrown with roots and flowers. Hatches from fragments of the World 1 secret boss of the same name (`docs/design/enemies/roster.md`) |

Higher rarities look grander: Commons are round and simple, Epic adds ornament, Legendary and up are taller with armour and big wings.

## How the sprites are made

1. Figma's image tool (model `gemini-3.1-flash-image`) draws the dragon at 1024 px on magenta. The prompts in this folder's history follow one template: chubby cub, big head and eyes, strict side profile facing right, 1 px dark outline, top-left light, about 100 px tall on an even pixel grid.
2. The art grid is measured (about 10.25 px per art pixel), then each cell is read back as one pixel, so nothing thin is lost.
3. Magenta and stray bits (sparkles, smoke) are removed, the palette is cut to 32 colours, and the dragon is placed on a 128 x 128 frame with its feet on the bottom row.

## Starter Pack

The Starter Pack's Epic is **Sunpetal** (picked 2026-12-21).

## Secret dragons

Each world's Secret dragon is that world's secret boss (an ancient lost dragon) and takes its name and look, drawn as a dragon facing right: Goldenroot, Borealyx, Vulkarra, Thalassor and the rest in `docs/design/enemies/roster.md`.
