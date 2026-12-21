# Hand-offs from GUI

## To Logic

1. **Upload `assets/ui/ui_atlas.png`** (512 x 512) to Roblox and share the id. It goes in `ATLAS_IMAGE` in `src/shared/Config/UiTheme.luau`. All frames and icons are in that one image.
2. **Connect your systems** through `Hud.patch` and `Hud.actions`. The table in `docs/design/ui/data-interface.md` says which part is yours. `Hud.init`, `updateCard`, `setControls`, `showWaveText`, `showSkillBanner` and `showToast` work as before.
3. **Check in Studio** (the preview tool can't): 9-slice frames cut from the atlas look crisp with `Pixelated`, and the `Arcade` font sits centred in buttons.

## To Monetization

`summon` and `shop` are yours to fill, see the same table. The odds must be built from the table the server rolls with.
