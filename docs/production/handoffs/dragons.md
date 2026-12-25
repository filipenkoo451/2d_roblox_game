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

## 2026-12-23: animated dragon sheets (layout for Logic's playback)

Not in the game until Filip says yes. This is the layout the dragon area will deliver.

**One sheet per dragon, 4 columns x 2 rows of frames.**
- Frame size stays the dragon's current `size`: 128 (Epic and below) or 192 (Legendary and up). Sheets are 512 x 256 or 768 x 384, under Roblox's 1024 x 1024 upload limit, so nothing is downscaled.
- Every frame keeps the still sprite's canvas: same feet line, same head spot. `bust`, `offset` and `flashOffset` stay valid for every frame, and frame (1,1) is the current still picture.
- **Row 1: idle / flying**, played in a loop at about 8 fps: frames 1 2 3 4. For fliers it's the wing beat (wings up, level, down, level). For ground dragons it's breathing and a small wing lift.
- **Row 2: walking**, while the squad walks between waves, at about 8 fps: stand, left step, stand, right step. Fliers that don't touch the ground repeat row 1 here.
- A flier with no walk frames may use row 2 for more wing-beat drawings (up to 8 cells) and list them in any play order, e.g. Empyrix: up, raised, level, down, level, raised (cells (0,0) (1,0) (2,0) (3,0) (2,0) (0,1)). The level in-between keeps the beat from jumping from high to low in one frame.
- Soft glows inside a frame use partly see-through pixels; the flash sheet leaves out anything below 250 alpha.
- If a dragon isn't animated yet, its sheet is just the still at (1,1) and the playback shows that frame only.

**Flash and aura**
- `flash` becomes a sheet with the same grid. Flash frame (c,r) matches body frame (c,r), so always show the same `ImageRectOffset` on both.
- `aura` stays one still picture, the same as today. It sits behind every frame and keeps its slow pulse.

**Proposed `SpriteSheets` fields** (the dragon area adds them along with the ids):
```lua
frames = { idle = { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(2, 0), Vector2.new(3, 0) },
           walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) } },
fps = 8,
```
A frame's `ImageRectOffset` is `cell * size` and its `ImageRectSize` is `(size, size)`. Missing `frames` means a still dragon. Keep PR 143's code bob for breathing on top: drawn frames replace the stretch, and the 2 px move is fine.

## Winter event dragons (2026-12-25)
Sugarmaw (baby, young, adult), Mint, Cinnamon and Licorice Sugarmaw, Gingerscale and Hollyhorn are in `Dragons.luau` with `world = 0`, pictures in `assets/sprites/dragons/` (still, `_flash`, `_aura`). Looks: `docs/design/dragons/winter-event.md`. SpriteSheets entries follow once the pictures are uploaded. The baby and young pictures are growth stages of the one `Sugarmaw` id: the season code picks which picture to show (ids will be listed in the handoff when uploaded). Event candy icon: `/mnt/project-files/art/dragons/event/icon_clawcane_48.png`.
