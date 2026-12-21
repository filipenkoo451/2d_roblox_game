# Hand-offs from GUI

## To Logic

1. **Connect your systems** through `Hud.patch` and `Hud.actions`. The table in `docs/design/ui/data-interface.md` says which part is yours. `Hud.init`, `updateCard`, `setControls`, `showWaveText`, `showSkillBanner` and `showToast` work as before.
2. **Egg skips are connected already.** They send `nests[i].egg.uid` to `MonetizationRequest`, so use the same id in `getEgg` and `skipHatch`. After a skip, patch `nests` (and `showHatch` if it hatches by itself).
3. **Open the altar** by giving `MonetizationService.start` a `getPool` with a dragon of every rarity. The screen switches over by itself.

## To Testing

The atlas is uploaded as `rbxassetid://108807753081491`. Any change to `assets/ui/ui_atlas.png` needs a new upload and a new id in `UiTheme.luau`.

## To Monetization

`src/client/UI/Purchases.luau` sends every request in your `integration.md`. Not shown yet, because no banner uses them: `normalWeights`, `featured` and `endsAt`. Tell GUI before the first boosted or timed banner.

## GUI's own to-do (from the Studio run of PR 20)

1. **Text is too small in Roblox.** `Enum.Font.Arcade` draws a letter 4/7 of `TextSize` wide (measured: 13.7 px at `TextSize` 24), while the preview draws it full width. `Kit.text` should set `TextSize` to 1.75 x the wanted letter size (14 for 8 px letters). Lines then sit 14 units apart instead of 11, so wrapped text needs its own line splitting. Letters also sit a little low in their box. Make `draw.py` match.
2. `Hud.showSkillBanner` and the squad cards must use the squad from `Hud.patch`, not `CombatConfig.Team` by position (see `logic.md`).
3. Wave messages show on top of an open menu.
4. The mark on the selected menu tile covers the bottom of its label.
5. `worlds[1].best` never updates after the start (`LiveState`).
6. Pets needs an "opening soon" scene like the altar.
7. The skill ribbon covers the Team and Gear tiles. "SINGLE" should read "ONE TARGET".
8. A squad card shows no HP number until that dragon is first hit.
9. "Welcome back" popup for `OfflineEarnings`.
10. World map: pictures and accent colours from `Config/Worlds.luau` once PR 23 is in.
