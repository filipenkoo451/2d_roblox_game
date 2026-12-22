# Attack effects

The reference clips sell every fight with its ultimates: a banner, the sky goes dark, something huge fills the screen, one giant number. This is our version, one look per element, all our own designs.

Numbers and timing: `src/shared/Config/Effects.luau`. Player: `src/client/EffectPlayer.luau`. Pictures: `assets/sprites/effects/`.

## Rules

- **Fighters stay readable.** The background darkens behind them, and hero pictures that stay on screen are drawn behind them.
- **Fast.** A full ultimate lasts 1.4 to 1.6 s and hits after 0.4 to 0.9 s. The fight never stops for it.
- **Not all at once.** One full-screen ultimate every 4 s. The others play a 0.65 s short version on their target. Boss specials always play in full.
- **Easy on the eyes.** At most two colour flashes a second, never at full strength.
- **Phone first.** At most 40 effect pictures on screen, all reused. Pixels stay whole and square.

## The set for each element

| Element | Shot (basic attack) | Burst (hit) | Hero (fills the screen) | Rise (marches across the ground) |
|---|---|---|---|---|
| **Fire**: Meteor | Fireball with a flame tail | Orange blast ring, sparks, smoke | A burning meteor shaped like a dragon skull, dropping from the top left | Fire geyser |
| **Frost**: Frozen Star | Ice shard, spinning | Shattering ice, snow puff | A giant many-pointed ice crystal star, a pale dragon eye frozen in the middle | Cluster of ice spikes |
| **Nature**: World Bloom | Spinning leaf blade | Leaves and petals thrown outward | A colossal glowing flower opening behind the enemies | Thorned root tearing out of the soil |
| **Storm**: Sky Serpent | Ball of lightning | Forked yellow and violet sparks | A dragon made of thundercloud with lightning in its body, crossing the sky | Thick lightning bolt with a ground splash |
| **Light**: Judgement | Golden feather dart | Star flare with rays | A golden sun seal with turning rings and rays | Pillar of light with feathers |
| **Shadow**: Devouring Star | Void orb with a violet rim | Black splash with violet cracks | A black hole with a bright violet disc and an eye in the dark | Clawed void hand reaching up |

**Support ultimates** are drawn in white and grey and tinted with the dragon's element: `HealBloom` (a ring of rising sparkles, 4 frames) and `ShieldDome` (one giant ring of dragon scales that opens behind the squad).

**World and secret boss special:** `BossSigil`, a huge burning dragon-claw seal, turns behind the boss for 0.45 s as a warning. Then the boss's element ultimate hits the squad from the right, darker and with more shaking. Elites and single-target skills use the short version.

## Pictures

| Name | Frame | Frames | How many |
|---|---|---|---|
| `fx_<element>_shot.png` | 64 px | 1 | 6 |
| `fx_<element>_burst.png` | 128 px | 4, in a 2 x 2 sheet (256 px) | 6 |
| `fx_<element>_rise.png` | 256 px | 1 | 6 |
| `fx_<element>_hero.png` | 256 px | 1 | 6 |
| `fx_heal_bloom.png` | 128 px | 4, in a 2 x 2 sheet (256 px) | 1 |
| `fx_shield_dome.png` | 256 px | 1 | 1 |
| `fx_boss_sigil.png` | 256 px | 1 | 1 |

All 27 were drawn with Gemini on 2026-12-22. Shots fly to the right. Rises stand on the bottom row of their frame. Same art style and pixel size as the enemies.

The key in `Effects.Images` is the file name without `fx_` and underscores: `fx_fire_hero.png` is `FireHero`.
