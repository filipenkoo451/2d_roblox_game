# UI style

16-bit pixel art: night blue panels, thick gold rims with corner studs, chunky buttons with a lower lip that sinks when pressed.

- **One art pixel is one unit.** `Kit` multiplies by a whole or half number (`App.pixelScale`): 1 on a phone, 3 on a full 1080p screen. Never use `UIScale` or scale-sized text.
- **Font:** `Arcade`, always at 8, 16 or 24 units. A letter is as wide as it is tall, so a 100-unit label holds 12 letters.
- **Colours** are in `Config/UiTheme.luau`. Rarity colours only ever mean rarity, and the rarity's name is written next to them.
- **Layout:** the HUD hugs the edges and stays clear of Roblox's own buttons (`GuiService.TopbarInset`). Windows are a fixed 586 x 276 units, so they fit the smallest phone, and the menu tiles stay visible as tabs.
- **Fingers:** main buttons are at least 34 units high, menu tiles 44 wide.
- **Can't be undone** (salvage) takes a second tap on "SURE?".

## Art

`assets/ui/draw_icons.py` draws the icons, `assets/ui/build_atlas.py` draws the frames and packs everything into one `ui_atlas_<look>.png` per window color plus `src/client/UI/Atlas.luau`. To swap in better art for an icon, replace its PNG in `assets/ui/icons/` and run `build_atlas.py`.

After any atlas change: upload every `ui_atlas_<look>.png` and put the new ids in `UiTheme.Looks` in the same PR. The sprite positions and the image must match.

## See-through frames and colors

- `UiTheme.SeeThrough` sets how much of the world shines through windows, cards and plates; `UiTheme.WINDOW_SHADE` how dark the world gets behind an open window. Text and icons stay solid.
- Menu tiles: a 32 px icon centered right above its label. On low screens it stands out over the top edge.
- `UiTheme.SecretBossLevel` is measured: `player-sim` with a secret boss fight every two minutes, three regular players for 80 days (2026-12-22). Below it by more than 4 levels a squad practically never wins.

## Numbers and room around text

- Every number goes through `Format.short`: at most 6 letters (`15.2QA`, then `1.2E45`), `INF` for infinite and `0` for broken values. `tests/specs/format.luau` checks it.
- A label that shows a live number gets `fit = true`: if it still gets too long, the text shrinks inside its box. Bars do this by themselves.
- A bar with text is at least 14 units high, so the outlined letters fill about two thirds of it. The font only looks right at 8 units (or 16), so make the box bigger instead of the text smaller.

## Roblox's own windows

`src/client/UI/RobloxUi.luau` closes the chat at the start, puts it in the middle between our menus, hides it while a window or scene is open, and turns the player list off. Studio screenshots leave these windows out: check them on a real server.

## The winter event

- `Screens/Season.luau` reads every reward and price from `Config/Season`, so a change there needs no change here. The way in, the snow (`Snow.luau`) and the screen show only while `State.season` exists.
- The pass can only be bought from the window that lists everything it gives. Its price is the live one from Roblox; without it nothing can be bought.
- The Claw Cane is `assets/ui/claw_cane.png` (48 px, id in `UiTheme.CANE_IMAGE`). The pass dragon's looks are the dragon ids in the season's `forms`; all of them are drawn at the same size, because the growth is in the pictures.
- The snow is made of 44 small frames, no picture. It stops with the "world effects" switch and with Roblox's reduced motion setting.

## The winter event's own look

Only the winter event window, its pass and flavor windows and the EVENT button are red and white (Filip, 2026-12-25); every other window stays night blue.

- The pictures are in `assets/ui/winter.png`, drawn by `assets/ui/build_winter.py`. After a change, upload it and put the id into `UiTheme.WINTER_IMAGE` in the same PR as `WinterAtlas.luau`. While that is empty, the event uses the normal look.
- Whole windows are drawn at their real size, because candy stripes can't be stretched. A new window size needs an entry in `WINDOWS` in that script.
- A screen with `winter = true` gets a kit that takes these frames first, and uses `UiTheme.Winter` for its colors. Red text needs a dark card behind it.
- Snowflakes, blinking lights and sparkles are in `UI/Winter.luau`. They stay still with Roblox's reduced motion setting.
