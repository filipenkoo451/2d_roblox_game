# UI data interface

How the screens get their data and how taps reach the server. The exact types are in `src/client/UI/Types.luau`.

## The short version

```lua
local Hud = require(UI.Hud) -- after Hud.init(send), which the battle view calls

Hud.patch({ eggs = eggs, nests = nests })             -- new data in: replaces whole parts
Hud.actions.toggleTeam = function(uid) ... end        -- a tap out: ask your remote
Hud.app().showHatch({ name = "Blazehorn", art = "Blazehorn", rarity = "Legendary", element = "Fire", isNew = true })
```

- The UI never changes game state. It shows what `patch` gave it, so a refused request changes nothing.
- A request with no function in `Hud.actions` shows "Coming soon".
- `Hud.patch` refreshes the HUD and whichever window is open. Always pass the whole part (all eggs, not one).
- Errors for the player: `Hud.showToast("Not enough gems")`.

## Who fills what

| Part of the state | Requests | Area |
|---|---|---|
| `dragons`, `team`, `teamSize`, `levelAll` | `levelDragon(uid)`, `mergeDragon(uid)` (then `showMerge` with the scene; `tier`, `copies` and `copyLimit` are on each dragon), `levelAll()`, `toggleTeam`, `swapTeam(outUid, inUid)`, `setTeam(uids)` ("Equip best", see `Shared/BestSquad`) | Logic, from `Config/Dragons` |
| `needsStarter` (true shows the full-screen "pick your dragon") | `chooseStarter`: answer with `needsStarter = false`; the reveal follows by itself | Logic |
| `gear`, `gearUnlock` | `equipGear`, `unequipGear`, `upgradeGear`, `salvageGear`, `fuseGear({ uid, uid, uid })` | Logic |
| `eggs`, `nests` | `placeEgg(eggUid)`: into the next free nest. Finished eggs hatch by themselves | Logic. `autoNest` follows the `Pass_AutoHatch` attribute. `egg.uid` must be the id that `getEgg` and `skipHatch` know |
| `daily`, `daily.weekly` (nil hides the tab), `eggsFull`, `gearFull` (a red "FULL" in Eggs and Gear), `eggsRefused` (quest rewards the server refused for lack of room) | `claimQuest`, `claimDailyBonus`, `claimLogin`, `claimWeeklyQuest`, `claimWeeklyBonus` | Logic |
| `tutorial` | none: the HUD guide only points at buttons | Logic |
| `rush`, `secret` | `startRush`, `useSecretKey`, `hatchFragments` | Logic |
| `pets`, `petSlots`, `petEgg` | `buyPetEgg`, `togglePet`, `mergePet` | Logic |
| `worlds`, `wave.world` | `travel` | Logic, from `Config/Worlds` |
| `worldBoss` | `startWorldBoss` | Logic, from `Config/WorldBoss` |
| `season` (false hides the event) | `claimSeason(track, level)`, `claimSeasonAll()`, `buySeasonItem(itemId)`, `chooseFlavor(flavor)` | `UI/SeasonLink.luau`, from the "State" messages |
| `codex` (nil hides the button) | `claimCodex(world, kind, tier)` | Logic, from `Config/Codex` |
| `leaderboard` (the board asked for last) | `loadLeaderboard(board)`: `Wave1` to `Wave8` or `WorldBoss` | Logic |
| `summon`, `shop` | `summon`, `exchangeDust`, `buyProduct`, `quoteSkip`, `skipNest` | connected already, in `Purchases.luau` |
| `badges` (red dots) | `menuSeen` | whoever knows something is new |
| `retry` (nil hides it) | `retryWave`: fight that wave right away | Logic |
| `player`, `wave`, `controls`, `social.online` | pause, speed, auto, ultimate | connected already |

`player.starDust` follows the `StarDust` attribute. `player.essence` needs a patch from its owner. Squad power is added up from `dragons`. Patch the whole `player` table.

## When something shows by itself

- **Scenes** (hatches, gifts, a beaten world) play one at a time, a second apart, and wait while a menu is open. What the player asked for (a summon, a pet egg, a claimed reward) shows right away.
- **The login gift** opens once per visit, in the pause after a wave, never before a boss, and only its own buttons close it.
- **A new dragon** has no squad card, and no toast names it, until its hatch scene ends.
- **Menus** open one by one (`OPENS_AT` in `HudView.luau`): each when the player has something for it, or at the wave in that list, and then stay open. Team, Gear and Eggs are there from the start, because the tour shows them. From World 2 on everything is open. Summon is always there, but locked until the first boss is beaten.
- **Dragon skills** show as a label at the dragon's card. Only boss skills use the wide banner.

## Rules that matter

- **Odds:** `summon.odds` must be built from the same table the server rolls with. The altar takes them from every server answer. While the server keeps it closed (`summon.open` is false) the screen shows the "opening soon" scene.
- **Restricted players:** when the server says paid random items are not allowed, `summon.balance` holds the earned gems, the altar explains it, and gem packs say they can't be used there. The server still decides.
- **Codex chances** are worked out on the client from the tables the server rolls with: `Waves.oddsFor`, `Waves.eggChance`, `Waves.gearChance` and `Dragons.pool`. If the server's way of rolling changes, change `eggChance` in `Screens/Codex.luau` too.
- **Egg skips** always open the "finish this egg" window first, with the odds or the dragon inside from `QuoteHatchSkip`.
- **Placeholders:** products whose id is 0 are hidden. While a shop tab is empty it shows "the merchant is unpacking".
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
