#!/usr/bin/env python3
"""Build the UI sprite atlas, once for every window color.

Draws the pixel frames, bars and small glyphs, adds every PNG in icons/, packs them into
ui_atlas_<look>.png and writes the matching table to src/client/UI/Atlas.luau. The sprites sit at
the same places in every look.

    python3 assets/ui/build_atlas.py [LOOK]

Frames marked "tint" are greyscale: the game colours them with ImageColor3.
After changing the atlas, upload it again and update the look's `atlas` in src/shared/Config/UiTheme.luau.
"""
import os
import subprocess
import sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
LUAU = os.path.join(HERE, "..", "..", "src", "client", "UI", "Atlas.luau")
SIZE = 512
PAD = 2

GOLD = [(255, 236, 150), (247, 196, 76), (201, 128, 40), (120, 66, 28)]
# Window colors, the same names as in UiTheme.Looks: outline, then the window from light to dark.
LOOKS = {
    "GreenBlue": ((6, 20, 28), [(70, 196, 186), (28, 122, 122), (18, 86, 92), (10, 60, 68), (6, 38, 46)]),
    "NightBlue": ((8, 14, 34), [(92, 142, 240), (48, 88, 176), (32, 62, 128), (20, 42, 96), (12, 26, 62)]),
    "Purple": ((18, 11, 36), [(150, 112, 240), (98, 68, 182), (70, 46, 134), (52, 32, 106), (34, 20, 72)]),
}
LOOK = sys.argv[1] if len(sys.argv) > 1 else None
INK, BASE = LOOKS[LOOK or "NightBlue"]


def rgba(c, a=255):
    if isinstance(c, int):
        c = (c, c, c)
    return (*c, a)


def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def rect(im, x0, y0, x1, y1, c, a=255):
    im.paste(rgba(c, a), (x0, y0, x1, y1))


def ring(im, inset, c, cut=0):
    """1 px outline at `inset`, with `cut` px missing at each corner (a stepped round corner)."""
    w, h = im.size
    x0, y0, x1, y1 = inset, inset, w - 1 - inset, h - 1 - inset
    for x in range(x0 + cut, x1 - cut + 1):
        im.putpixel((x, y0), rgba(c)); im.putpixel((x, y1), rgba(c))
    for y in range(y0 + cut, y1 - cut + 1):
        im.putpixel((x0, y), rgba(c)); im.putpixel((x1, y), rgba(c))


def edges(im, inset, top, bottom, cut=0):
    """Lit top and left, shaded bottom and right."""
    w, h = im.size
    x0, y0, x1, y1 = inset, inset, w - 1 - inset, h - 1 - inset
    for x in range(x0 + cut, x1 - cut + 1):
        im.putpixel((x, y0), rgba(top)); im.putpixel((x, y1), rgba(bottom))
    for y in range(y0 + cut, y1 - cut + 1):
        im.putpixel((x0, y), rgba(top)); im.putpixel((x1, y), rgba(bottom))


def panel_gold():
    im = new(28, 28)
    rect(im, 1, 1, 27, 27, INK)
    ring(im, 0, INK, 2)
    for p in ((1, 1), (26, 1), (1, 26), (26, 26)):
        im.putpixel(p, rgba(INK))
    edges(im, 1, GOLD[0], GOLD[2], 1)
    edges(im, 2, GOLD[1], GOLD[2], 0)
    edges(im, 3, GOLD[2], GOLD[3], 0)
    ring(im, 4, INK)
    rect(im, 5, 5, 23, 23, BASE[3])
    edges(im, 5, BASE[1], BASE[2])
    # corner studs
    for cx, cy in ((3, 3), (22, 3), (3, 22), (22, 22)):
        rect(im, cx - 1, cy - 1, cx + 4, cy + 4, INK)
        rect(im, cx, cy, cx + 3, cy + 3, GOLD[1])
        im.putpixel((cx, cy), rgba(GOLD[0])); im.putpixel((cx + 1, cy), rgba(GOLD[0])); im.putpixel((cx, cy + 1), rgba(GOLD[0]))
        im.putpixel((cx + 2, cy + 2), rgba(GOLD[3]))
    return im, 10


def panel_dark():
    im = new(16, 16)
    rect(im, 1, 1, 15, 15, BASE[3])
    ring(im, 0, INK, 1)
    edges(im, 1, BASE[0], BASE[1])
    ring(im, 2, BASE[4])
    return im, 5


def plate():
    """HUD plate: gold rim, dark centre, slim enough for a 24 px bar."""
    im = new(20, 20)
    rect(im, 1, 1, 19, 19, INK)
    ring(im, 0, INK, 1)
    edges(im, 1, GOLD[0], GOLD[2], 1)
    edges(im, 2, GOLD[1], GOLD[3], 0)
    ring(im, 3, INK)
    rect(im, 4, 4, 16, 16, BASE[3])
    rect(im, 4, 4, 16, 5, BASE[2])
    return im, 7


def inset():
    im = new(12, 12)
    rect(im, 1, 1, 11, 11, BASE[4])
    ring(im, 0, INK, 1)
    for x in range(1, 11):
        im.putpixel((x, 1), rgba(INK)); im.putpixel((x, 10), rgba(BASE[2]))
    return im, 4


def button(pressed=False):
    """Tint. Thick lower lip that disappears when pressed."""
    im = new(16, 20)
    top = 3 if pressed else 0
    lip = 2 if pressed else 5
    rect(im, 1, top + 1, 15, 19, 150)
    for x in range(1, 15):
        im.putpixel((x, top), rgba(INK)); im.putpixel((x, 19), rgba(INK))
    for y in range(top + 1, 19):
        im.putpixel((0, y), rgba(INK)); im.putpixel((15, y), rgba(INK))
    rect(im, 1, top + 1, 15, 19 - lip + 1, 214)
    rect(im, 1, top + 1, 15, top + 2, 255)
    rect(im, 1, top + 1, 2, 19 - lip, 255)
    rect(im, 14, top + 2, 15, 19 - lip, 180)
    rect(im, 1, 19 - lip + 1, 15, 19 - lip + 2, 110)
    return im, (5, 6, 11, 13)


def tile():
    """Tint. Square menu tile with a lighter upper half."""
    im = new(20, 20)
    rect(im, 1, 1, 19, 19, 190)
    ring(im, 0, INK, 1)
    edges(im, 1, 255, 120)
    edges(im, 2, 226, 150)
    rect(im, 3, 3, 17, 17, 205)
    rect(im, 2, 15, 18, 17, 168)
    return im, (6, 6, 14, 13)


def slot():
    """Tint. Item cell: bright rim, dark tinted middle."""
    im = new(16, 16)
    rect(im, 1, 1, 15, 15, 62)
    ring(im, 0, INK, 1)
    edges(im, 1, 255, 170)
    edges(im, 2, 200, 120)
    ring(im, 3, INK)
    rect(im, 4, 10, 12, 12, 84)
    return im, (6, 6, 10, 9)


def select():
    im = new(16, 16)
    ring(im, 0, INK, 1)
    ring(im, 1, (255, 255, 255))
    ring(im, 2, GOLD[1])
    ring(im, 3, INK)
    return im, 6


def bar_back():
    im = new(8, 8)
    rect(im, 1, 1, 7, 7, BASE[4])
    ring(im, 0, INK)
    rect(im, 1, 1, 7, 2, (10, 5, 24))
    return im, 3


def bar_fill():
    im = new(4, 6)
    rect(im, 0, 0, 4, 6, 205)
    rect(im, 0, 0, 4, 1, 255)
    rect(im, 0, 1, 4, 2, 235)
    rect(im, 0, 5, 4, 6, 150)
    return im, (1, 2, 3, 4)


def pill():
    im = new(12, 12)
    rect(im, 1, 1, 11, 11, 190)
    ring(im, 0, INK, 1)
    rect(im, 1, 1, 11, 2, 240)
    rect(im, 1, 10, 11, 11, 130)
    return im, 4


def ribbon():
    """Tint. Full-width skill banner."""
    im = new(8, 24)
    rect(im, 0, 0, 8, 24, 175)
    rect(im, 0, 0, 8, 1, INK); rect(im, 0, 23, 8, 24, INK)
    rect(im, 0, 1, 8, 3, 255); rect(im, 0, 21, 8, 23, 255)
    rect(im, 0, 3, 8, 4, 120); rect(im, 0, 20, 8, 21, 120)
    return im, (2, 6, 6, 18)


def glyph(rows, colors):
    im = new(max(map(len, rows)), len(rows))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in colors:
                im.putpixel((x, y), rgba(colors[ch]))
    return im


def outline(im, c=INK):
    out = new(im.width + 2, im.height + 2)
    for y in range(im.height):
        for x in range(im.width):
            if im.getpixel((x, y))[3]:
                for dx, dy in ((0, 1), (2, 1), (1, 0), (1, 2)):
                    out.putpixel((x + dx, y + dy), rgba(c))
    out.alpha_composite(im, (1, 1))
    return out


def rays():
    """Tint. Sunburst for the hatch reveal: hard-edged pixel wedges that fade in steps."""
    import math
    n = 96
    im = new(n, n)
    c = (n - 1) / 2
    for y in range(n):
        for x in range(n):
            dx, dy = x - c, y - c
            r = math.hypot(dx, dy)
            if r > c:
                continue
            wedge = (math.atan2(dy, dx) / (2 * math.pi) * 12) % 1
            if wedge < 0.5:
                im.putpixel((x, y), rgba(255, [230, 180, 120, 60][min(3, int(r / c * 4))]))
    return im


W = {"#": 255, "+": 200, "-": 140}
GLYPHS = {
    "close": outline(glyph(["##...##", "###.###", ".#####.", "..###..", ".#####.", "###.###", "##...##"], W)),
    "plus": outline(glyph(["..##..", "..##..", "######", "######", "..##..", "..##.."], W)),
    "check": outline(glyph(["......##", ".....###", "##..###.", "######..", ".####...", "..##...."], W)),
    "arrow": outline(glyph(["##...", "####.", "#####", "####.", "##..."], W)),
    "fast": outline(glyph(["#...#...", "##..##..", "###.###.", "########", "###.###.", "##..##..", "#...#..."], W)),
    "pause": outline(glyph(["##.##"] * 7, W)),
    "star": outline(glyph(["...#...", "..##+..", "#######", ".####+.", "..##+..", ".##.+#.", ".#...+."], W)),
    "dot": outline(glyph([".####.", "##----", "#-####", "#####-", "####--", ".#---."],
                         {"#": (240, 62, 82), "-": (180, 30, 60)})),
    "lock": outline(glyph(["..####..", ".#+..+#.", ".#....#.", "########", "#++++++-", "#++--++-", "#++--++-", "--------"], W)),
}

FRAMES = {
    "panel": panel_gold(), "card": panel_dark(), "plate": plate(), "inset": inset(),
    "button": button(), "button_down": button(True), "tile": tile(), "slot": slot(),
    "select": select(), "bar_back": bar_back(), "bar_fill": bar_fill(), "pill": pill(), "ribbon": ribbon(),
}


def dragon_shadow():
    """Tint. Stand-in for a dragon that has no uploaded sprite yet: a shaded silhouette."""
    src = Image.open(os.path.join(HERE, "..", "sprites", "dragons", "dragon_ember.png")).convert("RGBA")
    im = src.crop(src.getbbox()).resize((49, 50), Image.NEAREST)
    out = new(49, 50)
    for y in range(50):
        for x in range(49):
            r, g, b, a = im.getpixel((x, y))
            if a:
                v = 70 + min(185, int((r * 0.5 + g * 0.35 + b * 0.15) * 1.7))
                out.putpixel((x, y), rgba(v))
    return out


def main():
    items = {}
    for name, (im, cut) in FRAMES.items():
        c = cut if isinstance(cut, tuple) else (cut, cut, im.width - cut, im.height - cut)
        items[name] = (im, c)
    for name, im in GLYPHS.items():
        items[name] = (im, None)
    items["rays"] = (rays(), None)
    items["dragon_shadow"] = (dragon_shadow(), None)
    for f in sorted(os.listdir(os.path.join(HERE, "icons"))):
        if f.endswith(".png"):
            items[f[:-4]] = (Image.open(os.path.join(HERE, "icons", f)).convert("RGBA"), None)

    atlas = new(SIZE, SIZE)
    rows = []
    x = y = shelf = PAD
    y = PAD
    shelf = 0
    for name, (im, cut) in sorted(items.items(), key=lambda kv: (-kv[1][0].height, kv[0])):
        if x + im.width + PAD > SIZE:
            x, y, shelf = PAD, y + shelf + PAD, 0
        assert y + im.height + PAD <= SIZE, "atlas full: raise SIZE to 1024"
        # Repeat the border pixels outward so stretched edges never sample a neighbour.
        if cut:
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                atlas.paste(im, (x + dx, y + dy), im)
            atlas.paste(im, (x, y))
        else:
            atlas.paste(im, (x, y))
        s = ", slice = Rect.new(%d, %d, %d, %d)" % cut if cut else ""
        rows.append((name, "\t%s = { x = %d, y = %d, w = %d, h = %d%s }," % (name, x, y, im.width, im.height, s)))
        x += im.width + PAD
        shelf = max(shelf, im.height)
    atlas.save(os.path.join(HERE, "ui_atlas_%s.png" % LOOK))
    with open(LUAU, "w", encoding="utf-8", newline="\n") as f:
        f.write("--!strict\n-- Generated by assets/ui/build_atlas.py. Don't edit by hand.\n\n")
        f.write("export type Entry = { x: number, y: number, w: number, h: number, slice: Rect? }\n\n")
        f.write("local Atlas: { [string]: Entry } = {\n" + "\n".join(r for _, r in sorted(rows)) + "\n}\n\nreturn Atlas\n")
    print(len(items), "sprites, used height", y + shelf)


if __name__ == "__main__":
    if LOOK:
        main()
    else:
        for name in LOOKS:
            subprocess.run([sys.executable, __file__, name], check=True)
