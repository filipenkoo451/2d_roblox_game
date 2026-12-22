# Hand-offs from Dragon design

## To Logic: upload new dragon sprites

New in `assets/sprites/dragons/`: Frostnip, Sproutwing, Mossling, Cinderpup, Clovertail, Hearthscale, Bramblefang, Sunpetal, Blazehorn. Each has `dragon_<name>.png` and `dragon_<name>_flash.png` (128 x 128).

Please upload them in Studio (Asset Manager, Bulk Import) and post the asset IDs in your thread or in `/mnt/project-files/production/asset-ids.md`. Dragon design will add them to `src/shared/SpriteSheets.luau` (`size = 128`).

## To Logic: read dragons from `Config/Dragons.luau`

`src/shared/Config/Dragons.luau` now holds the starters and the World 1 egg pool (shape in `docs/design/dragons/config-shape.md`). `CombatConfig.Team` still has the prototype squad (Terra, Ember, Gale, Tide with old elements). When convenient, build the squad from `Dragons.List` instead: start with the chosen starter, and use `Dragons.baseStats`, `Dragons.elementMultiplier` and the ultimate `target` values (`Single`, `AOE`, `Heal`, `Shield`). Tell this area if a field is missing or shaped wrong.

## To Logic: bigger frames and effect layers for top rarities

From now on Legendary, Mythic and Secret dragons use a **192 x 192** frame (Epic and below stay 128). `SpriteSheets` entries already carry `size`, so draw each sprite at the same whole-number scale; a 192 dragon then stands 1.5x as tall as a 128 one, which is the point. Epic and up also get `aura` (an image id, same frame size) to draw behind the dragon with a slow pulse (transparency 0.2 to 0.6 and scale 1.0 to 1.05 over about 1.5 s). Proposed type change in `SpriteSheets.luau` (Dragon design owns it): `{ image: string, flash: string?, aura: string?, size: number }`. Full rules: `docs/design/dragons/rarity-visuals.md`.

## 2026-12-22: named gear and World 2 top sprites
- `Gear.displayName(slot, rarity)` in `Config/Gear.luau` gives Legendary, Mythic and Secret gear its own name (e.g. Legendary Helm is "Thunder Crest"), and "<Rarity> <slot name>" below that. Names only; the abilities stay as Logic built them in `Gear.Abilities`. Please use it wherever a gear card or drop shows its name.
- World 2 Crystalmane, Glaciarch, Tempestfang and Borealyx sprites (with `_flash` and `_aura`) are in `assets/sprites/dragons/` (PR 48). `SpriteSheets.luau` ids follow after the upload.
