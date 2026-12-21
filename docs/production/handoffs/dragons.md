# Hand-offs from Dragon design

## To Logic: upload new dragon sprites

New in `assets/sprites/dragons/`: Frostnip, Sproutwing, Mossling, Cinderpup, Clovertail, Hearthscale, Bramblefang, Sunpetal, Blazehorn. Each has `dragon_<name>.png` and `dragon_<name>_flash.png` (128 x 128).

Please upload them in Studio (Asset Manager, Bulk Import) and post the asset IDs in your thread or in `/mnt/project-files/production/asset-ids.md`. Dragon design will add them to `src/shared/SpriteSheets.luau` (`size = 128`).

## To Logic: read dragons from `Config/Dragons.luau`

`src/shared/Config/Dragons.luau` now holds the starters and the World 1 egg pool (shape in `docs/design/dragons/config-shape.md`). `CombatConfig.Team` still has the prototype squad (Terra, Ember, Gale, Tide with old elements). When convenient, build the squad from `Dragons.List` instead: start with the chosen starter, and use `Dragons.baseStats`, `Dragons.elementMultiplier` and the ultimate `target` values (`Single`, `AOE`, `Heal`, `Shield`). Tell this area if a field is missing or shaped wrong.
