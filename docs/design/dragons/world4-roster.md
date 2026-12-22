# Dragon roster: World 4 (Tidecrown Depths)

World 4 leans Frost and Storm (`src/shared/Config/Worlds.luau`): a sunken dragon-queen palace. Common to Rare are cubs in the house style. Epic and up follow `rarity-visuals.md`, each with its own body shape and pose. Names and looks were checked against the World 4 enemies (`docs/design/enemies/roster.md`) so nothing overlaps.

Status: drawn (sprites with `_flash`, and `_aura` for Epic and up, in `assets/sprites/dragons/`) and in `src/shared/Config/Dragons.luau`. Raw Gemini pictures: `/mnt/project-files/art/dragons/raw_<id>.png`.

| Dragon | Rarity | Element | Role | Body and pose | Look |
|---|---|---|---|---|---|
| Foamfin | Common | Frost | Mystic | Cub, standing | Seafoam-green cub with fin-shaped ears, blowing a bubble |
| Clamcub | Common | Frost | Guardian | Cub, sitting | Pale blue cub with a scalloped clam-shell plate on its back like a shield |
| Sparkeel | Uncommon | Storm | Striker | Long eel-like cub, wriggling | Navy eel-shaped cub with glowing yellow electric spots and a fin crest |
| Coralhorn | Uncommon | Frost | Striker | Cub, charging | Teal cub with pink-orange coral antler horns and barnacle freckles |
| Pearlwhisk | Rare | Frost | Mystic | Cub, floating | White and aqua cub with long whiskers and a glowing pearl set in its forehead |
| Tidelash | Epic | Storm | Striker | Manta-ray shaped, gliding flat | Wide manta wing-fins with crackling lightning edges, whip tail, deep blue and white |
| Reefwarden | Legendary | Frost | Guardian | Giant four-legged sea turtle-dragon, slow walk | A living coral reef and sunken palace pillars grow on its huge shell-back, gold crown fragments, kelp beard |
| Maelstryx | Mythic | Storm | Breath | Three-headed sea hydra rising from a whirlpool | Three serpent heads with fin crests, storm-blue scales, a swirling water vortex around its body, lightning between the heads |
| Thalassor | Secret | Storm | Striker | Deep-sea angler dragon, lunging | The World 4 secret boss hatched: black-blue body with glowing lantern lures, torn translucent fins, bioluminescent spots, needle teeth |

## Config

| Dragon | baseHp | basePower | attackInterval | Ultimate |
|---|---|---|---|---|
| Foamfin | 110 | 7 | 1.0 | BUBBLE MEND, Heal x0.25 |
| Clamcub | 225 | 5 | 1.2 | CLAM SHUT, Shield x0.3 |
| Sparkeel | 95 | 12 | 0.85 | VOLT WRIGGLE, Single x7.5 |
| Coralhorn | 100 | 12 | 0.9 | CORAL RAM, Single x7.5 |
| Pearlwhisk | 120 | 8 | 1.0 | PEARL GLOW, Heal x0.35 |
| Tidelash | 105 | 15 | 0.8 | RIPTIDE LASH, Single x11 |
| Reefwarden | 280 | 7 | 1.2 | LIVING REEF, Shield x0.5 |
| Maelstryx | 125 | 12 | 1.0 | TRIPLE MAELSTROM, AOE x5.5 |
| Thalassor | 120 | 18 | 0.85 | LURE AND SNAP, Single x16 |

## Gemini prompts

Same starts and shared tail as `world3-roster.md`. One new Gemini chat per dragon. Keep pink and magenta out of the dragons (coral is "orange-peach").

- **Foamfin:** seafoam-green body, fin-shaped ears, small webbed wings, blowing a round bubble, happy eyes.
- **Clamcub:** pale blue body sitting down, a scalloped white clam-shell plate on its back like a shield, a tiny pearl on its tail.
- **Sparkeel:** long navy eel-shaped cub in a wriggle pose, glowing yellow electric spots, a fin crest, little sparks.
- **Coralhorn:** teal body in a charging pose, orange-peach coral antler horns, barnacle freckles, determined eyes.
- **Pearlwhisk:** white and aqua body floating, long flowing whiskers, a glowing pearl set in its forehead, tiny fin wings.
- **Tidelash (Epic):** manta-ray shaped dragon gliding flat, very wide wing-fins with crackling lightning along the edges, long whip tail with a barbed tip, deep blue back and white belly, glowing cyan eyes, water droplets, purple rim light.
- **Reefwarden (Legendary):** giant four-legged sea turtle-dragon walking slowly, a huge domed shell-back covered in a living coral reef with broken marble palace pillars and gold crown fragments, a kelp beard, ancient calm eyes, small fish around the reef, dramatic gold rim light.
- **Maelstryx (Mythic):** three-headed sea hydra rising from a swirling whirlpool of water, three long serpent necks with fin crests, storm-blue scales, lightning arcing between the heads, spray and foam, dramatic red rim light.
- **Thalassor (Secret):** deep-sea angler dragon lunging, black-blue body, two glowing lantern lures on stalks from its brow, torn translucent fins, rows of bioluminescent cyan spots, needle teeth, drifting deep-sea particles, radiant white rim light.
