# Rarity visuals: one clear step per rarity

Filip's rule (2026-12-21): Common to Rare keep the cute starter style. Epic and up must look "wow": bigger, grander, and with effects. Each rarity adds something the one below doesn't have, so players can tell a rarity at a glance.

| Rarity | Frame | Body | Built into the sprite | Effect layers the game animates |
|---|---|---|---|---|
| Common | 128 | Round baby cub, simple shapes | Nothing extra | None |
| Uncommon | 128 | Cub with one themed feature (clover, cobblestones) | Nothing extra | None |
| Rare | 128 | Cub with 2 to 3 themed features | Small glowing details (lava cracks, ice runes) | None |
| Epic | 128 | Juvenile: longer neck, spread wings, ornaments | Glowing markings and element details | Purple aura ring (`_aura`), slow pulse |
| Legendary | 192 | Adult, heroic pose, armour or crown, wings wide | Bright glowing parts (molten horns, gold plates) | Gold aura, rising sparkles, ground glow |
| Mythic | 192 | Majestic elder, body partly made of its element (fire mane, ice crystal wings, living tree) | Strong inner glow, element pieces | Red-and-element aura, orbiting element particles, ground glow |
| Secret | 192 | Celestial or cosmic dragon, unlike any other (starfield body, halo, glass or golden statue) | Starfield or prism body | Rainbow-cycling aura, star particles, light rays behind |

## Files per dragon

- `dragon_<id>.png`: the dragon, transparent, feet on the bottom row, facing right. 128 x 128 up to Epic, 192 x 192 for Legendary and up.
- `dragon_<id>_flash.png`: white silhouette for the hit flash.
- `dragon_<id>_aura.png` (Epic and up): pixel rings around the silhouette in the rarity colour, same frame size. The game draws it behind the dragon and pulses its transparency and scale.
- Particles (sparkles, embers, snowflakes, stars) are small shared sprites in `assets/sprites/fx/`, spawned and moved by code.

## Rarity colours for auras

Epic `#B060FF`, Legendary `#FFC828`, Mythic `#FF3C3C` mixed with the element colour, Secret cycles through the rainbow.

## Prompt add-ons per rarity

Use the base template from `/mnt/project-files/tools/sprites/README.md`, then add:

- **Epic:** "juvenile dragon, longer neck and legs, wings half spread, ornate details, glowing element markings, about 110 pixels tall".
- **Legendary:** "majestic adult dragon in a heroic pose, wings spread wide, ornate armour or crown, bright glowing parts, very detailed, about 170 pixels tall, larger canvas".
- **Mythic:** "awe-inspiring ancient elder dragon whose body is partly made of <element>, strong inner glow, extremely detailed, about 170 pixels tall".
- **Secret:** "one-of-a-kind celestial dragon, <starfield / prism / golden statue> body, halo, extremely detailed, about 170 pixels tall".

Never draw the aura or particles into the sprite: keep them as separate layers so the game can animate them.

## How the detail step is made (2026-12-22)

Gemini draws on an art grid of about 10.25 px in a 1024 px image, with real detail down to half that (5.125 px).

- Common to Rare: read at 10.25 px per pixel, so about 80 to 95 px tall cubs.
- Epic: read at 7 px per pixel, so about 120 px wide in the 128 frame, with visibly finer detail than the cubs.
- Legendary, Mythic, Secret: read at 5.125 px per pixel, so about 180 px in the 192 frame, twice the cubs' size and detail.

Secret auras are white so the game can tint them through the rainbow with `ImageColor3`.
