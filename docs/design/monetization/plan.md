# Monetization plan

What the game sells, for how much, and what it never sells. Prices and odds live in `src/shared/Config/Products.luau` and `Summons.luau`. The math is in `economy-sim.luau` (run `lune run docs/design/monetization/economy-sim.luau`).

Nothing here exists on Roblox yet. Every product id in the code is 0, which means it can't be sold. Creating the real ones needs Filip's go-ahead.

## The rules we hold ourselves to

1. The odds on screen are the odds the server rolls. Both come from the same table, and a test rolls 400,000 times to prove it.
2. Robux never buys Gold, gear, waves or world unlocks. Passes do speed up Gold (see "How much faster" below).
3. Pity can't be bought or skipped, and the counter is always on screen.
4. No fake sales, no false timers, no "LAST CHANCE" pushing.
5. Players in regions where paid random items are restricted get a fair free path instead.

## What we sell

### Gem packs (can be bought again)

| Pack | Robux | Gems | Gems per Robux |
|---|---|---|---|
| Pouch of Gems | 99 | 400 | 4.0 |
| Sack of Gems | 199 | 900 (one 10-summon) | 4.5 |
| Chest of Gems | 399 | 2,000 | 5.0 |
| Dragon Hoard | 999 | 5,500 | 5.5 |
| Royal Vault | 1,999 | 12,000 | 6.0 |

At the best pack price, a Mythic costs about 3,400 Robux on average and 4,500 at the very worst, because of pity at 300 summons. More than half of the players who chase one will reach that pity, so the Summon screen has to show it clearly.

### Instant Hatch

The price depends on the time left. Gems and Robux buy the same thing.

| Time left | Gems | Robux |
|---|---|---|
| up to 30 min | 25 | 9 |
| up to 2 h | 60 | 19 |
| up to 6 h | 150 | 39 |
| up to 12 h | 250 | 69 |

If the egg hatches while the player is still paying, they keep the skip for another egg.

### Game passes (bought once)

| Pass | Robux | What it does |
|---|---|---|
| VIP | 399 | 10 h of offline earnings instead of 8, +10% Gold, chat tag |
| Extra Nest | 249 | One more nest |
| Auto-Hatch | 199 | Eggs go into free nests on their own |
| Starter Pack | 199 | The Epic dragon Sunpetal, shown before buying, and 500 Gems |
| Launch Pack (limited, until January 3, 2027) | 399 | The Legendary dragon Blazehorn, 2,500 Gems, 5 Instant Hatches up to 2 h |
| Frost Pack | 299 | The Epic dragon Crystalmane and 1,200 Gems |
| Glacier Pack | 699 | The Legendary dragon Glaciarch and 4,000 Gems |
| 3x Speed Early | 99 | 3x speed now. Everyone gets it free at world 3, and the pass says so |

## Changes from the game design doc

- **VIP gives 10 hours offline, not 12.** With 12, VIP alone gives a casual player 47% more Gold a day. With 10 it is 28%, and 21% for a regular player.
- **The Starter Pack is a pass with a fixed dragon, not a product with an Epic egg.** A sold egg with a random dragon is a paid random item. A pass can also only be bought once.
- **3x Speed is cheap and says it becomes free at world 3**, so nobody feels tricked later.

## How much faster is a paying player?

Extra Gold per day for a regular player (1.5 h a day, 25% offline rate): VIP 21%, 3x speed 30% until world 3. Gold isn't the only thing that gates progress, so the real gain is smaller. This stays inside the "30 to 40% faster" limit in the design doc, except before world 3 for someone who owns both.

## Free players

These are targets for quests, bosses and login rewards. The areas that build those should add up to about this much:

| Player | Gems a day | Summons a day, with the free one | A Mythic every |
|---|---|---|---|
| Casual | 110 | 2.2 | 74 days |
| Regular | 200 | 3.2 | 51 days |
| Hardcore | 350 | 4.9 | 33 days |

This counts pity and Star Dust, but not the tutorial Mythic, wave drops or Secret Bosses.

## Shown odds and real odds

- Each summon rolls the shown table. If a guarantee is due and the roll is lower, it is lifted to the guaranteed rarity. That is the whole system.
- Because of pity, players get more top dragons over time than the table says: 0.42% Mythic instead of 0.18%, and 1.85% Legendary instead of 1.30%. The screen shows the odds of the next summon plus "Mythic in 212 or fewer".
- When a guarantee is due, the shown odds change to match before the player pays.
- A banner stays closed until it has at least one dragon of every rarity it lists. The World 1 pool has all seven, but the Mythic (Pyrecrest) and the Secret (Goldenroot) still need their art before the altar opens to players.

## Roblox's rules, checked 2026-12-21

From Roblox's [paid random items page](https://create.roblox.com/docs/production/monetization/paid-random-items):

- Anything random bought with Robux, or with Gems that can be bought with Robux, must show every outcome and its odds before the player pays. They must add up to 100%. A bare (i) icon isn't enough; the button has to say "Details" or "Info".
- Pity counts too: show how many summons are left.
- When `ArePaidRandomItemsRestricted` is true for a player, they can't use random items through Robux or bought Gems. We count bought and earned Gems apart, and these players summon with earned Gems only. If the check fails, we treat them as restricted.
- Rewarding a video ad with a random item is not allowed.

The code asks Roblox about each player, so we keep no country list. [A post on X from November 2025](https://x.com/FireMonkey/status/1988215839565189463) lists Singapore, Qatar, Australia, the Netherlands, Belgium, the UK (under 18) and Brazil (under 18). I didn't find an official list.

Two readings I couldn't confirm with Roblox:
- **Earned Gems for restricted players.** Roblox accepts a free, earnable path, but says nothing about a currency that is both earned and sold.
- **Skipping the timer of a free egg.** Roblox doesn't say if that counts as a paid random item. We play safe: the odds are shown before paying, and restricted players see which dragon is inside.

## Never sell

- Gold. Pet eggs cost Gold, so selling it would turn every pet egg into a paid random item.
- Luck boosts, better drop rates or pity progress.
- Gear, Secret Keys or boss tickets.

## Before launch

1. Filip approves the list above, then the products and passes are created and their ids go into `Products.luau`.
2. Test purchases in Studio: a pack, a hatch skip and a pass.
3. Leave free trials off for the Starter Pack (a trial gives nothing).
4. If Roblox refunds a purchase, Gems aren't taken back automatically yet.
