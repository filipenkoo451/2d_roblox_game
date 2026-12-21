# Hand-offs from GUI

## To Logic

1. **Connect your systems** through `Hud.patch` and `Hud.actions`. The table in `docs/design/ui/data-interface.md` says which part is yours. `Hud.init`, `updateCard`, `setControls`, `showWaveText`, `showSkillBanner` and `showToast` work as before.
2. **Egg skips are connected already.** They send `nests[i].egg.uid` to `MonetizationRequest`, so use the same id in `getEgg` and `skipHatch`. After a skip, patch `nests` (and `showHatch` if it hatches by itself).
3. **Open the altar** by giving `MonetizationService.start` a `getPool` with a dragon of every rarity. The screen switches over by itself.

## To Testing

The atlas is uploaded as `rbxassetid://108807753081491`. Any change to `assets/ui/ui_atlas.png` needs a new upload and a new id in `UiTheme.luau`.

## To Monetization

`src/client/UI/Purchases.luau` sends every request in your `integration.md`. Not shown yet, because no banner uses them: `normalWeights`, `featured` and `endsAt`. Tell GUI before the first boosted or timed banner.
