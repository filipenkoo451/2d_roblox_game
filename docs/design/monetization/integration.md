# How other areas use the monetization code

Code: `src/server/Monetization/`. Tests: `lune run docs/design/monetization/tests/run.luau`.

## Logic: start it once

```lua
local Monetization = require(ServerScriptService.Server.Monetization.MonetizationService)
Monetization.start({
	getData = ..., saveNow = ..., getPool = ..., grantDragons = ..., getEgg = ..., skipHatch = ..., canSummon = ...,
})
```

Before `start`, every request is refused and receipts wait.

| Field | What it must do |
|---|---|
| `getData(player)` | Return the live save table. Return nil while loading, if loading failed, and after the final save |
| `saveNow(player)` | Yield until everything in the table at the time of the call is in the DataStore, then return true. Return false if it failed or the session lock is lost. Don't reuse a save that was already running |
| `canSummon(player)` | True once the player has opened the altar (wave 10 boss), and always for anyone who paid. While it isn't true, `Summon` returns `AltarClosed` and charges nothing. Without this function summons are open. Must not yield |
| `getPool(bannerId)` | Rarity to list of dragon ids, from `Dragons.pool(world, rarity)`. Must not yield |
| `grantDragons(player, ids, source)` | Give all of them and return true, or none and return false. Must not yield |
| `getEgg(player, eggUid)` | `{ secondsLeft, dragonId, pool }`, or nil. `pool` lists every dragon the egg could hold, each equally likely. Must not yield |
| `skipHatch(player, eggUid)` | Finish the egg and return true, or change nothing and return false. Must not yield |

Rules:
- Save dragons, eggs and `data.monetization` under one DataStore key, with session locking. Otherwise a crash can keep the payment and lose the dragon.
- Roll an egg's dragon when the egg drops, and save it.
- Never set `MarketplaceService.ProcessReceipt` anywhere else.
- `CombatService` writes the `Gems` attribute from its own `state.gems`. Remove both when you call `start`, or the HUD will show 0 after a purchase.

For the rest of the game:
- `addEarnedGems(player, amount, source)` and `trySpendGems(player, amount, sink)` return true or false. `trySpendGems` is for things that are not random.
- `passEffect(player, effect, default)`: `offlineCapHours` (8), `goldMultiplier` (1), `extraNests` (0), `autoHatch` (false), `maxSpeed` (2).
- `waitForPasses(player)`: call it before paying offline earnings, or a VIP can be paid the smaller amount.

## GUI: the RemoteFunction `ReplicatedStorage.MonetizationRequest`

`InvokeServer(action, payload)` returns `{ ok = true, ... }` or `{ ok = false, error = "..." }`. Calls less than 0.2 s apart return `TooFast`.

| Action | Payload | Gives back |
|---|---|---|
| `GetState` | none | Gems, `summonGems`, Star Dust, free summons, skips, `passes` (with trials), `ownedPasses`, `packsReady`, `banners` |
| `Summon` | `bannerId`, `count` (1 or 10), `free` | `results`, and `banner` with the new odds |
| `ExchangeDust` | `bannerId`, `dragonId` | the dragon |
| `QuoteHatchSkip` | `eggUid` | price, `productKey`, and `odds` or `dragonId` |
| `SkipHatch` | `eggUid`, `with` ("Skip", "Gems", "Robux") | ok. Needs a quote first |
| `BuyGems` | `key` of a Gem pack or the Hatchery Pack | opens Roblox's purchase window |
| `BuyPass` | `key` | opens Roblox's purchase window, or an error if the pass is owned or its offer has ended |

The screens must:
- Show `rarityOdds`, `pityLeft` and a "Details" button with `dragonOdds` before the player pays. For a 10-summon, also show `tenthRarityOdds` and `tenthDragonOdds` ("10th summon if the first 9 are all below Rare").
- Redraw the odds from the `Summon` reply every time.
- Show what `QuoteHatchSkip` returns (odds or the dragon) before the pay buttons.
- When `paidRandomAllowed` is false, show `summonGems` as the balance on the Summon screen, and say on the Gem packs that these Gems can't be used for summons.
- Show prices from `MarketplaceService:GetProductInfoAsync`, not from the config, and hide anything whose id is 0.

Packs (`Products.Packs`) are passes that give a fixed dragon, Gems and sometimes Instant Hatches, once per player. A pack with `endsAt` is limited: the server refuses `BuyPass` after that time. An owner always gets the contents, also when they join after the end.

Player attributes: `Gems`, `StarDust`, `HatchSkips` (all Instant Hatches together), `Pass_VIP` and one for each other pass.
