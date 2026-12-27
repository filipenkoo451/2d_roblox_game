"""Builds the Roblox icons (512 x 512) of every pass and product in Products.luau from the
game's own sprites.

Run from anywhere: python3 docs/design/monetization/product-icons/build_icons.py   (needs Pillow)
Roblox crops these to a circle, so everything important stays near the middle.
"""
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent
ROOT = OUT.parents[3]
SIZE = 128  # drawn at this size, then enlarged 4x without smoothing
SCALE = 4
WHITE, DARK = (255, 255, 255, 255), (28, 16, 44, 255)
FONT = ROOT / "assets/store/fonts/Jersey25-Regular.ttf"

# Background colors: two ray colors and the glow in the middle.
BLUE = ((24, 70, 160), (34, 92, 194), (130, 215, 255))
PURPLE = ((74, 34, 140), (96, 48, 172), (224, 150, 255))
GOLD = ((176, 92, 16), (206, 120, 26), (255, 232, 130))
GREEN = ((24, 104, 70), (34, 132, 86), (180, 250, 150))
RED = ((150, 34, 40), (182, 50, 50), (255, 190, 120))


def crop(image):
    return image.crop(image.getbbox())


def cell(path, x, y):
    return crop(Image.open(ROOT / path).convert("RGBA").crop((x, y, x + 64, y + 64)))


def icon(x, y):
    return cell("assets/sprites/icons/icons.png", x, y)


def egg(column, row=0):
    return cell("assets/sprites/eggs/eggs.png", column * 64, row * 64)


def small(image, factor):
    return image.resize((round(image.width * factor), round(image.height * factor)), Image.Resampling.LANCZOS)


def outline(image, layers=((1, DARK), (2, WHITE))):
    """Adds outlines around the shape: (pixels, color), inner to outer."""
    pad = sum(width for width, _ in layers)
    base = Image.new("RGBA", (image.width + 2 * pad, image.height + 2 * pad))
    base.paste(image, (pad, pad), image)
    mask = base.getchannel("A").point(lambda a: 255 if a > 90 else 0)
    rings = []
    for width, color in layers:
        for _ in range(width):
            grown = mask
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                grown = ImageChops.lighter(grown, ImageChops.offset(mask, dx, dy))
            mask = grown
        rings.append((mask, color))
    result = Image.new("RGBA", base.size)
    for ring, color in reversed(rings):
        result.paste(Image.new("RGBA", base.size, color), (0, 0), ring)
    result.alpha_composite(base)
    return result


def background(colors):
    a, b, glow = colors
    image = Image.new("RGB", (SIZE, SIZE))
    pixels = image.load()
    middle = SIZE / 2
    for y in range(SIZE):
        for x in range(SIZE):
            ray = (math.atan2(y - middle, x - middle) / (2 * math.pi) * 12) % 1
            base = a if ray < 0.5 else b
            near = max(0, 1 - math.hypot(x - middle, y - middle) / 62)
            near = round(near * 5) / 5
            pixels[x, y] = tuple(int(base[i] + (glow[i] - base[i]) * near) for i in range(3))
    return image.convert("RGBA")


def label(text, size=30):
    font = ImageFont.truetype(str(FONT), size)
    mask = Image.new("1", (int(font.getlength(text)) + 8, size * 2))
    draw = ImageDraw.Draw(mask)
    draw.fontmode = "1"
    draw.text((2, 4), text, 1, font=font)
    mask = mask.convert("L").crop(mask.getbbox())
    image = Image.new("RGBA", mask.size)
    image.paste(Image.new("RGBA", mask.size, (255, 226, 84, 255)), (0, 0), mask)
    return outline(image, ((3, DARK),))


def build(name, colors, sprites, text=None):
    """sprites: (image, center x, center y), back to front."""
    image = background(colors)
    for sprite, x, y in sprites:
        image.alpha_composite(sprite, (round(x - sprite.width / 2), round(y - sprite.height / 2)))
    if text:
        words = label(text, 30 if len(text) <= 5 else 26 if len(text) <= 6 else 22)
        image.alpha_composite(words, ((SIZE - words.width) // 2, 104 - words.height // 2))
    image = image.resize((SIZE * SCALE, SIZE * SCALE), Image.Resampling.NEAREST)
    image.convert("RGB").save(OUT / f"{name}.png")


gem, chest, crown = icon(64, 128), icon(320, 64), icon(64, 64)
hourglass, bolt = icon(448, 256), icon(192, 192)
gem_small = outline(small(gem, 0.62))
gem_big = outline(gem)
chest_big = outline(small(chest, 1.25))
crown_big = outline(small(crown, 1.2))
sunpetal = crop(Image.open(ROOT / "assets/sprites/dragons/dragon_sunpetal.png").convert("RGBA"))
sugarmaw = crop(Image.open(ROOT / "assets/sprites/dragons/dragon_sugarmaw.png").convert("RGBA"))
hoard_dragon = outline(small(icon(0, 0), 1.2))

# Gem packs: more Gems in every bigger pack.
build("Gems400", BLUE, [(gem_big, 64, 52)], "400")
build("Gems900", BLUE, [(gem_small, 42, 40), (gem_small, 86, 40), (gem_big, 64, 58)], "900")
build("Gems2000", PURPLE, [(gem_small, 44, 30), (gem_small, 84, 30), (chest_big, 64, 58)], "2000")
build("Gems5500", RED, [(hoard_dragon, 64, 46), (gem_small, 32, 76), (gem_small, 96, 76), (gem_small, 64, 78)], "5500")
build(
    "Gems12000",
    GOLD,
    [(crown_big, 64, 36), (gem_small, 30, 66), (gem_small, 98, 66), (gem_big, 64, 68)],
    "12000",
)

# Instant hatches: the label is the longest wait it skips. All four show the same plain egg,
# because they work on any egg and nobody should think they buy a rare one.
for name, text in (("Hatch30m", "30 MIN"), ("Hatch2h", "2 H"), ("Hatch6h", "6 H"), ("Hatch12h", "12 H")):
    build(name, GREEN, [(outline(small(egg(0, 1), 1.2)), 54, 48), (outline(small(hourglass, 0.62)), 94, 60)], text)

# Passes.
build("VIP", GOLD, [(outline(small(crown, 1.3)), 64, 50)], "VIP")
build("ExtraNest", GREEN, [(outline(small(icon(128, 0), 1.35)), 64, 54)], "+1")
build("AutoHatch", PURPLE, [(outline(small(egg(3, 2), 1.3)), 64, 50)], "AUTO")
build("Speed3x", BLUE, [(outline(small(bolt, 1.1)), 64, 50)], "3X")
build("StarterPack", RED, [(outline(small(sunpetal, 0.85)), 60, 58), (gem_small, 94, 90)])
build("Season1", RED, [(outline(small(sugarmaw, 0.66)), 64, 54)], "SEASON 1")


# The packs from launch night: the dragon, with what comes with it in front.
def dragon(name, factor):
    return outline(small(crop(Image.open(ROOT / f"assets/sprites/dragons/dragon_{name}.png").convert("RGBA")), factor))


skip_small = outline(small(hourglass, 0.5))
build("LaunchPack", PURPLE, [(dragon("blazehorn", 0.54), 62, 50), (gem_small, 26, 78), (skip_small, 104, 78)], "LAUNCH")
build("FrostPack", BLUE, [(dragon("crystalmane", 0.85), 58, 58), (gem_small, 94, 90)])
build("GlacierPack", GOLD, [(dragon("glaciarch", 0.62), 60, 58), (gem_small, 92, 92), (gem_small, 32, 92)])
build("HatcheryPack", GREEN, [(outline(small(icon(128, 0), 1.35)), 64, 50), (skip_small, 24, 66), (skip_small, 104, 66)], "x6")
