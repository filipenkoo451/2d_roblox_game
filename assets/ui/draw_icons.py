#!/usr/bin/env python3
"""Draw the 32 px UI icons and the summon altar into icons/.

Each icon is a stack of shapes. Every shape gets the same treatment, so the set looks like one
hand: light from the top left in stepped bands, a bright rim, a dark rim, then one dark outline
around the whole icon. Replace any PNG in icons/ with better art and it will be used instead;
just don't run this again for that name (pass names to redraw only those).

    python3 assets/ui/draw_icons.py [name ...] && python3 assets/ui/build_atlas.py
"""
import colorsys, math, os, random, sys
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
INK = (24, 14, 40)
N = 32


def shift(c, light, hue=0.0):
    h, l, s = colorsys.rgb_to_hls(*(v / 255 for v in c))
    # Shadows drift towards purple and lights towards yellow, as in 16-bit palettes.
    l = max(0, min(1, l * light if light < 1 else l + (1 - l) * (light - 1)))
    r, g, b = colorsys.hls_to_rgb((h + hue) % 1, l, s)
    return tuple(int(v * 255) for v in (r, g, b))


class Icon:
    def __init__(self, n=N):
        self.n = n
        self.im = Image.new("RGBA", (n, n), (0, 0, 0, 0))

    def add(self, mask, color, flat=False):
        px, m = self.im.load(), mask.load()
        box = mask.getbbox()
        if not box:
            return self
        x0, y0, x1, y1 = box
        ramp = [shift(color, 1.45), shift(color, 1.15), color, shift(color, 0.74), shift(color, 0.52)]
        inside = lambda x, y: 0 <= x < self.n and 0 <= y < self.n and m[x, y] > 0
        for y in range(y0, y1):
            for x in range(x0, x1):
                if not inside(x, y):
                    continue
                if flat:
                    px[x, y] = (*color, 255)
                    continue
                t = ((x - x0) / max(1, x1 - x0) * .45 + (y - y0) / max(1, y1 - y0) * .55)
                i = 1 if t < .3 else 2 if t < .68 else 3
                if not inside(x - 1, y) or not inside(x, y - 1):
                    i = max(0, i - 1)
                if not inside(x + 1, y) or not inside(x, y + 1):
                    i = min(4, i + 1)
                px[x, y] = (*ramp[i], 255)
        return self

    def _mask(self):
        im = Image.new("L", (self.n, self.n), 0)
        d = ImageDraw.Draw(im)
        d.fontmode = "1"
        return im, d

    def poly(self, pts, color, flat=False):
        im, d = self._mask(); d.polygon(pts, 255)
        return self.add(im, color, flat)

    def oval(self, x0, y0, x1, y1, color, flat=False):
        im, d = self._mask(); d.ellipse((x0, y0, x1, y1), 255)
        return self.add(im, color, flat)

    def box(self, x0, y0, x1, y1, color, flat=False):
        im, d = self._mask(); d.rectangle((x0, y0, x1, y1), 255)
        return self.add(im, color, flat)

    def line(self, pts, w, color, flat=False):
        im, d = self._mask(); d.line(pts, 255, w)
        return self.add(im, color, flat)

    def ring(self, x0, y0, x1, y1, w, color):
        im, d = self._mask(); d.ellipse((x0, y0, x1, y1), outline=255, width=w)
        return self.add(im, color)

    def arc(self, x0, y0, x1, y1, a, b, w, color):
        im, d = self._mask(); d.arc((x0, y0, x1, y1), a, b, 255, w)
        return self.add(im, color)

    def dots(self, pts, color):
        for x, y in pts:
            self.im.putpixel((x, y), (*color, 255))
        return self

    def ink(self):
        """Dark line around everything drawn so far, so parts added later read as separate."""
        src = self.im.copy(); s = src.load(); p = self.im.load()
        for y in range(self.n):
            for x in range(self.n):
                if s[x, y][3] == 0 and any(0 <= x + a < self.n and 0 <= y + b < self.n and s[x + a, y + b][3] for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    p[x, y] = (*INK, 255)
        return self

    def over(self, other, dx=0, dy=0):
        self.im.alpha_composite(other.im, (dx, dy)) if dx >= 0 and dy >= 0 else self.im.paste(other.im, (dx, dy), other.im)
        return self


STEEL, GOLD, RED, BLUE, GREEN = (168, 184, 208), (244, 184, 54), (222, 58, 60), (66, 132, 236), (76, 184, 84)
PURPLE, WOOD, LEATHER, CREAM, PINK = (160, 92, 232), (156, 96, 50), (176, 104, 54), (246, 226, 184), (240, 120, 190)
CYAN, ORANGE, WHITE, DARK, YELLOW = (84, 214, 240), (246, 134, 44), (246, 248, 255), (70, 58, 92), (255, 220, 70)
ICONS = {}


def icon(f):
    ICONS[f.__name__] = f
    return f


def mirror(i):
    j = Icon(i.n); j.im = i.im.transpose(Image.FLIP_LEFT_RIGHT)
    return j


@icon
def swords():
    a = Icon().poly([(26, 2), (29, 2), (29, 5), (12, 22), (9, 19)], STEEL).line([(27, 4), (11, 20)], 1, WHITE, True)
    a.poly([(6, 17), (8, 15), (16, 23), (14, 25)], GOLD).line([(9, 22), (4, 27)], 3, LEATHER).oval(2, 26, 5, 29, GOLD).ink()
    return mirror(a).over(a)


@icon
def dragon():
    i = Icon().poly([(10, 10), (3, 2), (5, 11), (8, 15)], CREAM).poly([(16, 8), (13, 1), (19, 6)], CREAM)
    i.poly([(4, 30), (5, 20), (2, 15), (8, 14), (12, 8), (20, 7), (24, 12), (30, 16), (30, 21), (26, 24), (18, 23), (18, 30)], RED)
    i.poly([(11, 30), (13, 23), (18, 23), (18, 30)], ORANGE).line([(20, 21), (29, 20)], 1, INK, True)
    i.poly([(4, 21), (1, 17), (6, 18)], ORANGE)
    i.box(17, 12, 20, 16, YELLOW, True).box(19, 12, 20, 16, INK, True).dots([(17, 12)], WHITE).dots([(28, 16), (27, 21), (24, 21)], WHITE).dots([(28, 17)], INK)
    return i.ink()


@icon
def helmet():
    i = Icon().poly([(8, 9), (1, 2), (3, 13), (7, 17)], GOLD).poly([(23, 9), (30, 2), (28, 13), (24, 17)], GOLD).ink()
    i.poly([(6, 28), (6, 13), (11, 6), (20, 6), (25, 13), (25, 28), (19, 28), (17, 20), (14, 20), (12, 28)], STEEL)
    i.poly([(14, 4), (17, 4), (18, 17), (13, 17)], GOLD).box(8, 16, 12, 18, INK, True).box(19, 16, 23, 18, INK, True)
    i.dots([(9, 17), (10, 17), (20, 17), (21, 17)], ORANGE)
    return i.ink()


def egg_shape(color, cx=16, y0=3, y1=29, w=10):
    i = Icon()
    im, d = i._mask()
    for y in range(y0, y1 + 1):
        t = (y - y0) / (y1 - y0)
        half = w * math.sqrt(max(0, 1 - (2 * t - 1) ** 2)) * (0.80 + 0.26 * t)
        if half > .8:
            d.line((round(cx - half), y, round(cx + half) - 1, y), 255)
    return i.add(im, color), im


def egg_with(color, marks):
    i, m = egg_shape(color)
    j = Icon(); marks(j)
    p, q, s = i.im.load(), j.im.load(), m.load()
    for y in range(N):
        for x in range(N):
            if s[x, y] and q[x, y][3] and s[max(0, x - 1), y] and s[min(31, x + 1), y]:
                p[x, y] = q[x, y]
    i.dots([(11, 9), (12, 8), (11, 10), (10, 11)], WHITE)
    return i.ink()


@icon
def egg_common():
    return egg_with((172, 172, 186), lambda j: [j.oval(x, y, x + r, y + r, (128, 128, 148)) for x, y, r in ((9, 15, 4), (18, 9, 3), (19, 20, 4), (12, 23, 3), (15, 14, 2))])


@icon
def egg_uncommon():
    return egg_with((92, 196, 92), lambda j: [j.poly([(x, y), (x + 4, y + 3), (x, y + 7), (x - 4, y + 3)], (48, 140, 74)) for x, y in ((11, 11), (20, 11), (16, 17), (8, 19), (24, 19), (12, 24), (20, 24))])


@icon
def egg_rare():
    return egg_with((74, 146, 246), lambda j: [j.line([(4 + k * 4, y + (k % 2) * 3) for k in range(7)], 2, (176, 226, 255), True) for y in (10, 17, 24)])


@icon
def egg_epic():
    def m(j):
        j.poly([(16, 9), (21, 16), (16, 23), (11, 16)], (246, 160, 255)).poly([(16, 13), (18, 16), (16, 19), (14, 16)], (110, 40, 180))
        for x, y in ((8, 21), (23, 21), (9, 12), (22, 12), (16, 26)):
            j.box(x, y, x + 1, y + 1, (246, 160, 255), True)
    return egg_with((156, 78, 226), m)


@icon
def egg_legendary():
    def m(j):
        for r, y in enumerate((8, 13, 18, 23)):
            for x in range(3 + (r % 2) * 3, 30, 6):
                j.arc(x, y, x + 6, y + 6, 0, 180, 1, (188, 110, 20))
        j.poly([(16, 11), (20, 16), (16, 21), (12, 16)], RED)
    return egg_with((255, 196, 58), m)


@icon
def egg_mythic():
    def m(j):
        for pts in ([(16, 3), (13, 9), (17, 13), (12, 19), (15, 24), (12, 29)], [(17, 13), (23, 16), (25, 22)], [(13, 9), (7, 13)], [(12, 19), (6, 21)]):
            j.line(pts, 2, (255, 170, 40), True); j.line(pts, 1, (255, 240, 130), True)
    return egg_with((206, 38, 48), m)


@icon
def egg_secret():
    i, m = egg_shape((250, 120, 220))
    p, s = i.im.load(), m.load()
    for y in range(N):
        for x in range(N):
            if s[x, y]:
                h = ((x + y * 1.4) // 4 * 4 / 52) % 1
                l = .74 if x + y < 26 else .62 if x + y < 38 else .5
                p[x, y] = (*(int(v * 255) for v in colorsys.hls_to_rgb(h, l, .95)), 255)
    for x, y in ((12, 12), (20, 17), (13, 22)):
        i.line([(x - 2, y), (x + 2, y)], 1, WHITE, True).line([(x, y - 2), (x, y + 2)], 1, WHITE, True)
    return i.ink()


@icon
def egg_pet():
    return egg_with((255, 160, 206), lambda j: [j.oval(x, y, x + 4, y + 4, WHITE) for x, y in ((8, 14), (16, 8), (20, 15), (13, 19), (20, 23), (9, 24))])


def nest_part(i, y=19):
    i.poly([(2, y), (29, y), (27, y + 8), (22, y + 11), (9, y + 11), (4, y + 8)], WOOD)
    rng = random.Random(4)
    for k in range(13):
        x, yy = rng.randint(3, 22), rng.randint(y + 1, y + 9)
        i.line([(x, yy), (x + rng.randint(4, 7), yy + rng.choice((-2, -1, 1, 2)))], 1, rng.choice(((206, 146, 78), (104, 58, 34), (228, 176, 104))), True)
    for x, dx in ((3, -2), (28, 2), (9, -2), (23, 2)):
        i.line([(x, y + 2), (x + dx, y - 3)], 1, (206, 146, 78), True)
    return i


@icon
def nest():
    i = Icon().oval(3, 15, 28, 24, (84, 48, 34))
    return nest_part(i).ink()


@icon
def egg_nest():
    e, _ = egg_shape(CREAM, 16, 2, 26, 9)
    e.oval(11, 9, 14, 12, ORANGE).oval(18, 6, 20, 8, ORANGE).oval(18, 14, 21, 17, ORANGE).ink()
    return nest_part(e, 18).ink()


@icon
def pet():
    i = Icon()
    for x, y in ((2, 11), (8, 3), (17, 3), (23, 11)):
        i.oval(x, y, x + 6, y + 8, CREAM)
    return i.poly([(16, 13), (23, 19), (25, 25), (21, 29), (16, 27), (11, 29), (7, 25), (9, 19)], CREAM).ink()


@icon
def map():
    i = Icon().poly([(2, 7), (11, 4), (11, 25), (2, 28)], CREAM).poly([(11, 4), (20, 7), (20, 28), (11, 25)], (226, 196, 142)).poly([(20, 7), (29, 4), (29, 25), (20, 28)], CREAM)
    i.poly([(3, 20), (8, 16), (11, 18), (11, 24), (3, 27)], GREEN).poly([(20, 8), (28, 6), (28, 11), (22, 13)], BLUE)
    for x, y in ((7, 12), (10, 13), (13, 16), (16, 18)):
        i.box(x, y, x + 1, y, RED, True)
    i.line([(21, 17), (26, 22)], 2, RED).line([(26, 17), (21, 22)], 2, RED)
    return i.ink()


@icon
def shop():
    i = Icon().box(5, 14, 26, 28, WOOD).box(8, 17, 16, 22, INK, True).box(9, 18, 15, 21, YELLOW).box(19, 17, 24, 28, (96, 54, 36))
    i.dots([(20, 23)], GOLD)
    for k in range(6):
        c = RED if k % 2 == 0 else WHITE
        x = 2 + k * 4.7
        i.poly([(4 + k * 4, 4), (8 + k * 4, 4), (x + 4.7, 12), (x, 12)], c).oval(x, 10, x + 4, 15, c)
    return i.ink()


@icon
def orb():
    i = Icon().poly([(8, 30), (11, 24), (21, 24), (24, 30)], GOLD).ink()
    i.oval(5, 3, 26, 24, (132, 62, 220)).oval(9, 8, 22, 21, (196, 96, 250)).arc(9, 8, 22, 21, 30, 250, 2, (250, 190, 255)).arc(12, 11, 19, 18, 200, 60, 2, CYAN)
    i.box(9, 7, 11, 8, WHITE, True).box(8, 9, 9, 10, WHITE, True).ink()
    i.poly([(5, 15), (3, 24), (10, 26), (7, 21)], GOLD).poly([(26, 15), (28, 24), (21, 26), (24, 21)], GOLD)
    return i.ink()


@icon
def coin():
    i = Icon().oval(3, 3, 28, 28, GOLD).ring(6, 6, 25, 25, 2, (206, 130, 34))
    for x in (11, 15, 19):
        i.poly([(x, 9), (x + 3, 11), (x + 1, 22), (x - 2, 20)], (176, 96, 24))
    return i.dots([(8, 7), (9, 6), (7, 8), (10, 5)], WHITE).ink()


@icon
def gem():
    i = Icon().poly([(8, 5), (23, 5), (30, 13), (16, 29), (1, 13)], (58, 176, 232))
    i.poly([(8, 5), (11, 13), (1, 13)], (120, 224, 250)).poly([(8, 5), (23, 5), (20, 13), (11, 13)], (190, 246, 255)).poly([(23, 5), (30, 13), (20, 13)], (92, 200, 244))
    i.poly([(11, 13), (20, 13), (16, 29)], (84, 204, 246)).poly([(20, 13), (30, 13), (16, 29)], (36, 118, 200))
    return i.dots([(12, 7), (13, 7), (14, 7), (12, 8)], WHITE).ink()


@icon
def essence():
    i = Icon().box(12, 2, 19, 5, WOOD).box(13, 6, 18, 11, (180, 220, 230)).oval(5, 10, 26, 30, (150, 206, 216)).oval(7, 13, 24, 28, (40, 150, 90))
    i.poly([(16, 11), (21, 19), (20, 25), (16, 27), (11, 25), (10, 19), (13, 18)], (110, 240, 130)).poly([(16, 18), (18, 22), (16, 25), (13, 22)], (230, 255, 190))
    return i.dots([(9, 16), (9, 17), (10, 15)], WHITE).ink()


def star_pts(cx, cy, r, inner):
    return [(cx + (r if k % 2 == 0 else inner) * math.sin(k * math.pi / 5), cy - (r if k % 2 == 0 else inner) * math.cos(k * math.pi / 5)) for k in range(10)]


@icon
def star_dust():
    i = Icon().poly(star_pts(15, 17, 14, 6), YELLOW).poly(star_pts(15, 17, 7, 3), (255, 244, 170)).ink()
    for x, y in ((27, 5), (4, 5)):
        i.line([(x - 2, y), (x + 2, y)], 1, WHITE, True).line([(x, y - 2), (x, y + 2)], 1, WHITE, True)
    return i


@icon
def shard():
    i = Icon().poly([(9, 30), (4, 18), (8, 12), (13, 22)], (120, 60, 200)).poly([(22, 30), (28, 20), (25, 14), (19, 22)], (120, 60, 200)).ink()
    return i.poly([(11, 30), (9, 13), (16, 2), (22, 12), (21, 30)], PURPLE).poly([(16, 2), (18, 13), (16, 30), (11, 30), (9, 13)], (206, 150, 255)).ink()


@icon
def chest():
    i = Icon().poly([(3, 14), (5, 6), (26, 6), (28, 14)], (186, 112, 52)).box(3, 14, 28, 27, WOOD)
    for x in (4, 24):
        i.box(x, 7, x + 3, 27, GOLD)
    return i.box(3, 13, 28, 15, GOLD).box(13, 11, 18, 19, GOLD).box(15, 14, 16, 17, INK, True).ink()


@icon
def scroll():
    i = Icon().box(7, 5, 24, 26, CREAM).box(4, 3, 27, 7, (226, 196, 142)).box(4, 24, 27, 28, (226, 196, 142))
    for y, w in ((10, 12), (13, 9), (16, 12)):
        i.box(10, y, 9 + w, y, (150, 104, 70), True)
    return i.oval(17, 17, 23, 23, RED).ink()


@icon
def book():
    """The codex: a leather book with a dragon eye on the cover."""
    i = Icon().box(5, 24, 27, 28, CREAM).box(4, 3, 27, 25, (150, 62, 150)).box(4, 3, 8, 28, (104, 40, 116)).ink()
    i.box(24, 4, 26, 7, GOLD).box(24, 21, 26, 24, GOLD).oval(11, 8, 23, 20, GOLD).ink()
    return i.poly([(17, 9), (20, 14), (17, 19), (14, 14)], DARK)


@icon
def trophy():
    i = Icon().ring(3, 5, 12, 15, 2, GOLD).ring(19, 5, 28, 15, 2, GOLD).poly([(8, 3), (23, 3), (22, 13), (18, 19), (13, 19), (9, 13)], GOLD)
    return i.box(14, 19, 17, 23, GOLD).box(9, 24, 22, 28, WOOD).poly(star_pts(15.5, 10, 4, 2), WHITE).ink()


@icon
def key():
    i = Icon().ring(3, 3, 17, 17, 4, GOLD).line([(15, 15), (26, 26)], 4, GOLD).line([(20, 25), (24, 21)], 3, GOLD).line([(24, 29), (28, 25)], 3, GOLD).ink()
    return i.oval(7, 7, 13, 13, (206, 90, 210)).ink()


@icon
def ticket():
    i = Icon().poly([(2, 12), (24, 4), (29, 18), (7, 27)], RED).ink()
    i.poly([(8, 13), (21, 8), (24, 17), (11, 22)], CREAM)
    return i.poly(star_pts(16, 15, 5, 2.4), GOLD)


@icon
def calendar():
    i = Icon().box(3, 6, 28, 28, CREAM).box(3, 6, 28, 12, RED).box(8, 2, 10, 9, STEEL).box(21, 2, 23, 9, STEEL).ink()
    for y in (15, 21):
        for x in (6, 12, 18, 24):
            i.box(x, y, x + 2, y + 2, (170, 130, 90), True)
    return i.box(17, 20, 22, 25, GREEN).ink()


def present(i, top):
    """The wrapped box, from `top` down."""
    i.box(4, top, 27, 29, RED).ink()
    return i.box(13, top, 18, 29, GOLD)


@icon
def gift():
    i = present(Icon(), 15).box(2, 10, 29, 16, (236, 84, 78)).box(13, 10, 18, 16, GOLD).ink()
    i.ring(5, 1, 16, 10, 3, GOLD).ring(15, 1, 26, 10, 3, GOLD).box(13, 5, 18, 10, YELLOW)
    return i.ink()


@icon
def gift_open():
    i = Icon().poly([(5, 14), (26, 14), (24, 19), (7, 19)], (96, 22, 40), True)
    i = present(i, 17)
    return i.poly([(1, 11), (12, 14), (11, 19), (0, 16)], (236, 84, 78)).poly([(30, 11), (19, 14), (20, 19), (31, 16)], (236, 84, 78)).ink()


@icon
def pointer():
    return Icon().poly([(3, 11), (15, 11), (15, 4), (28, 16), (15, 28), (15, 21), (3, 21)], GOLD).ink()


@icon
def xp():
    i = Icon().poly(star_pts(16, 16, 14, 6.5), (170, 110, 246)).ink()
    return i.poly(star_pts(16, 16, 7, 3.4), (226, 200, 255))


@icon
def slow():
    i = Icon().oval(9, 4, 26, 21, (92, 150, 246)).ring(13, 8, 22, 17, 2, (190, 222, 255)).ink()
    return i.poly([(2, 27), (4, 19), (8, 18), (10, 22), (28, 22), (30, 27)], CYAN).line([(4, 19), (2, 13)], 2, CYAN).line([(7, 18), (8, 12)], 2, CYAN).ink()


@icon
def weaken():
    i = Icon().poly([(12, 2), (19, 2), (19, 13), (15, 16), (12, 13)], STEEL).ink()
    i.poly([(13, 19), (16, 21), (20, 18), (20, 23), (13, 23)], STEEL).box(8, 23, 24, 25, GOLD).box(14, 25, 18, 30, WOOD).ink()
    return i.poly([(24, 3), (28, 3), (28, 10), (31, 10), (26, 16), (21, 10), (24, 10)], PINK).ink()


@icon
def stun():
    i = Icon().ring(2, 9, 29, 24, 3, (246, 246, 255)).ink()
    for x, y, r in ((7, 10, 6), (24, 11, 6), (16, 22, 8)):
        i.poly(star_pts(x, y, r, r * .46), YELLOW)
    return i.ink()


@icon
def warn():
    return Icon().poly([(16, 2), (30, 28), (2, 28)], RED).ink().box(14, 10, 17, 19, WHITE).box(14, 22, 17, 25, WHITE)


@icon
def cog():
    i = Icon()
    for k in range(8):
        a = k * math.pi / 4
        i.line([(16, 16), (16 + 13 * math.cos(a), 16 + 13 * math.sin(a))], 6, STEEL)
    i.oval(5, 5, 26, 26, STEEL).ink()
    return i.oval(11, 11, 20, 20, DARK).ink()


@icon
def music():
    i = Icon().poly([(11, 5), (27, 2), (27, 9), (11, 12)], PURPLE).box(11, 6, 14, 25, PURPLE).box(24, 4, 27, 22, PURPLE)
    return i.oval(4, 20, 14, 28, PURPLE).oval(17, 17, 27, 25, PURPLE).ink()


@icon
def speaker():
    i = Icon().poly([(3, 11), (9, 11), (17, 4), (17, 27), (9, 20), (3, 20)], CYAN).ink()
    return i.arc(14, 9, 24, 22, -60, 60, 3, WHITE).arc(14, 4, 30, 27, -60, 60, 3, WHITE).ink()


@icon
def saddle():
    i = Icon().line([(9, 17), (7, 27)], 2, (120, 66, 38)).line([(22, 17), (24, 27)], 2, (120, 66, 38)).ink()
    for x in (4, 21):
        i.poly([(x + 2, 22), (x + 4, 22), (x + 6, 29), (x, 29)], GOLD).box(x + 2, 25, x + 4, 27, INK, True)
    i.ink().poly([(6, 13), (25, 13), (23, 23), (8, 23)], (196, 52, 60)).line([(8, 22), (23, 22)], 1, GOLD, True).ink()
    return i.poly([(3, 5), (7, 4), (12, 10), (20, 10), (24, 5), (28, 7), (26, 15), (20, 18), (11, 18), (5, 15)], LEATHER).box(14, 13, 17, 16, GOLD).ink()


@icon
def armor():
    i = Icon().oval(1, 5, 11, 15, GOLD).oval(20, 5, 30, 15, GOLD).ink()
    i.poly([(7, 5), (12, 5), (16, 9), (19, 5), (24, 5), (25, 18), (21, 28), (10, 28), (6, 18)], STEEL)
    return i.line([(16, 9), (16, 27)], 1, (92, 104, 140), True).line([(9, 21), (22, 21)], 1, (92, 104, 140), True).poly([(16, 11), (20, 15), (16, 20), (12, 15)], GOLD).poly([(16, 13), (18, 15), (16, 18), (14, 15)], RED).ink()


@icon
def crown():
    i = Icon().poly([(3, 25), (2, 8), (9, 15), (16, 4), (22, 15), (29, 8), (28, 25)], GOLD).box(3, 22, 28, 27, (226, 154, 40))
    for x, y in ((2, 7), (15, 3), (28, 7)):
        i.oval(x - 1, y - 2, x + 2, y + 1, WHITE)
    return i.poly([(16, 13), (19, 17), (16, 21), (13, 17)], BLUE).box(7, 24, 9, 25, RED, True).box(22, 24, 24, 25, RED, True).ink()


@icon
def claws():
    i = Icon()
    for k in range(3):
        x = 4 + k * 8
        i.poly([(x, 21), (x + 1, 10), (x + 6, 1), (x + 6, 12), (x + 5, 21)], STEEL)
    return i.ink().poly([(1, 20), (29, 20), (27, 29), (4, 29)], LEATHER).box(1, 20, 29, 22, GOLD).ink()


@icon
def tail():
    i = Icon().line([(3, 29), (10, 22)], 3, GOLD).ink()
    cx, cy = 18, 14
    for k in range(8):
        a = k * math.pi / 4
        i.poly([(cx + 13 * math.cos(a), cy + 13 * math.sin(a)), (cx + 7 * math.cos(a + .5), cy + 7 * math.sin(a + .5)), (cx + 7 * math.cos(a - .5), cy + 7 * math.sin(a - .5))], WHITE)
    return i.oval(10, 6, 26, 22, (112, 122, 156)).box(13, 9, 15, 10, WHITE, True).ink()


@icon
def wings():
    a = Icon()
    for k, (x, y) in enumerate(((1, 3), (1, 10), (3, 17), (6, 23))):
        a.poly([(14, 12 + k * 2), (x, y), (x + 1, y + 6), (13, 18 + k * 3)], (120, 190, 250) if k % 2 else WHITE)
    a.poly([(11, 8), (15, 7), (15, 28), (11, 24)], GOLD).ink()
    return mirror(a).over(a)


@icon
def charm():
    i = Icon().arc(6, -6, 25, 16, 0, 180, 2, GOLD).ink().oval(5, 11, 26, 31, GOLD).oval(9, 15, 22, 27, (40, 110, 70)).poly([(16, 15), (21, 21), (16, 27), (10, 21)], (90, 230, 130))
    return i.dots([(14, 18), (13, 19), (14, 19)], WHITE).ink()


@icon
def hourglass():
    i = Icon().poly([(7, 5), (24, 5), (24, 9), (17, 16), (24, 23), (24, 27), (7, 27), (7, 23), (14, 16), (7, 9)], (186, 226, 240))
    i.poly([(10, 9), (21, 9), (16, 15)], YELLOW).poly([(16, 19), (21, 26), (10, 26)], YELLOW).line([(16, 14), (16, 20)], 1, YELLOW, True)
    return i.box(5, 2, 26, 5, GOLD).box(5, 27, 26, 30, GOLD).ink()


@icon
def fire():
    i = Icon().poly([(17, 1), (20, 9), (25, 8), (28, 18), (26, 26), (19, 30), (11, 30), (5, 25), (4, 17), (9, 11), (12, 14)], (232, 68, 36))
    return i.poly([(17, 10), (22, 18), (22, 25), (17, 29), (11, 28), (8, 22), (11, 17), (14, 20)], ORANGE).poly([(16, 19), (19, 24), (16, 28), (12, 26), (13, 22)], (255, 240, 130)).ink()


@icon
def frost():
    i = Icon(); c = 15.5
    for k in range(6):
        a = k * math.pi / 3 + math.pi / 6
        p = lambda r, b=a: (c + r * math.cos(b), c + r * math.sin(b))
        i.line([(c, c), p(14)], 3, (140, 218, 255))
        for s in (-1, 1):
            i.line([p(8), (p(8)[0] + 5 * math.cos(a + s * .9), p(8)[1] + 5 * math.sin(a + s * .9))], 2, (140, 218, 255))
    return i.poly([(16, 11), (20, 16), (16, 20), (11, 16)], WHITE).ink()


@icon
def nature():
    i = Icon().poly([(28, 3), (29, 14), (24, 23), (14, 26), (7, 24), (6, 16), (11, 8), (19, 4)], (88, 194, 76)).line([(26, 6), (3, 29)], 2, (48, 124, 56), True)
    return i.line([(19, 13), (19, 7)], 1, (48, 124, 56), True).line([(14, 18), (14, 11)], 1, (48, 124, 56), True).line([(19, 13), (26, 14)], 1, (48, 124, 56), True).line([(14, 18), (22, 20)], 1, (48, 124, 56), True).ink()


@icon
def storm():
    return Icon().poly([(18, 1), (6, 17), (14, 17), (10, 30), (26, 12), (17, 12), (23, 1)], YELLOW).line([(18, 3), (10, 15)], 1, WHITE, True).ink()


@icon
def light():
    i = Icon()
    for k in range(8):
        a = k * math.pi / 4
        i.poly([(16 + 15 * math.cos(a), 16 + 15 * math.sin(a)), (16 + 9 * math.cos(a + .35), 16 + 9 * math.sin(a + .35)), (16 + 9 * math.cos(a - .35), 16 + 9 * math.sin(a - .35))], ORANGE)
    return i.oval(7, 7, 24, 24, YELLOW).oval(10, 10, 19, 19, (255, 246, 180)).ink()


@icon
def shadow():
    i = Icon(); m, d = i._mask(); d.ellipse((3, 2, 29, 29), 255); d.ellipse((11, -1, 32, 21), 0)
    i.add(m, (124, 74, 204)).ink()
    return i.line([(20, 8), (24, 8)], 1, WHITE, True).line([(22, 6), (22, 10)], 1, WHITE, True).dots([(27, 14), (17, 12)], WHITE)


@icon
def shield():
    pts = [(16, 2), (28, 5), (28, 16), (24, 24), (16, 30), (7, 24), (3, 16), (3, 5)]
    i = Icon().poly(pts, GOLD).poly([(16 + (x - 16) * .74, 15 + (y - 15) * .76) for x, y in pts], BLUE)
    return i.poly([(14, 8), (17, 8), (17, 23), (14, 23)], WHITE).poly([(9, 13), (22, 13), (22, 16), (9, 16)], WHITE).ink()


@icon
def heart():
    i = Icon(); m, d = i._mask()
    d.ellipse((2, 4, 16, 18), 255); d.ellipse((15, 4, 29, 18), 255); d.polygon([(3, 14), (28, 14), (16, 29), (15, 29)], 255)
    return i.add(m, (232, 52, 78)).box(7, 8, 9, 9, WHITE, True).box(6, 10, 7, 12, WHITE, True).ink()


def eyes(i, xs, y, h=3):
    for x in xs:
        i.box(x, y, x + 1, y + h - 1, INK, True); i.dots([(x, y)], WHITE)
    return i


@icon
def pet_fairy():
    a = Icon().oval(1, 5, 14, 17, (170, 244, 170)).oval(4, 16, 13, 26, (120, 220, 150)).ink()
    i = mirror(a).over(a)
    i.poly([(13, 17), (18, 17), (22, 28), (9, 28)], GREEN).oval(9, 6, 22, 19, (255, 220, 180)).poly([(8, 12), (9, 5), (16, 2), (22, 5), (23, 12), (19, 8), (12, 9)], (250, 150, 60))
    return eyes(i, (12, 18), 12).ink()


@icon
def pet_wyvern():
    i = Icon().poly([(12, 16), (1, 5), (2, 20), (8, 23)], (250, 190, 70)).ink()
    i.line([(8, 27), (2, 28), (2, 24)], 2, ORANGE).oval(6, 15, 20, 29, ORANGE).oval(12, 18, 19, 28, (255, 226, 150)).oval(12, 5, 28, 19, ORANGE)
    return eyes(i.poly([(15, 6), (12, 1), (18, 5)], CREAM).poly([(22, 5), (23, 1), (26, 7)], CREAM), (18, 24), 10, 4).ink()


@icon
def pet_sprite():
    i = fire(); i.poly([(16, 12), (22, 18), (22, 26), (17, 29), (12, 28), (8, 23), (10, 17)], (255, 206, 80))
    return eyes(i, (11, 18), 20, 3).box(14, 25, 16, 25, INK, True)


@icon
def pet_beetle():
    i = Icon()
    for y in (13, 19, 25):
        i.line([(3, y), (28, y)], 2, DARK)
    i.oval(10, 3, 21, 13, (60, 74, 110)).line([(12, 4), (8, 1)], 1, INK, True).line([(19, 4), (23, 1)], 1, INK, True).ink()
    i.oval(5, 8, 26, 30, (44, 186, 180)).poly([(16, 9), (23, 15), (21, 26), (16, 29), (10, 26), (8, 15)], (126, 240, 226)).line([(16, 9), (16, 29)], 1, (24, 104, 116), True)
    return eyes(i, (12, 18), 6, 2).ink()


@icon
def pet_cloud():
    i = Icon(); m, d = i._mask()
    for b in ((1, 13, 14, 26), (7, 5, 22, 20), (16, 9, 30, 25), (8, 14, 24, 28)):
        d.ellipse(b, 255)
    return eyes(i.add(m, (222, 236, 255)), (11, 19), 14, 4).box(14, 20, 17, 20, INK, True).box(9, 19, 10, 19, PINK, True).box(21, 19, 22, 19, PINK, True).ink()


@icon
def pet_owl():
    i = Icon().poly([(6, 4), (12, 7), (19, 7), (25, 4), (26, 20), (21, 29), (10, 29), (5, 20)], (226, 160, 50)).oval(10, 16, 21, 28, (255, 232, 170))
    i.oval(6, 7, 15, 16, WHITE).oval(16, 7, 25, 16, WHITE)
    return eyes(i, (10, 20), 10, 4).poly([(14, 15), (17, 15), (16, 19)], ORANGE).ink()


@icon
def pet_cat():
    a = Icon().poly([(12, 18), (1, 9), (3, 16), (2, 22), (7, 21), (9, 25)], (110, 60, 170)).ink()
    i = mirror(a).over(a)
    i.oval(9, 17, 22, 30, (150, 90, 214)).oval(7, 6, 24, 20, (150, 90, 214)).poly([(7, 12), (7, 2), (13, 7)], (150, 90, 214)).poly([(18, 7), (24, 2), (24, 12)], (150, 90, 214))
    for x in (10, 19):
        i.box(x, 11, x + 2, 14, (190, 255, 120), True); i.box(x + 1, 11, x + 1, 14, INK, True)
    return i.dots([(15, 15), (16, 15)], PINK).ink()


def altar():
    n = 128
    i = Icon(n); p = i.im.load(); rng = random.Random(9)
    cx, cy = 64, 48
    for y in range(n):
        for x in range(n):
            d = math.hypot(x - cx, (y - cy) * 1.05)
            band = min(5, int((d + (3 if (x + y) % 2 else 0)) // 13))
            p[x, y] = (*[(92, 56, 168), (70, 42, 138), (54, 32, 112), (40, 24, 88), (30, 18, 68), (22, 13, 52)][band], 255)
    for x, h in [(k * 9, rng.randint(6, 26)) for k in range(15)]:
        i.poly([(x - 6, 0), (x + 7, 0), (x, h)], (44, 30, 84))
    # Portal: a swirl of light in stepped colours.
    for y in range(n):
        for x in range(n):
            dx, dy = x - cx, (y - cy) * .94
            d = math.hypot(dx, dy)
            if d < 31:
                s = (math.atan2(dy, dx) / (2 * math.pi) * 3 + d / 15) % 1
                c = [(82, 220, 250), (120, 120, 250), (170, 80, 240), (110, 44, 190)][int(s * 4)]
                if d < 8: c = (250, 250, 255)
                elif d < 13: c = (200, 240, 255) if s < .6 else (150, 180, 255)
                elif d > 28: c = (236, 180, 255)
                p[x, y] = (*c, 255)
    # Dais.
    stone = (112, 104, 150)
    for k, (w, y) in enumerate(((58, 108), (47, 98), (36, 89))):
        i.box(cx - w, y, cx + w, y + 14, shift(stone, .62)).oval(cx - w, y - 8, cx + w, y + 8, shift(stone, 1 - k * .02))
    i.oval(cx - 26, 85, cx + 26, 94, (150, 80, 230)).oval(cx - 18, 87, cx + 18, 92, (226, 170, 255))
    for x in range(-50, 51, 14):
        i.box(cx + x, 112, cx + x + 3, 117, (196, 110, 255))
    # Dragon statues.
    s = Icon(n); c = (132, 128, 172)
    s.poly([(4, 104), (26, 104), (24, 94), (6, 94)], shift(c, .7)).poly([(8, 94), (6, 78), (10, 66), (9, 56), (15, 48), (24, 47), (34, 54), (34, 59), (24, 60), (20, 66), (25, 78), (24, 94)], c)
    s.poly([(10, 72), (0, 50), (0, 82), (8, 86)], shift(c, .8)).poly([(14, 49), (6, 38), (18, 46)], GOLD).poly([(20, 48), (16, 36), (25, 48)], GOLD)
    s.box(22, 51, 25, 53, CYAN, True).line([(24, 58), (33, 57)], 1, INK, True)
    s.ink()
    i.over(s).over(mirror(s))
    for _ in range(34):
        x, y = rng.randint(24, 104), rng.randint(6, 92)
        i.box(x, y, x + rng.randint(0, 1), y + rng.randint(0, 1), rng.choice(((255, 226, 140), (190, 240, 255), (240, 190, 255))), True)
    return i


ICONS["altar"] = altar

if __name__ == "__main__":
    for name in sys.argv[1:] or ICONS:
        ICONS[name]().im.save(os.path.join(HERE, "icons", name + ".png"))
