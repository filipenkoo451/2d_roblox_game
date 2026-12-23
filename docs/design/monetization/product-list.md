# Products to create on Roblox

Everything to type into the Creator Dashboard, once the game is saved on Roblox as a private game. Filip approved these prices on December 22. Icons are in `product-icons/` (built by `build_icons.py` there), named after the key. After creating each one, put its id into `src/shared/Config/Products.luau`.

## Passes

| Key | Name | Robux | Description |
|---|---|---|---|
| VIP | VIP | 399 | 10 hours of offline earnings instead of 8, +10% Gold, and a VIP chat tag. |
| ExtraNest | Extra Nest | 249 | One more nest in your Hatchery, so one more egg can hatch at a time. |
| AutoHatch | Auto-Hatch | 199 | Eggs from your bag go into free nests on their own. |
| Speed3x | 3x Speed Early | 99 | Use 3x speed right away. Everyone unlocks 3x speed for free at world 3. |
| StarterPack | Starter Pack | 199 | The Epic dragon Sunpetal and 500 Gems. One per player. |

**Don't put the VIP pass on sale yet.** On December 23 none of its three perks was connected in the game: offline earnings always stop at 8 hours (`DataService`), Gold ignores `goldMultiplier` (`CombatService`, `DataService`), and there is no chat tag. A pass that doesn't deliver what it says can't be sold. The other four passes are connected.

## Developer products

| Key | Name | Robux | Description |
|---|---|---|---|
| Gems400 | Pouch of Gems | 99 | 400 Gems. |
| Gems900 | Sack of Gems | 199 | 900 Gems. |
| Gems2000 | Chest of Gems | 399 | 2,000 Gems. |
| Gems5500 | Dragon Hoard | 999 | 5,500 Gems. |
| Gems12000 | Royal Vault | 1999 | 12,000 Gems. |
| Hatch30m | Instant Hatch (up to 30 min) | 9 | Hatches one egg right away if it has 30 minutes or less left. |
| Hatch2h | Instant Hatch (up to 2 h) | 19 | Hatches one egg right away if it has 2 hours or less left. |
| Hatch6h | Instant Hatch (up to 6 h) | 39 | Hatches one egg right away if it has 6 hours or less left. |
| Hatch12h | Instant Hatch (up to 12 h) | 69 | Hatches one egg right away if it has 12 hours or less left. |
