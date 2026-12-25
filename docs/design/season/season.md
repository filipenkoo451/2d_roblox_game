# Winter event (Frostfest) and Season 1

Approved by Filip on 2026-12-25 at 499 Robux. The plan in plain words: https://claude.ai/artifact/Fxk4zKx9iQXPZ1hvyYcmRu. All numbers: `src/shared/Config/Season.luau`.

## How it works

- The pass is a dragon you raise. **Sugarmaw** joins at level 1, changes its look at levels 10 and 20, and at level 30 gets a star and the flavor its owner picks (Mint, Cinnamon or Licorice), which sets its color and element.
- Each look is its own dragon id (`forms` in the config) with the same stats, so battles and screens show the growth on their own. The server swaps the id and keeps level, stars and gear.
- **Claw Canes** come from daily quests and kills. Every cane earned in play raises the season level and can also be spent in the event shop. Canes from rewards can only be spent.
- The event is free for everyone. Only the pass column needs Robux.
- The last day is February 14, 2027.

## Rules to keep

- **Nothing random in the pass column or the shop, and no Gold.** Eggs there would be paid random items. Gold buys pet eggs, so paid Gold would make those paid random items too. A test checks both.
- **Leftover canes:** free ones become Gold when the season ends, and canes from the pass become bought Gems at the shop's price. Shopping uses free canes first.
- **Gems from the pass and the shop count as bought Gems**, so players in regions with limits can't use them for summons.
- **Pass owners always get everything they reached**, also when they buy late, never open the season screen, or come back after the season. `SeasonService.settle` does this, so never delete an old season from `Season.List`.
- **Sugarmaw gets one star, not three.** Average day a regular player (1.5 h a day, 4 seeds of `player-sim`) beats each world, with the pass bought on day 1:

| | World 1 | World 4 | World 8 |
|---|---|---|---|
| No pass | 1.0 | 13 | 79 |
| Pass, 1 star at day 30 | 0.6 | 8 | 52 |
| Pass, stars at days 10, 20 and 30 | 0.6 | 8 | 38 |

The simulation used Umbravex's stats for Sugarmaw and half-price levels. A second run added the free eggs, 160 canes a day, the pass canes and the event dragons, with the season's shop bought out in order. Pass owners finished on day 51, 50, 53 and 50, so the event adds almost nothing on top of the pass. Without the pass they beat World 4 on day 12 instead of 13, and the end moved both ways with luck.

## Before switching it on (`Season.ENABLED`)

1. The dragons exist in `Dragons.luau` with `world = 0`, so no egg or summon can give them: Sugarmaw, SugarmawMint, SugarmawCinnamon, SugarmawLicorice, Gingerscale, Hollyhorn, SugarmawBaby, SugarmawYoung.
2. The pass exists on Roblox and in `Products.Passes` as `Season1`, and can only be bought while the season runs.
3. The season screen is in.
4. If the game opens to the public after about January 7, lower `CANES_PER_LEVEL`. Someone who plays 30 minutes a day needs about 37 days for all 30 levels.

## For the season screen

`State.season` is nil while no season runs. Otherwise it holds `id, endsAt, canes, level, progress, perLevel, ownsPass, claimed = { free, pass }` (levels as text keys), `bought` (by shop item id), `look` (1 baby, 2 young, 3 adult, 4 final) and `flavor`. After buying the pass, the player attribute `Pass_Season1` changes at once, but `ownsPass` only with the next push, so ask for `GetState` when it changes. Rewards and prices come from `Config/Season`.

| `CollectionRequest` action | Payload | Errors to show |
|---|---|---|
| `ClaimSeason` | `track` ("free" or "pass"), `level` | `NeedsPass`, `NotReached`, `AlreadyClaimed`, `EggsFull`, `ClaimDragonFirst`, `Loading` |
| `ClaimAllSeason` | none; returns `given` (how many) and `waiting = "EggsFull"` if eggs still wait | `NothingToClaim`, `EggsFull` |
| `BuySeasonItem` | `itemId` | `NotEnoughCanes`, `NeedsDragon`, `SoldOut` |
| `ChooseFlavor` | `flavor` | `NeedsPass`, `NotReached`, `ClaimDragonFirst`, `AlreadyChosen` |

All return `NoSeason` when no season runs.
