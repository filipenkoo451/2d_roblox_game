# Dragon config: table shape for Logic

`src/shared/Config/Dragons.luau` (owned by Dragon design) lists every dragon. Logic reads it; Dragon design only adds or retunes entries after this first version.

## What it exports

| Field | Meaning |
|---|---|
| `Dragons.List[id]` | One `Dragon`: `id`, `displayName`, `rarity`, `element`, `role`, `world` (0 = starter only), `color`, `baseHp`, `basePower`, `attackInterval`, `ultimate { name, target, multiplier }` |
| `Dragons.Rarity[rarity]` | `statMultiplier`, `gearSlots`, `hatchSeconds` (design doc 4.1) |
| `Dragons.StarterIds` | `{ "Ember", "Frostnip", "Sproutwing" }` |
| `Dragons.baseStats(id)` | HP and Power at level 1, 0 stars, rarity multiplier applied |
| `Dragons.elementMultiplier(a, d)` | 1.25 strong, 0.85 weak, else 1 (design doc 4.2) |
| `Dragons.pool(world, rarity)` | Sorted ids of that world's egg pool at that rarity |

`id` is also the key in `SpriteSheets.luau` and the sprite file name (`dragon_<lowercase id>.png`).

## Ultimate targets

- `Single`: one enemy, `multiplier` x Power.
- `AOE`: every enemy, `multiplier` x Power.
- `Heal`: heals each living dragon for `multiplier` x its max HP.
- `Shield`: gives each living dragon a shield of `multiplier` x its max HP that soaks damage until it breaks or 8 seconds pass.

## Base numbers by role (before rarity)

| Role | HP | Power | Attack interval |
|---|---|---|---|
| Striker | 95 to 105 | 12 to 13 | 0.85 to 0.9 s |
| Breath | 115 to 125 | 10 to 11 | 1.0 to 1.1 s |
| Guardian | 210 to 230 | 5 to 6 | 1.1 to 1.2 s |
| Mystic | 115 to 140 | 7 to 8 | 1.0 s |

These are first-pass numbers for the playable slice; the economy designer retunes them.
