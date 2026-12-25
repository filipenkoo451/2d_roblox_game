# The Roblox page

Prepared, not published. Nothing here has been uploaded. Publishing needs Filip's go-ahead.

Pictures are in `assets/store/` and are built from the game's own sprites by `python3 assets/store/build_store.py`. The lettering is the font Jersey 25 (free under the OFL, licence next to it).

## Roblox's rules (checked 2026-12-22)

- **Icon:** square, 512 x 512 or larger. Roblox shrinks it to about 150 px, so it has to read at that size.
- **Thumbnails:** 16:9, best at 1920 x 1080, under 3 MB on the home page. Up to 10 on the game's page, and 2 to 5 active on the home page, where Roblox learns which one works best. Keep the bottom edge free of text, because the player count covers it.
- **Content:** it must match the game and suit all ages: no blood, no violent contact, no horrifying characters, no gambling in use.
- **Name:** no repeated keywords and at most one or two emojis. Changing it later makes the game harder to find.
- **Description:** about 1000 characters, and the first 160 matter most. No hashtags.

Sources: [icons](https://create.roblox.com/docs/production/publishing/experience-icons), [thumbnails](https://create.roblox.com/docs/production/publishing/thumbnails), [name and description](https://create.roblox.com/docs/production/publishing/publish-games-and-places).

## Name

**Dragon Hatchers**, chosen by Filip on 2026-12-22.

A Roblox search on that day showed at least six other games with this name, so the icon and the first thumbnail have to make ours recognisable. The first line of the description says what sets it apart: a 2D pixel idle RPG. This was a search, not a trademark check.

## Icon

**Chosen by Filip on 2026-12-22: C, Blazehorn roaring, `icon_c_roar.png`.** The baby Frostnip (A) and the crystal egg (B) stay in the folder, for an icon test later or for an event.

## Thumbnails

1. A squad of four in front of the world 1 boss, with the logo.
2. Eggs of all seven rarities hatching, with two of the starters.
3. The eight worlds.
4. A squad facing a secret boss in the Void Rift.

The dragons, bosses, eggs and worlds are the ones in the game. The poses are staged, and the starters in thumbnail 2 are drawn larger than in play.

## Ad and home-page set (first version, 2026-12-25)

Seven different ideas in `assets/store/ads/`, built by `python3 assets/store/build_ads.py`. They are meant to be tested against each other. Nothing is uploaded, and Filip has not approved them yet.

| File | Idea | Why it might win |
|---|---|---|
| `ad_giant` | A baby breathes frost at Vulkarra's huge head | One clear story, hot against cold colours |
| `ad_hatch` | Babies stare at a cracking Mythic egg | Curiosity: the picture does not show what is inside |
| `ad_pick` | The three starters | A choice the player really makes in the first minute |
| `ad_roar` | Blazehorn close up | Matches the icon |
| `ad_rarity` | A Common next to a Secret | Shows the collecting goal |
| `ad_fight` | A squad of four against the World 1 boss | Closest to play |
| `ad_winter` | Snowpuff and Hollyhorn in World 2 | Only until the event ends on February 14, 2027 |

Checked on 2026-12-25:

- Ad pictures and home-page thumbnails are 16:9, 1920 x 1080. The home page takes 2 to 5 active ones, under 3 MB each. A campaign takes up to 25, shown evenly, with results for each picture ([thumbnails](https://create.roblox.com/docs/production/promotion/thumbnails), [Ads Manager](https://create.roblox.com/docs/production/promotion/ads-manager)). Review can take 48 hours.
- Two counts of popular games found that most have one big subject and few or no words ([905 games](https://clipclip.io/guides/roblox-thumbnail-ctr), [1,000 games](https://vizzbees.com/blog/what-makes-a-high-ctr-thumbnail)). Both come from companies that sell thumbnail tools and neither has click data, so our own test decides.
- Not checked: Roblox's newest ad policy post, because the developer forum was down.

Everything shown is in the game, but the scenes are staged: the long breath beams are drawn for the picture, and in play the dragons fire shots. Watch how many players leave in the first minute, not only the clicks.

## Description

Paste from `assets/store/page/`. Both are under Roblox's 1000 characters.

- `description_winter.txt`: until February 14, 2027.
- `description_after_event.txt`: the same text without the event. Swap it in when the event ends.

Compared with the version of December 22, the winter event and "70+ dragons" are new. The game has 78, counting all forms of Sugarmaw as one. The season pass is not mentioned, because it stays off sale until the game is public.

## Upload pack

| Where on Roblox | What |
|---|---|
| Name | Dragon Hatchers |
| Icon | `assets/store/icon_c_roar.png` (512 x 512) |
| Description | `assets/store/page/description_winter.txt` |
| Game page and home page thumbnails | the ones Filip picks from `assets/store/ads/` (2 to 5 on the home page) |
| Ad campaign pictures | the same ones; review can take 48 hours |

## Before publishing

- Check that everything in the description works in the build that goes live, including a real phone and tablet (so far only checked at phone size in Studio).
- Fill in Roblox's content questionnaire with Filip's answers.
- Upload only after Filip has picked the thumbnails and said yes to changing the page.
