"""Builds the ad and home-page thumbnails from the game's own sprites.

Run from anywhere: python3 assets/store/build_ads.py [name ...]   (needs Pillow and numpy)
Every picture is drawn small, on one pixel grid, and enlarged to 1920 x 1080 at the end.
Keep words off the bottom edge: Roblox puts the player count there.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_store import egg, mask, outline, text  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/store/ads"
DRAGONS = ROOT / "assets/sprites/dragons"
WHITE, INK = (255, 255, 255, 255), (24, 12, 36, 255)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - 0.47

FIRE = [(150, 20, 24), (226, 52, 20), (255, 112, 16), (255, 176, 32), (255, 228, 96), (255, 252, 224)]
FROST = [(30, 74, 170), (40, 128, 226), (72, 184, 250), (140, 222, 255), (206, 244, 255), (255, 255, 255)]
LEAF = [(16, 96, 52), (32, 146, 62), (84, 196, 66), (156, 230, 84), (220, 250, 140), (255, 255, 230)]
GOLD = [(170, 92, 8), (222, 136, 12), (250, 184, 28), (255, 218, 80), (255, 240, 160), (255, 255, 236)]
BOLT = [(62, 50, 190), (70, 96, 240), (96, 164, 255), (166, 214, 255), (255, 240, 150), (255, 255, 255)]


# ---------- sprites ----------
def dragon(name, attack=False, flip=False):
    path = DRAGONS / (f"anim/{name}/attack.png" if attack else f"dragon_{name}.png")
    im = Image.open(path).convert("RGBA")
    return im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if flip else im


def boss(name):
    im = Image.open(ROOT / f"assets/sprites/bosses/boss_{name}.png").convert("RGBA")
    return im.crop(im.getbbox())


def double(im):
    """Scale2x: twice the size with smooth steps, so big things keep the same pixel grid."""
    a = np.pad(np.array(im), ((1, 1), (1, 1), (0, 0)), "edge")
    p, up, dn = a[1:-1, 1:-1], a[:-2, 1:-1], a[2:, 1:-1]
    lf, rt = a[1:-1, :-2], a[1:-1, 2:]
    eq = lambda x, y: (x == y).all(-1)
    out = np.repeat(np.repeat(p, 2, 0), 2, 1)
    ok = ~eq(up, dn) & ~eq(lf, rt)
    for y, x, v, h in ((0, 0, up, lf), (0, 1, up, rt), (1, 0, dn, lf), (1, 1, dn, rt)):
        m = ok & eq(v, h)
        out[y::2, x::2][m] = v[m]
    return Image.fromarray(out)


def tint(im, colour, amount, side=None):
    """Light a sprite with a colour; side 'left' or 'right' fades it across the sprite."""
    a = np.array(im).astype(np.float32)
    w = np.full(im.width, 1.0) if side is None else np.linspace(0, 1, im.width)
    w = (w[::-1] if side == "left" else w)[None, :, None] * amount
    a[..., :3] = a[..., :3] * (1 - w) + np.array(colour) * w
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def paste(im, sp, x, y):
    x, y = int(x), int(y)
    im.alpha_composite(sp, (max(0, x), max(0, y)), (max(0, -x), max(0, -y)))


def shadow(im, cx, y, w, a=110):
    s = Image.new("RGBA", im.size)
    ImageDraw.Draw(s).ellipse((cx - w, y - 4, cx + w, y + 4), fill=(10, 5, 25, a))
    im.alpha_composite(s)


# ---------- light, drawn as pixels ----------
def bands(v, palette, alpha=255):
    """0..1 field to flat colour bands with an ordered dither; below 0 is see-through."""
    h, w = v.shape
    d = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
    k = np.floor(v * len(palette) + d * 0.8)
    out = np.zeros((h, w, 4), np.uint8)
    out[..., :3] = np.array(palette)[k.clip(0, len(palette) - 1).astype(int)]
    out[..., 3] = np.where(k >= 0, alpha, 0)
    return Image.fromarray(out)


def noise(w, h, cells, seed):
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    for i in range(3):
        n = rng.random((cells[1] * 2**i + 1, cells[0] * 2**i + 1)).astype(np.float32)
        out += np.array(Image.fromarray(n).resize((w, h), Image.Resampling.BICUBIC)) / 2**i
    return out / 1.75 - 0.5


def burst(w, h, cx, cy, palette, n=14, rot=0.0, reach=1.0, contrast=0.16):
    """Sunburst backdrop: palette runs from the edge to the hot middle."""
    y, x = np.mgrid[0:h, 0:w]
    r = np.hypot(x - cx, y - cy) / np.hypot(w, h)
    ray = ((np.arctan2(y - cy, x - cx) / (2 * np.pi) * n + rot) % 1 < 0.5) * contrast
    return bands((1 - r / (0.72 * reach)).clip(0, 0.999) * (1 - contrast) + ray, palette)


def glow(im, cx, cy, r, colour, steps=4, a=52):
    y, x = np.mgrid[0 : im.height, 0 : im.width]
    v = 1 - np.hypot(x - cx, y - cy) / r
    d = np.tile(BAYER, (im.height // 4 + 1, im.width // 4 + 1))[: im.height, : im.width]
    k = np.floor(v * steps + d * 0.8 + 1).clip(0, steps)
    out = np.zeros((im.height, im.width, 4), np.uint8)
    out[..., :3], out[..., 3] = colour, (k * a).clip(0, 255)
    im.alpha_composite(Image.fromarray(out))


def breath(im, start, end, width, palette, seed=1, tip=2.0):
    """A breath attack from start to end; width is the half width at the far end."""
    w, h = im.size
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = end[0] - start[0], end[1] - start[1]
    length = np.hypot(dx, dy)
    u = ((x - start[0]) * dx + (y - start[1]) * dy) / length
    v = ((y - start[1]) * dx - (x - start[0]) * dy) / length
    # noise is sampled along the breath, so the licks point the way it flies
    n = noise(400, 160, (9, 13), seed)
    ui = (u / length * 260).clip(0, 399).astype(int)
    vi = (v / width * 50 + 80).clip(0, 159).astype(int)
    t = (u / length).clip(0, 1.5)
    half = tip + (width - tip) * t**0.8
    f = 1.12 - np.abs(v) / half + n[vi, ui] * (0.5 + 0.9 * t) - 0.18 * t
    f[(u < 0)] = -1
    edge = 1 - (u - length * 0.86) / (length * 0.2)
    f = np.minimum(f, edge + n[vi, ui])
    f = np.where(f < 0, -1, f.clip(0, 0.999))
    im.alpha_composite(bands(f, palette))


def sparks(im, cx, cy, spread, palette, n, seed=3, big=2):
    rng = np.random.default_rng(seed)
    d = ImageDraw.Draw(im)
    for _ in range(n):
        x, y = int(rng.normal(cx, spread[0])), int(rng.normal(cy, spread[1]))
        s = int(rng.integers(1, big + 1))
        d.rectangle((x, y, x + s - 1, y + s - 1), fill=tuple(palette[int(rng.integers(2, 6))]) + (255,))


def snow(im, n, seed=5):
    rng = np.random.default_rng(seed)
    d = ImageDraw.Draw(im)
    for _ in range(n):
        x, y, s = int(rng.integers(im.width)), int(rng.integers(im.height)), int(rng.integers(1, 3))
        d.rectangle((x, y, x + s - 1, y + s - 1), fill=WHITE)


def words(s, size, light, mid, dark, rim=INK, thick=3):
    grad = [tuple(int(a + (b - a) * t) for a, b in zip(p, q)) for p, q in ((light, mid), (mid, dark)) for t in (0, 0.33, 0.66)]
    return text(s, size, grad, [(thick, rim)], 1)


def world(n, w, h, x=0, y=0):
    """A world in its winter dress, put together like the game does: far, near, snow layer."""
    im = Image.new("RGBA", (960, 270))
    for layer in (f"world{n}_far", f"world{n}_near", f"winter/world{n}"):
        a = Image.open(ROOT / f"assets/backgrounds/{layer}.png").convert("RGBA")
        for at in range(0, 960, a.width):
            im.alpha_composite(a, (at, 0))
    return im.crop((x, y, x + w, y + h))


# ---------- the pictures ----------
def roar():
    im = burst(192, 108, 118, 58, [(8, 30, 92), (10, 58, 146), (14, 98, 200), (32, 150, 236), (110, 210, 255)], 16, 0.2)
    d = outline(dragon("blazehorn", True), [(1, INK), (1, WHITE)])
    paste(im, d, -62, -6)
    m = (-62 + 2 + 171, -6 + 2 + 66)
    glow(im, m[0] + 22, m[1] + 8, 40, (255, 90, 10), a=26)
    breath(im, m, (222, 100), 44, FIRE, 12, 4)
    sparks(im, 150, 60, (26, 26), FIRE, 40)
    return im


def hatch():
    im = burst(320, 180, 160, 92, [(38, 8, 70), (74, 14, 92), (140, 24, 84), (222, 60, 40), (255, 140, 30), (255, 220, 110)], 18, 0.1)
    e = double(egg(5, 1))
    e = outline(e, [(2, INK), (2, (255, 236, 150, 255))])
    glow(im, 160, 92, 110, (255, 214, 90), a=44)
    for x in (20, 88, 232, 300):
        shadow(im, x, 170, 34)
    shadow(im, 160, 172, 56)
    paste(im, e, 160 - e.width // 2, 174 - e.height)
    glow(im, 160, 96, 34, (255, 244, 170), a=22)
    for n, x, y, f in (("snowpuff", 6, 150, 0), ("sproutwing", 314, 150, 1), ("frostnip", 58, 174, 0), ("ember", 262, 174, 1)):
        s = outline(dragon(n, True, bool(f)).crop(dragon(n, True, bool(f)).getbbox()), [(1, INK), (1, WHITE)])
        paste(im, s, x - s.width // 2, y - s.height)
    sparks(im, 160, 60, (60, 36), GOLD, 60)
    return im


def pick():
    im = Image.new("RGBA", (240, 135))
    sets = (
        ("ember", [(96, 8, 20), (170, 22, 20), (236, 70, 20), (255, 140, 30), (255, 206, 90)], 0),
        ("frostnip", [(10, 40, 130), (14, 80, 190), (24, 134, 236), (80, 194, 255), (190, 240, 255)], 80),
        ("sproutwing", [(8, 70, 44), (18, 112, 50), (48, 164, 50), (120, 214, 60), (214, 246, 130)], 160),
    )
    for n, pal, x in sets:
        p = burst(80, 135, 40, 82, pal, 12, 0.1, 0.8)
        s = outline(dragon(n), [(1, INK), (1, WHITE)])
        b = s.getbbox()
        paste(p, s, 80 - b[2] - 2 + (0 if n != "ember" else 4), 141 - b[3])
        im.paste(p, (x, 0))
    d = ImageDraw.Draw(im)
    for x in (80, 160):
        d.rectangle((x - 2, 0, x + 1, 135), fill=WHITE)
    t = words("PICK YOUR DRAGON", 30, (255, 255, 255), (255, 240, 150), (255, 190, 40))
    paste(im, t, 120 - t.width // 2, 5)
    return im


def giant():
    im = burst(320, 180, 214, 70, [(20, 6, 26), (52, 8, 30), (110, 16, 24), (186, 40, 16), (244, 104, 16), (255, 190, 60)], 16, 0.3, 0.95, 0.1)
    b = outline(double(boss("vulkarra")), [(2, (255, 170, 50, 255))])
    paste(im, b, 118, -86)
    g = Image.new("RGBA", im.size)
    ImageDraw.Draw(g).polygon([(0, 158), (60, 154), (150, 160), (320, 156), (320, 180), (0, 180)], fill=(18, 8, 18, 255))
    im.alpha_composite(g)
    s = outline(dragon("frostnip", True).crop(dragon("frostnip", True).getbbox()), [(1, INK), (1, WHITE)])
    glow(im, 56, 120, 70, (90, 200, 255), a=36)
    paste(im, s, 12, 166 - s.height)
    breath(im, (92, 132), (134, 104), 13, FROST, 7, 3)
    sparks(im, 170, 100, (90, 50), FIRE, 60)
    return im


def rarity():
    w, h = 320, 180
    im = burst(w, h, 214, 96, [(120, 40, 4), (186, 78, 6), (238, 132, 12), (255, 190, 40), (255, 236, 130), (255, 255, 230)], 18, 0.1)
    left = burst(w, h, 50, 110, [(38, 44, 60), (54, 62, 80), (74, 84, 104), (98, 110, 130)], 14, 0.2, 0.7, 0.1)
    m = Image.new("L", (w, h))
    ImageDraw.Draw(m).polygon([(0, 0), (128, 0), (96, h), (0, h)], fill=255)
    im.paste(left, (0, 0), m)
    ImageDraw.Draw(im).line([(128, -2), (96, h + 2)], fill=WHITE, width=4)
    s = outline(dragon("mossling").crop(dragon("mossling").getbbox()), [(1, INK), (1, WHITE)])
    shadow(im, 50, 156, 36)
    paste(im, s, 3, 158 - s.height)
    g = outline(dragon("goldenroot").crop(dragon("goldenroot").getbbox()), [(1, INK), (2, WHITE)])
    paste(im, g, 128, 180 - g.height + 14)
    sparks(im, 220, 80, (60, 50), GOLD, 50)
    t = words("COMMON", 26, (240, 244, 250), (196, 204, 216), (140, 150, 168))
    paste(im, t, 60 - t.width // 2, 10)
    t = words("SECRET", 36, (255, 255, 255), (255, 210, 255), (226, 90, 255))
    paste(im, t, 140, 6)
    return im


def fight():
    im = world(1, 480, 270)
    b = outline(boss("grumblemill"), [(1, INK), (1, WHITE)])
    shadow(im, 380, 256, 80)
    paste(im, b, 262, 262 - b.height)
    for n, x, y, a in (("blazehorn", 168, 254, 1), ("tempestfang", 98, 136, 0), ("frostnip", 48, 262, 1), ("sproutwing", 262, 264, 1)):
        s = dragon(n, bool(a))
        s = outline(s.crop(s.getbbox()), [(1, INK), (1, WHITE)])
        if n != "tempestfang":
            shadow(im, x, y - 3, s.width * 0.36, 70)
        paste(im, s, x - s.width // 2, y - s.height)
    breath(im, (184, 84), (334, 66), 14, BOLT, 9, 3)
    breath(im, (249, 126), (362, 168), 27, FIRE, 4, 4)
    snow(im, 70)
    return im


def winter():
    im = world(2, 320, 180, 40, 84)
    h = dragon("hollyhorn")
    h = outline(h.crop(h.getbbox()), [(1, INK), (1, WHITE)])
    paste(im, h, 143, 190 - h.height)
    s = dragon("snowpuff", True)
    s = outline(double(s.crop(s.getbbox())), [(1, INK), (2, WHITE)])
    paste(im, s, -12, 204 - s.height)
    snow(im, 70)
    t = words("WINTER EVENT", 32, (255, 255, 255), (255, 226, 230), (240, 60, 70), (120, 10, 30, 255))
    paste(im, t, 8, 5)
    return im


ALL = dict(roar=roar, hatch=hatch, pick=pick, giant=giant, rarity=rarity, fight=fight, winter=winter)

if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for name in sys.argv[1:] or ALL:
        im = ALL[name]()
        im.resize((1920, 1080), Image.Resampling.NEAREST).convert("RGB").save(OUT / f"ad_{name}.png")
