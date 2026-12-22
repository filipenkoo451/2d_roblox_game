# Dragon roster: World 3 (Emberforge Hell)

World 3 leans Fire and Shadow (`src/shared/Config/Worlds.luau`): the old forge where dragon armour was made. Common to Rare are cubs in the house style. Epic and up follow `rarity-visuals.md`, and each one has its own body shape and pose, so no two top dragons share a silhouette. Names and looks were checked against the World 3 enemies (`docs/design/enemies/roster.md`) so nothing overlaps.

Status: drawn (sprites with `_flash`, and `_aura` for Epic and up, in `assets/sprites/dragons/`) and in `src/shared/Config/Dragons.luau`. Raw Gemini pictures: `/mnt/project-files/art/dragons/raw_<id>.png`.

| Dragon | Rarity | Element | Role | Body and pose | Look |
|---|---|---|---|---|---|
| Sootling | Common | Fire | Striker | Cub, standing | Round charcoal-grey cub with glowing orange cracks, puffs of soot from its nose |
| Rivetpup | Common | Fire | Guardian | Cub, sitting | Stocky rust-red cub with iron rivet studs on its back and a little iron helmet |
| Gloomwick | Uncommon | Shadow | Mystic | Cub, standing | Violet cub with a candle-wax drip crest and a purple flame on its tail tip |
| Hexhorn | Uncommon | Shadow | Striker | Cub, pouncing | Black cub with curling violet horns and glowing rune marks on its cheeks |
| Forgeling | Rare | Fire | Guardian | Cub, standing | Copper-orange cub in a small forged chest plate and riveted helmet with an anvil crest, hammer-head tail |
| Obsidrake | Epic | Shadow | Striker | Panther-like quadruped, mid-pounce | Black obsidian-glass dragon with molten cracks all over, spiked crest, swept-back horns, lava-veined bat wings |
| Crucibrax | Legendary | Fire | Guardian | Huge wingless four-legged siege beast, side-on stride | Walking forge: a glowing furnace built into its back with chimney horns pouring sparks, riveted armour plates, gold trim |
| Umbravex | Mythic | Shadow | Striker | Diving wyvern with three pairs of wings | Black and purple dragon wreathed in black fire, six tattered shadow wings, glowing violet runes, red eyes |
| Vulkarra | Secret | Fire | Breath | Wingless wyrm, rearing up like a cobra from its coils | The World 3 secret boss hatched: obsidian scales with lava pouring between them, molten mane, magma dripping from its jaws |

## Config

Same stat ranges as World 2 per role and rarity.

| Dragon | baseHp | basePower | attackInterval | Ultimate |
|---|---|---|---|---|
| Sootling | 95 | 12 | 0.9 | SOOT SNAP, Single x7 |
| Rivetpup | 220 | 5 | 1.2 | IRON HUDDLE, Shield x0.3 |
| Gloomwick | 115 | 7 | 1.0 | CANDLE VIGIL, Heal x0.3 |
| Hexhorn | 100 | 12 | 0.9 | HEX RUSH, Single x7.5 |
| Forgeling | 240 | 6 | 1.15 | TEMPERED GUARD, Shield x0.4 |
| Obsidrake | 105 | 15 | 0.8 | GLASS FANG, Single x11 |
| Crucibrax | 270 | 7 | 1.15 | FURNACE HEART, Shield x0.5 |
| Umbravex | 115 | 17 | 0.8 | SIXFOLD ECLIPSE, Single x15 |
| Vulkarra | 130 | 13 | 1.0 | MAGMA TIDE, AOE x6 |

## Gemini prompts

Every prompt ends with the shared tail: `Very detailed pixel art with clean dark outlines, limited palette, crisp hard pixels, no anti-aliasing, no blur. Full body visible, centred, single character only, on a flat solid magenta #FF00FF background, no ground, no shadow, no text.` Cubs start with `Create a square image: 16-bit SNES-era pixel art sprite of a cute chibi baby dragon cub, big head, big shiny eyes, side view facing RIGHT,` and the top tiers with `Create a square image: 16-bit SNES-era pixel art sprite of an original <RARITY> dragon,`. One new Gemini chat per dragon.

- **Sootling:** round charcoal-grey body with glowing orange lava cracks, tiny wings, puffs of soot from its nostrils, cheeky grin.
- **Rivetpup:** stocky rust-red body sitting down, rows of iron rivet studs along its back, a small dented iron helmet, stubby tail.
- **Gloomwick:** violet body, a crest shaped like dripping candle wax, a little purple flame burning on its tail tip, sleepy wise eyes.
- **Hexhorn:** black body in a pounce pose, curling violet horns, glowing purple rune marks on its cheeks and wings.
- **Forgeling:** orange body standing proud, a small forged steel chest plate and helmet with rivets, tail ending in a hammer head.
- **Obsidrake (Epic):** sleek panther-like four-legged dragon in a low prowling crouch, black obsidian-glass scales with bright molten cracks along its spine, swept-back horns, small folded wings, glowing amber eyes, purple rim light.
- **Crucibrax (Legendary):** huge wingless four-legged siege dragon mid-stride, a glowing blacksmith furnace built into its back, two chimney horns pouring sparks and smoke, heavy riveted iron armour plates with gold trim, molten glow from its mouth and chest grille, dramatic gold rim light.
- **Umbravex (Mythic):** diving wyvern with three pairs of tattered black shadow wings, body wreathed in black fire, glowing violet runes along its body, burning red eyes, trailing shadow smoke, dramatic red rim light.
- **Vulkarra (Secret):** wingless serpentine wyrm rearing up like a cobra from its own coils, obsidian scales with bright lava pouring between them, a molten flowing mane, magma dripping from its open jaws, embers swirling around it, radiant white rim light.
