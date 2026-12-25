#!/usr/bin/env python3
"""Draw the winter event's window skin: winter.png and src/client/UI/WinterAtlas.luau.

    python3 assets/ui/build_winter.py

Whole windows are drawn at their real size, because candy stripes can't be stretched. After a
change, upload winter.png again and update WINTER_IMAGE in src/shared/Config/UiTheme.luau.
"""
import math
import os
import random
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
LUAU = os.path.join(HERE, "..", "..", "src", "client", "UI", "WinterAtlas.luau")
SIZE = 1024
PAD = 2

INK = (30, 6, 14)
WINE = [(116, 18, 36), (98, 14, 31), (82, 11, 27), (67, 9, 23)]  # window, from top to bottom
HEADER = (150, 22, 42)
RED, RED_LIT, RED_DARK = (222, 34, 52), (255, 92, 100), (150, 16, 36)
WHITE, WHITE_LIT, WHITE_DARK = (244, 236, 240), (255, 255, 255), (196, 176, 196)
SNOW, SNOW_MID, SNOW_DARK = (255, 255, 255), (222, 236, 252), (164, 194, 232)
PINE = [(18, 74, 60), (26, 104, 74), (46, 140, 88)]
BULBS = [((255, 208, 64), (170, 104, 20)), ((96, 236, 120), (24, 116, 60)), ((112, 208, 255), (32, 92, 160)), ((255, 132, 190), (156, 40, 100))]

# How far a window's picture reaches past its frame: left and right, top, bottom.
SIDE, TOP, BOTTOM = 6, 10, 6
RIM = 7


def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def put(im, x, y, c, a=255):
    if 0 <= x < im.width and 0 <= y < im.height:
        if a < 255:
            r, g, b, back = im.getpixel((x, y))
            if back:
                c = tuple(round(n * a / 255 + o * (1 - a / 255)) for n, o in zip(c, (r, g, b)))
                a = back
        im.putpixel((x, y), (*c, a))


def rect(im, x0, y0, x1, y1, c, a=255):
    for y in range(y0, y1):
        for x in range(x0, x1):
            put(im, x, y, c, a)


def flake(kind):
    """White pixel snowflakes, 5, 7 and 11 px wide."""
    rows = {
        5: ["..#..", ".#.#.", "#.#.#", ".#.#.", "..#.."],
        7: ["...#...", ".#.#.#.", "..###..", "###.###", "..###..", ".#.#.#.", "...#..."],
        11: [".....#.....", "...#.#.#...", ".#..###..#.", "..#..#..#..", ".#.#.#.#.#.", "#####.#####",
             ".#.#.#.#.#.", "..#..#..#..", ".#..###..#.", "...#.#.#...", ".....#....."],
    }[kind]
    im = new(kind, kind)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == "#":
                put(im, x, y, WHITE_LIT)
    return im


def sparkle(n):
    im = new(n, n)
    c = n // 2
    for i in range(n):
        put(im, i, c, WHITE_LIT, 255 if abs(i - c) < c else 150)
        put(im, c, i, WHITE_LIT, 255 if abs(i - c) < c else 150)
    if n > 5:
        for dx, dy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            put(im, c + dx, c + dy, (255, 244, 190))
    return im


def stripe(x, y, wide=6):
    """Which color of the candy cane is here: diagonal, with a thin red line in the white."""
    p = (x + y) % (wide * 3)
    if p < wide + 1:
        return RED, RED_LIT, RED_DARK
    if p == wide + 5:
        return (240, 120, 134), (255, 150, 160), (190, 80, 104)
    return WHITE, WHITE_LIT, WHITE_DARK


def candy_rim(im, x0, y0, x1, y1, rim, wide=6):
    """A round candy cane bent around the rectangle, with ink on both sides."""
    for y in range(y0, y1):
        for x in range(x0, x1):
            d = min(x - x0, y - y0, x1 - 1 - x, y1 - 1 - y)
            if d >= rim:
                continue
            corner = min(x - x0, x1 - 1 - x) + min(y - y0, y1 - 1 - y)
            if corner < 2:
                continue
            if d == 0 or d == rim - 1 or corner == 2:
                put(im, x, y, INK)
                continue
            base, lit, dark = stripe(x, y, wide)
            put(im, x, y, lit if d == 2 else dark if d >= rim - 2 else base)


def mint(r):
    """A peppermint candy: a red and white pinwheel."""
    n = 2 * r + 1
    im = new(n, n)
    for y in range(n):
        for x in range(n):
            dx, dy = x - r, y - r
            d = math.hypot(dx, dy)
            if d > r + 0.3:
                continue
            if d > r - 0.8:
                put(im, x, y, INK)
                continue
            turn = (math.atan2(dy, dx) / (2 * math.pi) + d / r * 0.12) * 6 % 1
            base, lit, dark = (RED, RED_LIT, RED_DARK) if turn < 0.5 else (WHITE, WHITE_LIT, WHITE_DARK)
            put(im, x, y, lit if dx + dy < -r * 0.8 else dark if dx + dy > r * 0.8 else base)
    put(im, r, r, WHITE_LIT)
    return im


def drift(im, x0, x1, base, seed, high=6, low=5):
    """Snow lying on an edge at y = base: soft heaps above it, drips below."""
    rnd = random.Random(seed)
    waves = [(rnd.uniform(0.02, 0.05), rnd.uniform(0, 6.3), 1.0), (rnd.uniform(0.09, 0.15), rnd.uniform(0, 6.3), 0.6), (rnd.uniform(0.25, 0.4), rnd.uniform(0, 6.3), 0.3)]
    drips = [(rnd.uniform(0.12, 0.2), rnd.uniform(0, 6.3), 1.0), (rnd.uniform(0.3, 0.5), rnd.uniform(0, 6.3), 0.7)]
    for x in range(x0, x1):
        ends = min(1, (min(x - x0, x1 - 1 - x) + 1) / 7) ** 0.5
        up = sum(math.sin(x * f + p) * a for f, p, a in waves) / 1.9 * 0.5 + 0.5
        down = sum(math.sin(x * f + p) * a for f, p, a in drips) / 1.7 * 0.5 + 0.5
        t = base - round((2 + up * (high - 2)) * ends)
        b = base + round((1 + down ** 2 * low) * ends)
        for y in range(t, b + 1):
            put(im, x, y, SNOW_DARK if y == b else SNOW_MID if y >= b - 2 else SNOW)
        put(im, x, b + 1, INK, 120)
        if t > 0 and im.getpixel((x, t - 1))[3] == 0:
            put(im, x, t - 1, (70, 96, 150))


def garland(w):
    """The cord with its bulbs, and two overlays in which every other bulb glows."""
    h = 21
    cord, glow = new(w, h), [new(w, h), new(w, h)]
    bows = max(1, round(w / 76))
    span = (w - 1) / bows

    def sag(x):
        t = (x % span) / span
        return 1 + round(4 * t * (1 - t) * 7)
    for x in range(w):
        put(cord, x, sag(x), PINE[1])
        put(cord, x, sag(x) + 1, PINE[0])
        if x % 3 == 0:
            put(cord, x, sag(x) - 1, PINE[2])
    count = bows * 4
    for i in range(count):
        cx = round((i + 0.5) * (w - 1) / count)
        top = sag(cx) + 2
        lit, dim = BULBS[i % len(BULBS)]
        shape = [(-1, 1), (0, 1), (1, 1), (-1, 2), (0, 2), (1, 2), (-1, 3), (0, 3), (1, 3), (0, 4)]
        put(cord, cx, top, (190, 170, 120))
        for dx in (-2, 2):
            for dy in (1, 2, 3):
                put(cord, cx + dx, top + dy, INK)
        for dx, dy in ((-1, 4), (1, 4), (0, 5)):
            put(cord, cx + dx, top + dy, INK)
        for dx, dy in shape:
            put(cord, cx + dx, top + dy, dim)
        put(cord, cx - 1, top + 1, tuple((a + b) // 2 for a, b in zip(lit, dim)))
        g = glow[i % 2]
        for dy in range(-3, 9):
            for dx in range(-6, 7):
                d = math.hypot(dx, dy - 2.5)
                if d < 5.6:
                    put(g, cx + dx, top + dy, lit, 46 if d > 3.9 else 90)
        for dx, dy in shape:
            g.putpixel((cx + dx, top + dy), (*lit, 255))
        g.putpixel((cx - 1, top + 1), (*WHITE_LIT, 255)); g.putpixel((cx, top + 2), (*WHITE_LIT, 255))
    return cord, glow


def window(w, h, seed, cord_x, cord_w, header=28):
    im = new(w + 2 * SIDE, h + TOP + BOTTOM)
    x0, y0, x1, y1 = SIDE, TOP, SIDE + w, TOP + h
    # The inside: bands of wine red, a dithered row between two of them.
    for y in range(y0 + 3, y1 - 3):
        t = (y - y0 - header) / (h - header) * len(WINE)
        band = max(0, min(len(WINE) - 1, int(t)))
        near = t - band > 0.9 and band < len(WINE) - 1
        for x in range(x0 + 3, x1 - 3):
            c = WINE[band + 1] if near and (x + y) % 2 else WINE[band]
            put(im, x, y, HEADER if y < y0 + header else c)
    for x in range(x0 + 3, x1 - 3):
        put(im, x, y0 + header - 1, RED_DARK); put(im, x, y0 + header, INK)
    # Faint snowflakes, like wrapping paper.
    rnd = random.Random(seed)
    for row, y in enumerate(range(y0 + header + 6, y1 - 14, 21)):
        for column, x in enumerate(range(x0 + 12 + (row % 2) * 17, x1 - 14, 34)):
            size = (11, 7, 5)[(row + column * 2 + rnd.randrange(2)) % 3]
            art = flake(size)
            for fy in range(size):
                for fx in range(size):
                    if art.getpixel((fx, fy))[3]:
                        put(im, x + fx, y + fy, (255, 150, 160), 34)
    # Two pixels of the cane lie outside the frame, so the texts inside have more room.
    candy_rim(im, x0 - 2, y0 - 2, x1 + 2, y1 + 2, RIM)
    # A white plate, so the red close button stands out from the red.
    bx = x1 - 42
    rect(im, bx, y0 + 4, bx + 38, y0 + 30, INK)
    rect(im, bx + 1, y0 + 5, bx + 37, y0 + 29, WHITE_DARK)
    rect(im, bx + 1, y0 + 5, bx + 37, y0 + 28, WHITE_LIT)
    if cord_w:
        im.alpha_composite(garland(cord_w)[0], (x0 + cord_x, y0 + RIM - 1))
    drift(im, x0 - 2, x1 + 2, y0 + 1, seed)
    candy = mint(8)
    for cx, cy in ((x0 + 2, y1 - 3), (x1 - 3, y1 - 3)):
        im.alpha_composite(candy, (cx - 8, cy - 8))
    return im


def tile():
    """The EVENT button: candy cane around dark green."""
    im = new(44, 44)
    rect(im, 3, 3, 41, 41, PINE[0])
    rect(im, 4, 4, 40, 22, PINE[1])
    for x in range(4, 40):
        if x % 2:
            put(im, x, 22, PINE[1])
    candy_rim(im, 0, 0, 44, 44, 5, 4)
    return im


def tile_snow():
    im = new(48, 13)
    drift(im, 0, 48, 6, 5, 5, 5)
    return im


def card():
    im = new(16, 16)
    rect(im, 1, 1, 15, 15, (52, 6, 20))
    for i in range(16):
        for x, y in ((i, 0), (i, 15), (0, i), (15, i)):
            put(im, x, y, INK)
    for i in range(1, 15):
        put(im, i, 1, (255, 214, 220)); put(im, 1, i, (240, 170, 182))
        put(im, i, 14, (176, 70, 90)); put(im, 14, i, (176, 70, 90))
    for x, y in ((0, 0), (15, 0), (0, 15), (15, 15)):
        im.putpixel((x, y), (0, 0, 0, 0))
    return im


def bar_back():
    im = new(8, 8)
    rect(im, 0, 0, 8, 8, INK)
    rect(im, 1, 1, 7, 7, (74, 12, 30))
    rect(im, 1, 1, 7, 2, (20, 3, 10))
    return im


def scene():
    """The dragon's place: a snowy night, 186 x 104."""
    w, h = 186, 104
    im = new(w, h)
    sky = [(14, 20, 58), (20, 32, 80), (30, 48, 104), (46, 70, 132), (70, 98, 160)]
    for y in range(h):
        t = y / 78 * len(sky)
        band = min(len(sky) - 1, int(t))
        near = t - band > 0.8 and band < len(sky) - 1
        for x in range(w):
            put(im, x, y, sky[band + 1] if near and (x + y) % 2 else sky[band])
    rnd = random.Random(4)
    for _ in range(34):
        put(im, rnd.randrange(3, w - 3), rnd.randrange(3, 50), (200, 220, 255), rnd.choice((255, 160, 110)))
    for y in range(-9, 10):
        for x in range(-9, 10):
            if math.hypot(x, y) < 9.2:
                put(im, 27 + x, 21 + y, (255, 246, 214) if math.hypot(x + 2, y + 2) < 7.6 else (226, 214, 190))

    def ground(x, base, a, f, p):
        return round(base + math.sin(x * f + p) * a)

    def pine(cx, foot, tall):
        for i in range(tall):
            part = i % (tall // 3 + 1) / (tall // 3 + 1)
            half = round((1 + i * 0.24) * (0.62 + part * 0.5))
            for x in range(-half, half + 1):
                c = PINE[2] if x < -half // 3 else PINE[1] if x < half // 2 else PINE[0]
                put(im, cx + x, foot - tall + i, c)
            if part < 0.16 or i < 2:
                for x in range(-half, half + 1):
                    put(im, cx + x, foot - tall + i, SNOW if x < half // 2 else SNOW_MID)
        rect(im, cx - 1, foot, cx + 2, foot + 3, (84, 50, 40))
        for i in range(6, tall - 1, 5):
            x = round(math.sin(i * 1.7) * i * 0.13)
            lit = BULBS[i // 5 % 4][0]
            put(im, cx + x, foot - tall + i, lit); put(im, cx + x + 1, foot - tall + i, lit)
    for x in range(w):
        for y in range(ground(x, 66, 7, 0.045, 1), h):
            put(im, x, y, (104, 134, 190))
    for cx, tall in ((13, 34), (30, 25), (150, 26), (171, 38)):
        pine(cx, ground(cx, 78, 3, 0.05, 2) + 2, tall)
    for x in range(w):
        top = ground(x, 78, 3, 0.05, 2)
        for y in range(top, h):
            d = y - top
            c = (214, 230, 252) if d < 2 else (170, 196, 234) if d < 9 or (d < 11 and (x + y) % 2) else (140, 168, 214)
            put(im, x, y, c)
    for i in range(w):
        for y in (0, h - 1):
            put(im, i, y, INK)
    for i in range(h):
        for x in (0, w - 1):
            put(im, x, i, INK)
    for i in range(1, w - 1):
        put(im, i, 1, (255, 214, 220)); put(im, i, h - 2, (176, 70, 90))
    for i in range(1, h - 1):
        put(im, 1, i, (240, 170, 182)); put(im, w - 2, i, (176, 70, 90))
    return im


# Windows of the season screen: name, size, and where their lights hang.
WINDOWS = {"window": (586, 276, 1, 240, 298), "pass": (470, 250, 2, 144, 278), "flavor": (464, 226, 3, 162, 254)}


def main():
    items = {"scene": (scene(), None), "event_tile": (tile(), (20, 20, 24, 24)), "event_snow": (tile_snow(), None),
             "card": (card(), (5, 5, 11, 11)), "bar_back": (bar_back(), (3, 3, 5, 5)),
             "sparkle": (sparkle(9), None), "sparkle_small": (sparkle(5), None)}
    for n in (5, 7, 11):
        items["flake%d" % n] = (flake(n), None)
    for name, (w, h, seed, cord_x, cord_w) in WINDOWS.items():
        items[name] = (window(w, h, seed, cord_x, cord_w), None)
        for i, strip in enumerate(garland(cord_w)[1]):
            items["%s_lights%d" % (name, i + 1)] = (strip, None)
    sheet = new(SIZE, SIZE)
    rows = []
    x, y, shelf = PAD, PAD, 0
    for name, (im, cut) in sorted(items.items(), key=lambda kv: (-kv[1][0].height, kv[0])):
        if x + im.width + PAD > SIZE:
            x, y, shelf = PAD, y + shelf + PAD, 0
        assert y + im.height + PAD <= SIZE, "sheet full"
        sheet.paste(im, (x, y))
        s = ", slice = Rect.new(%d, %d, %d, %d)" % cut if cut else ""
        rows.append("\t%s = { x = %d, y = %d, w = %d, h = %d%s }," % (name, x, y, im.width, im.height, s))
        x += im.width + PAD
        shelf = max(shelf, im.height)
    sheet.save(os.path.join(HERE, "winter.png"))
    with open(LUAU, "w", encoding="utf-8", newline="\n") as f:
        f.write("--!strict\n-- Generated by assets/ui/build_winter.py. Don't edit by hand.\n\n")
        f.write("export type Entry = { x: number, y: number, w: number, h: number, slice: Rect? }\n")
        f.write("export type Window = { w: number, h: number, lightsX: number } -- frame size, and where its lights start\n\n")
        f.write("return {\n\tSIDE = %d, -- how far a window's picture reaches past its frame\n\tTOP = %d,\n\tLIGHTS_Y = %d,\n" % (SIDE, TOP, RIM - 1))
        f.write("\tWindows = {\n" + "".join("\t\t%s = { w = %d, h = %d, lightsX = %d },\n" % (n, d[0], d[1], d[3]) for n, d in WINDOWS.items()) + "\t} :: { [string]: Window },\n")
        f.write("\tSprites = {\n" + "\n".join("\t" + r for r in sorted(rows)) + "\n\t} :: { [string]: Entry },\n}\n")
    print(len(items), "sprites, used height", y + shelf)


if __name__ == "__main__":
    main()
