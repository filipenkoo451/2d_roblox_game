# UI data interface

How the screens get their data and how taps reach the server. The exact types are in `src/client/UI/Types.luau`.

## The short version

```lua
local Hud = require(UI.Hud) -- after Hud.init(send), which the battle view calls

Hud.patch({ eggs = eggs, nests = nests })             -- new data in: replaces whole parts
Hud.actions.placeEgg = function(eggUid) ... end       -- a tap out: ask your remote
Hud.app().showHatch({ name = "Blazehorn", art = "Blazehorn", rarity = "Legendary", element = "Fire", isNew = true })
```

- The UI never changes game state. It shows what `patch` gave it, so a refused request changes nothing.
- A request with no function in `Hud.actions` shows "Coming soon".
- `Hud.patch` refreshes the HUD and whichever window is open. Always pass the whole part (all eggs, not one).
- Errors for the player: `Hud.showToast("Not enough gems")`.

## Who fills what

| Part of the state | Requests | Area |
|---|---|---|
| `dragons`, `team`, `teamSize` | `levelDragon`, `toggleTeam` | Logic, from `Config/Dragons` |
| `gear`, `gearUnlock` | `equipGear`, `unequipGear`, `upgradeGear`, `salvageGear` | Logic |
| `eggs`, `nests` | `placeEgg`, `skipNest`, `hatchNest` | Logic |
| `pets`, `petSlots`, `petEgg`, `petMerge` | `buyPetEgg`, `togglePet`, `mergePet` | Logic |
| `worlds`, `wave.world`, `worldBoss` | `travel` | Logic, from `Config/Worlds` |
| `summon` | `summon`, `exchangeDust` | Monetization |
| `shop` | `buyProduct` | Monetization |
| `badges` (red dots) | `menuSeen` | whoever knows something is new |
| `player`, `wave`, `controls`, `social.online` | pause, speed, auto, ultimate | connected already |

`player.essence`, `player.starDust` and `player.power` need a patch from their owner. Patch the whole `player` table.

## Rules that matter

- **Odds:** `summon.odds` and `petEgg.odds` must be built from the same table the server rolls with. While `summon.odds` is empty the summon buttons stay off.
- **Restricted players:** if PolicyService says paid random items are restricted, set `summon.notice` to say that only earned gems work here. The server still decides.
- **Robux prices** come from `MarketplaceService:GetProductInfoAsync`, so regional prices are right. Don't hard-code them.
- **Timers** use server time (`workspace:GetServerTimeNow()`), and the UI counts down by itself.
- **Stats** (`stat`, `bonuses`, `buff`) arrive as ready text in capitals. Keep each under 14 letters.
- **Pictures:** `art` is the key in `SpriteSheets`. A dragon with no sprite yet shows a tinted silhouette.

## Try it without a server

`src/client/UI/Sample.luau` has made-up data and a pretend server. The preview tool uses it:

```
lune run assets/ui/preview/render OUT && python3 assets/ui/preview/draw.py OUT PressStart2P.ttf
```

It builds the real UI code outside Studio, saves a picture of every screen on a phone, a notched phone, a tablet and a PC, taps every button once, and reports leaks, text that doesn't fit and buttons that are too small.
