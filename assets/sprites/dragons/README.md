# Dragon sprites

One static sprite per dragon. Animation is done in-engine with tweens (idle bob, squash and stretch on attack, white flash and knockback on hit), not with frame sheets.

| Rule | Value |
|---|---|
| Frame | 128 x 128 px PNG, transparent background |
| Pose | Side view, facing right, feet on the bottom row |
| Colours | At most 32 |
| Display | Draw at a whole-number scale with `ResampleMode = Pixelated` |

Source: Gemini image (1024 px, 8 px art grid), read back at one colour per grid cell, magenta removed, palette cut to 32.

| File | Dragon | Size of dragon |
|---|---|---|
| `dragon_ember.png` | Emberling (Fire starter) | 98 x 99 px |
