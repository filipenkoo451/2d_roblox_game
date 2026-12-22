# Egg and gear pictures

What each egg and gear icon looks like. Rarities, slots and numbers are in `docs/game-design.md` (4.1 and 5). The pictures have no frame, glow or rarity border: the UI draws those.

## Sheets

One row per sheet item, one column per rarity, in this order: Common, Uncommon, Rare, Epic, Legendary, Mythic, Secret. Backgrounds are see-through. The GUI shows eggs at 64 px in the nests and 128 px when they hatch, and gear at 64 px: at 32 px the rarity details turn to mush.

| File | Frame | Rows, top to bottom |
|---|---|---|
| `assets/sprites/eggs/eggs.png` | 64 x 64 | whole, cracked, hatching |
| `assets/sprites/gear/gear.png` | 64 x 64 | claws, helm, armor, wings, tail, saddle, charm |

An egg's base sits at the same spot in all three rows, so the hatch animation doesn't jump.

## How rarity shows

The shape gets bigger and busier with each step, so the tier reads even without colour.

| Rarity | Egg | Gear material |
|---|---|---|
| Common | plain grey speckled stone | worn brown leather, dull iron, rope stitching |
| Uncommon | green, overlapping leaf scales | green-dyed leather, bronze trim, small leaf shapes |
| Rare | blue, wave bands with a silver ring | polished blue steel, silver edges, one sapphire |
| Epic | purple, crystal points growing from the shell | dark violet metal, amethyst crystals sticking out |
| Legendary | gold plates around a glowing orange gem | ornate gold, sun shapes, big glowing orange gem |
| Mythic | black and crimson, lava cracks, small horns | black dragonbone and crimson scales, burning edges |
| Secret | midnight shell full of stars, rainbow rim, floating shards | starry midnight crystal, rainbow edges, pieces floating apart |

## Gear shapes

| Slot | Shape |
|---|---|
| Saddle | side view, high back, stirrup hanging down |
| Armor | dragon chest plate with neck guard, front view |
| Helm | open-faced dragon helm with horn holes, side view facing right |
| Claws | set of three claw blades on a wrist band |
| Tail | spiked ring ornament with a blade tip |
| Wings | one pair of wing guards, joined at the middle, front view |
| Charm | round pendant on a short chain |

## Prompts

Shared ending for both:

> 16-bit SNES-style pixel art, 3 to 4 shades per colour with light dithering, 1-pixel dark coloured outline, light from the top left, even pixel grid, crisp hard pixel edges, no anti-aliasing, no blur. Solid flat pure green #00FF00 background everywhere, no glow or shadow on the background, wide empty gaps between items, every item the same size and fully visible. No text, no frames, no borders, no numbers.

**Eggs** (first image, then "the same seven eggs, now with a zigzag crack and one shell piece missing" and "the same seven eggs, top half of the shell broken off, light and two small dragon eyes inside"):

> Create an image, wide 16:9: one row of exactly seven dragon eggs standing upright, evenly spaced, for a fantasy game. Left to right they go from plain to spectacular: [the seven egg looks above, in order].

**Gear** (claws had an image of their own; the other slots were drawn in pairs, "two rows of seven", helm with armor, wings with tail, saddle with charm, all in one chat so the materials match):

> Create an image, wide 16:9: one row of exactly seven versions of the same dragon [slot and shape], evenly spaced, for a fantasy game. Left to right they go from plain to spectacular: [the seven gear materials above, in order].

Green is the key colour because Epic and Secret are purple. The Uncommon tier uses a dark, bluish or olive green so it isn't cut out by mistake.

Sources are in `source/` next to each sheet. `python3 assets/sprites/gear/build_items.py` packs them.
