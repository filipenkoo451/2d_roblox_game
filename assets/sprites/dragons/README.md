# Dragon sprites

One static sprite per dragon. Animation is done in-engine with tweens (idle bob, squash and stretch on attack, white flash and knockback on hit), not with frame sheets.

| Rule | Value |
|---|---|
| Frame | 128 x 128 px PNG, transparent background |
| Pose | Side view, facing right, feet on the bottom row |
| Colours | At most 32 |
| Display | Draw at a whole-number scale with `ResampleMode = Pixelated` |

Source: Gemini-model images (1024 px), read back at one colour per art-grid cell, magenta removed, palette cut to 32. Each sprite has a white `_flash` silhouette for the hit flash. Roster and looks: `docs/design/dragons/world1-roster.md`.

| File | Dragon | Size of dragon |
|---|---|---|
| `dragon_ember.png` | Emberling (Fire starter) | 98 x 99 px |
| `dragon_frostnip.png` | Frostnip (Frost starter) | 84 x 85 px |
| `dragon_sproutwing.png` | Sproutwing (Nature starter) | 82 x 80 px |
| `dragon_mossling.png` | Mossling (Common, Nature) | 91 x 69 px |
| `dragon_cinderpup.png` | Cinderpup (Common, Fire) | 84 x 81 px |
| `dragon_clovertail.png` | Clovertail (Uncommon, Nature) | 86 x 82 px |
| `dragon_hearthscale.png` | Hearthscale (Uncommon, Fire) | 93 x 79 px |
| `dragon_bramblefang.png` | Bramblefang (Rare, Nature) | 94 x 82 px |
| `dragon_sunpetal.png` | Sunpetal (Epic, Nature) | 86 x 75 px |
| `dragon_blazehorn.png` | Blazehorn (Legendary, Fire) | 93 x 90 px |
