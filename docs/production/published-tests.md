# What can only be tested in a published place

The Lune tests use a fake Roblox, and Studio's local playtest has no real friends, no second server and (unless switched on) no DataStores. These checks need the place published to Roblox (a private test place is best; never the live game without Filip's go-ahead). Each one lists what to do and what to see. Write the result in `docs/production/bugs.md` under the playtest log.

Before starting: publish to a **test place**, turn on Game Settings > Security > "Enable Studio Access to API Services" for that place only, and keep the server output open (Creator Hub > the place > Server logs, or the developer console with F9).

## 1. Saving and session locks

| Check | Steps | Expected |
|---|---|---|
| Save and load | Play 5 minutes, note Gold, level and a dragon's level. Leave, wait 1 minute, rejoin. | Same numbers, plus the offline popup if away long enough. |
| Offline earnings | Leave for 10+ minutes, rejoin. | Welcome-back popup with Gold and XP; never more than 8 hours' worth. |
| Session lock | Join server A. Without leaving, join the same place from a second device with the same account. | The second join waits, then either loads after A lets go or is kicked with "Your save is still open on another server". Never two sessions playing at once. |
| Lock after a crash | In Creator Hub, shut down the server while playing (Shut Down All Servers), rejoin at once. | Rejoins within about 30 s with the progress from the last save (at most 1 minute lost). |
| Shutdown save | With 2 to 4 players in one server, shut it down from Creator Hub. | Everyone's progress is there on rejoin. Server log shows no "save failed". |
| Save trouble | Not reproducible on purpose; watch the logs during the test. | If "[DataService] save failed" appears twice in a row for a player, they see "Saving is having trouble" and later "Saved again!". |

## 2. Purchases (Developer Products and passes)

**First:** every product and pass in `src/shared/Config/Products.luau` still has `id = 0`. Create them in Creator Hub (Monetization > Developer Products and Passes) on the test place and put the real ids in, or nothing can be bought.

Use Studio test purchases first (free, prompts say "test"), then one real purchase per product on the test place with a test account.

| Check | Steps | Expected |
|---|---|---|
| Product grant | Buy each Gem pack and product once. | The Gems or item arrive once; Gems show as bought Gems. |
| No double grant | Buy, then leave within 2 seconds of the prompt closing; rejoin. | The purchase is there exactly once (the receipt is in the save). |
| Retry after an outage | Not reproducible on purpose; Roblox retries unconfirmed receipts on the next join. | A receipt is never granted twice: check the save's `monetization.receipts`. |
| Passes | Buy each pass (VIP, ExtraNest, AutoHatch, Speed3x, StarterPack). | The effect is on at once and after rejoining. The Summon Altar opens for a Starter Pack buyer before wave 10. |
| Paid random items | Join with an account in a region or age where paid random items are not allowed (PolicyService). | Summons that cost Robux are refused and the odds are shown. |

## 3. Leaderboards (OrderedDataStore)

| Check | Steps | Expected |
|---|---|---|
| Writes | Play past wave 10 in world 1 and fight the world boss once. Stay at least 1 minute, then leave. | After about 2 minutes the Wave1 and WorldBoss boards list the account with those numbers. |
| Reads | Open the leaderboard screen from another account in another server. | Top list shows names and values, best first; your own rank shows when you are in the top 50. |
| Budget | 4+ players in one server for 10 minutes. | No "request was added to queue" warnings for `LB_v1_` stores in the log. |

## 4. Friends boost

| Check | Steps | Expected |
|---|---|---|
| One friend | Two accounts that are Roblox friends join the same server (join through the friend). | Both see the friends card at +10%; damage numbers rise about 10% mid-fight. |
| Cap | Four friends in one server. | +30%, never more. |
| Leaving | One friend leaves. | The other drops back to +0% (or the lower number) at once. |

## 5. World boss, days and weeks (real clock)

| Check | Steps | Expected |
|---|---|---|
| Visit clock | Join two servers at the same time. | Both show the same "World boss is here, mm:ss left" or the same countdown. |
| Two full rewards a day | Fight in two visits on one UTC day, then a third. | First two pay the rank's reward, the third gives 1 Uncommon gear; the screen shows rewards left. |
| Daily and weekly reset | Play across 00:00 UTC (and a Monday for weekly quests). | New quests appear; old ones can't be claimed. |

## 6. Phones

Join the published place on a real phone (not only the Studio emulator): all screens fit at 667 x 375 landscape, buttons can be tapped, and the game keeps 30+ fps during a world boss fight.

Big dragons (Empyrix, Solmane, any 192 px one) must look sharp there, also in a squad of four. In Studio's phone view they look a bit soft, because it draws 1 pixel per unit; real phones have 2 to 4. If they are still soft on a real phone, the fix is 144 px pictures for them (PR 143).
