# The Roblox page

Filip approved the page five, icon, name, genre and description for upload on 2026-12-26. Making the game public still needs Filip's go-ahead.

Pictures are in `assets/store/` and are built from the game's own sprites by `python3 assets/store/build_store.py`. The lettering is the font Jersey 25 (free under the OFL, licence next to it).

## Roblox's rules (checked 2026-12-22)

- **Icon:** square, 512 x 512 or larger. Roblox shrinks it to about 150 px, so it has to read at that size.
- **Real display sizes** (measured on a computer, 2026-12-26): Roblox keeps a 768 x 432 copy of a thumbnail and shows it at 640 x 360 on the game page; home page tiles use a 384 x 216 copy at 245 x 138; the icon is a 256 px copy at 150. Fine pixel detail smears, so check every new picture at these sizes.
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

On 2026-12-26 Filip found the icon and thumbnails blurry and picked "Smooth and sharp": the same pictures redrawn with clean, smooth lines. Later that day Filip found them "plain" and approved a more striking version: the same dragons on dark blue and purple backgrounds with stronger fire, light and colour. The icon to use is now `icon_c_roar_striking.png`; `icon_c_roar_sharp.png` and `icon_c_roar.png` are older versions.

## Thumbnails

1. A squad of four in front of the world 1 boss, with the logo.
2. Eggs of all seven rarities hatching, with two of the starters.
3. The eight worlds.
4. A squad facing a secret boss in the Void Rift.

The dragons, bosses, eggs and worlds are the ones in the game. The poses are staged, and the starters in thumbnail 2 are drawn larger than in play.

## Ad and home-page set (chosen 2026-12-26)

Files: `assets/store/thumbnails/`, 1920 x 1080, each under Roblox's 3 MB. Drawn fresh for this size from our own dragons, not enlarged from the sprites. Filip rejected a first set of enlarged sprites, marked favourites among 38 new pictures and approved the page five on 2026-12-26.

| Use | Pictures |
|---|---|
| Roblox page and home page | 13 oops, 14 winter event, 15 common and secret, 17 70+ dragons, 38 dream team |
| First ads | 01, 05, 06, 13, 15, 16, 17, 34, 37, 38 |

- After February 14, 2027, swap 14 (winter event) for another one, for example 06.
- "1 IN 5,000" (05) is the real Secret chance at the Summon Altar. Change or remove the picture if the odds change. "70+ dragons" is true with 78.
- No picture may suggest that a baby grows into another dragon: the game doesn't have that, except for Sugarmaw.
- Roblox's limits (checked 2026-12-25): 2 to 5 active home-page thumbnails under 3 MB each; up to 25 pictures in a campaign, shown evenly, with results for each ([thumbnails](https://create.roblox.com/docs/production/promotion/thumbnails), [Ads Manager](https://create.roblox.com/docs/production/promotion/ads-manager)). Review can take 48 hours.
- Which picture wins is unknown until real players see them. Watch how many players leave in the first minute, not only the clicks.

## Description

Paste from `assets/store/page/`. Both are under Roblox's 1000 characters.

- `description_winter.txt`: until February 14, 2027.
- `description_after_event.txt`: the same text without the event. Swap it in when the event ends.

Compared with the version of December 22, the winter event and "70+ dragons" are new. The game has 78, counting all forms of Sugarmaw as one. The season pass is not mentioned, because it stays off sale until the game is public.

## Upload pack

Status 2026-12-26: name, genre, winter description, icon and the five thumbnails are on Roblox (game page and home page tab, all five active). The game is still private. The ad pictures are not uploaded.

| Where on Roblox | What |
|---|---|
| Name | Dragon Hatchers |
| Genre | Simulation, Idle |
| Icon | `assets/store/icon_c_roar_striking.png` (512 x 512) |
| Description | `assets/store/page/description_winter.txt` |
| Game page and home page thumbnails | `assets/store/thumbnails/` 13, 14, 15, 17, 38 |
| Ad campaign pictures | see the table above; review can take 48 hours |

## Logo and banners

- `assets/store/logo_hatchling.png`: the new logo with a baby dragon hatching from the egg, transparent. For videos, the Roblox group and similar. The icon stays the red dragon.
- `assets/store/banners/roblox_group_banner.png`: 1440 x 456. The size comes from a [forum answer](https://devforum.roblox.com/t/group-banner-size/4147171), not from Roblox itself.
- `assets/store/banners/discord_banner.png`: 1920 x 1080 without text, because [Discord](https://support.discord.com/hc/en-us/articles/360028716472) advises against logos and text there.
- Neither banner is uploaded yet.

## Before publishing

- Check that everything in the description works in the build that goes live, including a real phone and tablet (so far only checked at phone size in Studio).
- Fill in Roblox's content questionnaire with Filip's answers.
