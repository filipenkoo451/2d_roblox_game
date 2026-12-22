# Pets

Small companions that sit by the squad and give everyone a buff (`docs/game-design.md`, section 7). All numbers and names are in `src/shared/Config/Pets.luau`. Check them with `lune run docs/design/pets/pets-check`.

## The 16 pets

Fairies and baby wyverns come back at every few rarities, each time grander, so players see a Leaf Fairy early and know there is a Moon Fairy Queen to chase.

| Rarity | Chance per egg | Pets and their buff |
|---|---|---|
| Common | 55% | Cloud Puff +2% speed, Cinder Kitten +2% power, Barn Owlet +5% egg find |
| Uncommon | 27% | Leaf Fairy +6% Gold, Moss Wyvern +3% power, Crystal Beetle +8% egg find |
| Rare | 12% | Fire Sprite +4% power, Tide Newt +4% speed, Lantern Moth +8% Gold |
| Epic | 4.4% | Frost Fairy +6% speed, Amethyst Wyvern +6% power |
| Legendary | 1.25% | Storm Wyvern +9% speed, Gilded Gryphlet +18% Gold |
| Mythic | 0.30% | Pyre Phoenix +13% power, Moon Fairy Queen +30% egg find |
| Secret | 0.05% | Cosmic Wyvern +20% power |

Pets of the same rarity are equally likely.

## Rules

- **Slots:** the first slot and the Pet Nest open on reaching wave 20, the second after beating world 1's boss (wave 50) and the third after world 3's boss (wave 150).
- **Golden:** 5 of the same pet merge into its golden version, with 1.5x the buff. There is nothing above golden.
- **One of each:** the same pet can't be equipped twice, golden or not.
- **Adding up:** equal buffs are added together. Gold multiplies with the VIP bonus. Egg find multiplies the egg chance per kill, so 1.5% with +30% becomes 1.95%.
- **Pet eggs cost Gold only**, never Gems or Robux. Gold isn't sold, so a pet egg is not a paid random item. The odds are shown anyway.

## Why these sizes

- **Damage.** The pacing plan allows about 100x at wave 400 from everything except levels. Rarity gives 6x, five stars 2x and gear about 5x, which leaves about 1.7x. The best three golden pets give 1.70x, and the check fails above 1.75x.
- **Gold.** The best three golden Gold pets give +48%. Wearing them means giving up the damage pets.
- **Price.** An egg costs 700 normal kills' worth of Gold at the player's best wave, so it stays the same effort all game. Gear upgrades run out of Gear Essence long before Gold, so nearly all Gold goes to pet eggs. If dragon levels ever cost Gold, lower `EGG_COST_KILLS` again.

Average days until the first pet of each rarity:

| Player | Eggs a day | Legendary | Mythic | Secret |
|---|---|---|---|---|
| Casual (0.5 h a day) | 14 | 6 | 24 | 143 |
| Regular (1.5 h a day) | 23 | 3 to 4 | 14 | 87 |
| Hardcore (4 h a day) | 46 | 2 | 7 | 43 |

The regular player's 23 eggs a day come from the monetization chat's simulation of the real server code (`docs/design/monetization/progression.md`). The other two are scaled from it by play time. None of this is from a play-test.

## Look

Same 16-bit style and pixel scale as the dragons, facing right. The higher the rarity, the bigger the pet and the busier its outline: Commons are small, round and plain; Epics carry crystals or ice; Legendary and up are full of lightning, gold, fire, moonlight or stars.

- `assets/sprites/pets/pets.png` and `pets_golden.png`: 512 x 512, 4 x 4 cells of 128 px, in the order of `Pets.List`. The golden sheet has the same layout.
- The first eight pets fit in 80 px, the Lantern Moth in 96 px, and Epic and up in 128 px. `Pets.frame(pet)` gives the part of the sheet to show.
- In a slot smaller than the pet, use `ResampleMode.Default`. `Pixelated` drops pixels when it shrinks.
- `source/` holds the two Gemini pictures. `python3 assets/sprites/pets/build_pets.py` packs them and makes the golden versions.

### Prompts

Two images in one Gemini chat, two rows of four each: the first eight on flat magenta (two of them are green), the last eight on flat green. Shared ending:

> 16-bit SNES-style pixel art, 3 to 4 shades per colour with light dithering, 1-pixel dark coloured outline, light from the top left, big visible even pixels, crisp hard pixel edges, no anti-aliasing, no blur. Solid flat background everywhere, no glow or shadow on the background, no ground, wide empty gaps between pets and between the rows. No text, no frames, no borders, no numbers.

For the second image: "They are the rare and spectacular ones, so each is bigger, more detailed and with a wilder silhouette than before, and the last three are jaw-dropping."
