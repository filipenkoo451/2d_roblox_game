#!/usr/bin/env python3
"""Draw the winter layer of every world and arena.

One see-through picture per place, 960 x 270, laid over its near layer while the
winter event runs: snow on roofs and ground, strings of lights, fir trees, candy
canes and presents. The near layers themselves stay as they are.

Everything comes from our own art: the fir tree is cut from world 2, the presents
from the menu icons, the snow dragons from the dragon sprites, and the snow follows
the outline of each near layer.

Writes assets/backgrounds/winter/<place>.png. The bulbs that glow in the game are
printed for `lights` in src/shared/Config/Winter.luau.

Usage: python3 assets/backgrounds/winter/build_winter.py
Needs: pillow, numpy
"""

from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).parent
BACKGROUNDS = HERE.parent
DRAGONS = BACKGROUNDS.parent / "sprites" / "dragons"
ICONS = BACKGROUNDS.parent / "sprites" / "icons" / "icons.png"
WIDTH, HEIGHT = 960, 270
HALF = WIDTH // 2  # the near layers are mirrored in the middle, so places are given for the left half

SNOW = [(250, 253, 255), (228, 240, 251), (198, 218, 240), (160, 186, 218)]  # light to shadow
WIRE = (34, 48, 44)
BULBS = [(255, 72, 66), (255, 206, 84), (92, 226, 120), (255, 246, 226)]
BULB_GAP = 11  # px along the string
GOLD = 1  # the bulbs of this colour glow in the game
CANE_RED, CANE_WHITE, OUTLINE = [(226, 44, 58), (164, 24, 48)], [(255, 250, 246), (214, 200, 214)], (44, 18, 34)

# Per place:
#   ground  where the walkable ground starts, and where its front edge is (270 = none)
#   cover   how much of the ground is under snow, 0 to 1
#   tint    the snow is multiplied by this, so it sits in the light of the place
#   leaves  green brighter than this turns white
#   roofs   roof lines with something behind them, left to right
#   ropes   points the lights hang from; the string goes on into the mirrored half
#   props   (what, middle, foot); "dragon:<name>" is a snow sculpture of that dragon
#   hung    (what, middle, middle height) on walls, doors and statues
PLACES = {
    "world1": {
        "ground": (174, 270), "cover": 0.80, "tint": (255, 255, 255), "leaves": 150,
        "roofs": [
            [(169, 128), (174, 110), (188, 100), (222, 93), (242, 92), (262, 98), (272, 112), (277, 126)],
            [(319, 126), (328, 117), (368, 116)],
            [(362, 124), (374, 111), (438, 108), (448, 122), (456, 135)],
            [(135, 126), (156, 126)],
        ],
        "ropes": [(40, 78), (133, 80), (240, 92), (362, 112), (421, 101)],
        "props": [("tree", 158, 178), ("gifts", 184, 181), ("dragon:mossling", 266, 181), ("cane", 304, 180), ("snowman", 334, 181), ("gifts", 412, 181), ("tree", 440, 178), ("cane", 20, 180)],
        "hung": [("wreath", 238, 148), ("wreath", 118, 150), ("wreath", 383, 152)],
    },
    "world2": {
        "ground": (176, 270), "cover": 0.0, "tint": (255, 255, 255),
        "ropes": [(28, 80), (118, 90), (165, 87), (285, 83), (324, 72), (400, 72), (455, 86)],
        "props": [("snowman", 98, 182), ("cane", 144, 180), ("tree", 222, 181), ("gifts", 246, 183), ("dragon:snowpuff", 336, 184), ("cane", 402, 182)],
        "hung": [("wreath", 182, 156), ("wreath", 370, 96)],
    },
    "world3": {
        "ground": (180, 229), "cover": 0.50, "tint": (226, 214, 224),
        "ropes": [(38, 49), (121, 68), (188, 40), (264, 87), (402, 62)],
        "props": [("dragon:rivetpup", 64, 181), ("snowman", 150, 181), ("cane", 270, 180), ("gifts", 312, 182), ("tree", 338, 179)],
        "hung": [("wreath", 202, 98), ("stocking", 184, 114), ("stocking", 196, 112), ("stocking", 209, 112), ("stocking", 221, 114)],
    },
    "world4": {
        "ground": (180, 270), "cover": 0.55, "tint": (206, 238, 248),
        "ropes": [(100, 63), (180, 92), (289, 58), (410, 102)],
        "props": [("snowman", 62, 185), ("tree", 228, 184), ("gifts", 252, 186), ("dragon:clamcub", 338, 185), ("cane", 372, 184)],
        "hung": [("wreath", 121, 82), ("wreath", 296, 118)],
    },
    "world5": {
        "ground": (180, 270), "cover": 0.75, "tint": (236, 236, 255), "leaves": 142,
        "ropes": [(28, 122), (128, 58), (230, 62), (394, 62), (450, 138)],
        "props": [("cane", 130, 181), ("gifts", 150, 182), ("dragon:mosspip", 250, 182), ("tree", 374, 181), ("gifts", 398, 183), ("snowman", 432, 182)],
        "hung": [("wreath", 97, 146), ("wreath", 318, 86)],
    },
    "world6": {
        "ground": (185, 239), "cover": 0.65, "tint": (214, 224, 242),
        "ropes": [(52, 72), (184, 58), (259, 62), (344, 80), (433, 52)],
        "props": [("snowman", 66, 186), ("tree", 142, 184), ("gifts", 166, 186), ("dragon:zapling", 238, 186), ("cane", 272, 185)],
        "hung": [("hat", 119, 92), ("wreath", 329, 124)],
    },
    "world7": {
        "ground": (184, 249), "cover": 0.70, "tint": (240, 244, 255),
        "ropes": [(26, 72), (82, 92), (160, 92), (240, 68), (355, 104), (440, 72)],
        "props": [("tree", 186, 184), ("gifts", 210, 186), ("cane", 288, 185), ("snowman", 322, 186), ("dragon:halopup", 396, 186)],
        "hung": [("wreath", 121, 132), ("wreath", 83, 126), ("wreath", 160, 126)],
    },
    "world8": {
        "ground": (184, 240), "cover": 0.50, "tint": (196, 200, 240),
        "ropes": [(41, 72), (109, 84), (173, 108), (328, 116), (370, 120), (443, 108)],
        "props": [("snowman", 40, 186), ("tree", 232, 184), ("gifts", 256, 186), ("dragon:riftpup", 314, 186), ("cane", 388, 185)],
        "hung": [("wreath", 80, 96), ("hat", 189, 122)],
    },
    "arena_worldboss": {
        "ground": (185, 250), "cover": 0.55, "tint": (216, 206, 230),
        "ropes": [(54, 48), (132, 68), (180, 90), (292, 88), (347, 88), (424, 48)],
        "props": [("snowman", 160, 187), ("cane", 200, 186), ("tree", 232, 185), ("gifts", 256, 187), ("dragon:ember", 318, 187)],
        "hung": [("hat", 58, 80), ("hat", 422, 80), ("wreath", 132, 108), ("wreath", 293, 108)],
    },
    "arena_bossrush": {
        "ground": (184, 270), "cover": 0.70, "tint": (236, 230, 246),
        "ropes": [(28, 76), (103, 88), (180, 66), (302, 66), (373, 88), (448, 76)],
        "props": [("dragon:hearthscale", 62, 186), ("snowman", 130, 185), ("tree", 164, 184), ("gifts", 186, 186), ("tree", 318, 184), ("gifts", 296, 186), ("cane", 412, 185)],
        "hung": [("wreath", 119, 142), ("wreath", 361, 142), ("hat", 240, 70), ("wreath", 241, 128)],
    },
}

rng = np.random.default_rng(24)


def noise(height: int, width: int, across: int, down: int) -> np.ndarray:
    """Smooth random values from 0 to 1 in blobs of about this size."""
    small = rng.random((height // down + 3, width // across + 3)).astype(np.float32)
    big = Image.fromarray(small).resize((small.shape[1] * across, small.shape[0] * down), Image.BICUBIC)
    return np.array(big)[down : down + height, across : across + width]


def tinted(colour: tuple[int, int, int], tint: tuple[int, int, int]) -> tuple[int, ...]:
    return (*(c * t // 255 for c, t in zip(colour, tint)), 255)


def snow_on_edges(out: np.ndarray, solid: np.ndarray, ground: int, tint: tuple[int, int, int]) -> None:
    """A cap of snow wherever something solid has open sky above it."""
    thick = 2 + 3.4 * noise(1, HALF, 9, 1)[0]
    for x in range(HALF):
        column = solid[:, x]
        for y in range(5, ground):
            if not column[y] or column[y - 5 : y].any() or not column[y : y + 3].all():
                continue
            # Snow slides off steep edges: compare with the edge a few pixels to each side.
            nearby = solid[max(y - 4, 0) : y + 5, [max(x - 3, 0), min(x + 3, HALF - 1)]].sum(axis=0)
            slope = np.abs(nearby - 5).max()
            depth = round(thick[x] * (1.0 if slope <= 2 else 0.7 if slope <= 3 else 0.35))
            for d in range(-1 if slope <= 2 else 0, depth):
                shade = 0 if d < depth * 0.45 else 1 if d < depth - 1 else 2
                if y + d < ground:
                    out[y + d, x] = tinted(SNOW[shade], tint)


def snow_on_roofs(out: np.ndarray, roofs: list[list[tuple[int, int]]], tint: tuple[int, int, int]) -> None:
    """Roof lines that have something behind them, so the outline doesn't show them."""
    thick = 4 + 3 * noise(1, HALF, 8, 1)[0]
    for roof in roofs:
        for (x0, y0), (x1, y1) in zip(roof, roof[1:]):
            for x in range(x0, x1):
                top = round(y0 + (y1 - y0) * (x - x0) / (x1 - x0))
                depth = round(thick[x])
                for d in range(depth):
                    out[top + d, x] = tinted(SNOW[0 if d < depth * 0.5 else 1 if d < depth - 1 else 2], tint)


def snow_on_leaves(out: np.ndarray, near: np.ndarray, ground: int, bright: int, tint: tuple[int, int, int]) -> None:
    """The sunny side of leaves and grass turns white."""
    r, g, b = (near[:ground, :HALF, i].astype(int) for i in range(3))
    leaves = (near[:ground, :HALF, 3] > 127) & (g > r + 15) & (g > b + 8) & (out[:ground, :, 3] == 0)
    for shade, least in ((2, bright), (1, bright + 18)):
        out[:ground][leaves & (g >= least)] = tinted(SNOW[shade], tint)


def snow_on_ground(out: np.ndarray, solid: np.ndarray, place: dict) -> None:
    start, edge = place["ground"]
    cover, tint = place["cover"], place["tint"]
    if cover == 0:
        return
    rows = edge - start
    drift = noise(rows + 8, HALF, 46, 7) * 0.62 + noise(rows + 8, HALF, 13, 3) * 0.38
    fall = np.linspace(0, 1, rows + 8)[:, None]  # deep at the back, thin in front, clear where dragons read best
    snowy = drift < cover + 0.22 * (1 - fall) - 0.12 * fall
    bank = start + 1 - np.round(6 * noise(1, HALF, 30, 1)[0] + 3 * noise(1, HALF, 9, 1)[0]).astype(int)
    light = noise(rows + 8, HALF, 34, 5)
    glint = rng.random((rows + 8, HALF))
    for x in range(HALF):
        for y in range(bank[x], edge):
            row = y - start + 4
            deep = y < start + 5
            if not solid[y, x] or not (deep or snowy[row, x]):
                continue
            below = snowy[row + 1, x] if row + 1 < rows + 8 else True
            above = snowy[row - 1, x]
            shade = 3 if not below and not deep else 0 if not above else 1 if light[row, x] < 0.62 else 2
            if deep:  # the drift against the buildings: light on top, shaded at its foot
                shade = 0 if y <= bank[x] + 1 else 1 if y < start + 3 else 2
            elif shade == 1 and glint[row, x] > 0.985:
                shade = 0
            out[y, x] = tinted(SNOW[shade], tint)
    if edge < HEIGHT:  # snow hangs over the front of a platform
        lip = 2 + np.round(5 * noise(1, HALF, 7, 1)[0] ** 2).astype(int)
        lip_snow = noise(1, HALF, 40, 1)[0] < cover + 0.15
        lip_snow &= np.convolve(lip_snow, np.ones(9), "same") > 6  # no lone crumbs
        for x in np.where(lip_snow)[0]:
            for d in range(-3, lip[x]):
                out[edge + d, x] = tinted(SNOW[0 if d < -1 else 1 if d < lip[x] - 1 else 3], tint)
        for x in range(4, HALF - 4, 7):  # icicles
            if not lip_snow[x - 2 : x + 3].all() or rng.random() < 0.3:
                continue
            for d in range(rng.integers(4, 10)):
                out[edge + lip[x] + d, x] = tinted((214, 238, 255) if d < 3 else (166, 206, 240), tint)
                if d < 3:
                    out[edge + lip[x] + d, x + 1] = tinted((150, 190, 230), tint)


def paste(out: np.ndarray, art: np.ndarray, middle: int, foot: int) -> None:
    height, width = art.shape[:2]
    top, left = foot - height, middle - width // 2
    area = out[top:foot, left : left + width]
    shown = art[..., 3] > 0
    area[shown] = art[shown]


def bulb(out: np.ndarray, x: int, y: int, colour: tuple[int, int, int], glow: int) -> None:
    for dy in range(-glow, glow + 1):
        for dx in range(-glow, glow + 1):
            far = (dx * dx + dy * dy) ** 0.5 / (glow + 0.5)
            px, py = (x + dx) % out.shape[1], y + dy
            if far < 1 and 0 <= py < out.shape[0]:
                alpha = 90 if far < 0.55 else 40
                if out[py, px, 3] == 0:
                    out[py, px] = (*colour, alpha)
                elif out[py, px, 3] == 255:
                    share = alpha / 255
                    out[py, px, :3] = [int(a * (1 - share) + c * share) for a, c in zip(out[py, px, :3], colour)]
    for dy in range(3):
        for dx in range(2):
            out[y + dy - 1, (x + dx) % out.shape[1]] = (*colour, 255)
    out[y - 1, x % out.shape[1]] = (255, 255, 255, 255)


def tree_art() -> np.ndarray:
    """The snowy fir of world 2, with a star and lights."""
    near = np.array(Image.open(BACKGROUNDS / "world2_near.png").convert("RGBA"))
    top, foot, middle = 78, 154, 27
    art = near[top:foot, 0:54].copy()
    rows, columns = np.indices(art.shape[:2])
    art[np.abs(columns - middle) > rows * 0.36 + 2] = 0
    art[(rows > 60) & (columns > middle + 18)] = 0  # an ice crystal in front of the fir
    art[(rows > 69) & (np.abs(columns - middle) > 4)] = 0  # the snow it stands in
    art = np.pad(art, ((7, 0), (3, 3), (0, 0)))
    for i, (x, y) in enumerate([(27, 22), (33, 31), (23, 38), (36, 46), (28, 52), (18, 54), (41, 60), (32, 64), (22, 67)]):
        bulb(art, x + 3, y + 7 - 4, BULBS[i % 3], 3)
    star = ["...o...", "...o...", "ooowooo", ".owwwo.", "..owo..", ".oo.oo.", ".o...o."]
    for y, line in enumerate(star):
        for x, mark in enumerate(line):
            if mark != ".":
                art[y + 1, middle + x] = (255, 246, 190, 255) if mark == "w" else (255, 200, 60, 255)
    return art


def cane_art() -> np.ndarray:
    """A candy cane taller than a fence: a stem and a hook, with slanted stripes."""
    height, width, thick = 46, 24, 5
    big = np.zeros((height, width, 4), np.uint8)
    cx, cy, radius = 11.5, 11.5, 7.5
    for y in range(height):
        for x in range(width):
            if y < cy:
                away = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 - radius
                along = np.arctan2(cy - y, x - cx) * radius
            elif abs(x - (cx - radius)) <= thick:
                away, along = x - (cx - radius), np.pi * radius + (y - cy)
            elif abs(x - (cx + radius)) <= thick and y < cy + 5:
                away, along = (cx + radius) - x, -(y - cy)
            else:
                continue
            if abs(away) > thick / 2 + 1:
                continue
            if abs(away) > thick / 2:
                big[y, x] = (*OUTLINE, 255)
                continue
            dark = 1 if away * (1 if y < cy else -1) < -1 else 0
            big[y, x] = (*(CANE_RED if int((along + away) // 4) % 2 else CANE_WHITE)[dark], 255)
    big[-1][big[-1][..., 3] > 0] = (*OUTLINE, 255)
    return big


def gifts_art() -> np.ndarray:
    """A red present with a blue and a green one behind it."""
    icons = Image.open(ICONS).convert("RGBA").crop((384, 64, 448, 128))

    def box(size: int, order: tuple[int, int, int]) -> np.ndarray:
        art = np.array(icons.resize((size, size), Image.BOX))
        art[..., 3] = np.where(art[..., 3] > 120, 255, 0)
        paper = art[..., 0].astype(int) > art[..., 1].astype(int) * 1.9  # not the gold ribbon
        if order != (0, 1, 2):
            art[paper, :3] = (art[..., order][paper] * 0.8 + 38).astype(np.uint8)
        return art[: np.where(art[..., 3].any(axis=1))[0][-1] + 1]

    pile = np.zeros((26, 38, 4), np.uint8)
    paste(pile, box(17, (1, 2, 0)), 9, 22)
    paste(pile, box(19, (1, 0, 2)), 28, 23)
    paste(pile, box(21, (0, 1, 2)), 19, 26)
    return pile


def drawn(rows: list[str], colours: dict[str, tuple[int, int, int]]) -> np.ndarray:
    art = np.zeros((len(rows), len(rows[0]), 4), np.uint8)
    for y, row in enumerate(rows):
        for x, mark in enumerate(row):
            if mark in colours:
                art[y, x] = (*colours[mark], 255)
    return art


def hat_art() -> np.ndarray:
    return drawn(
        [
            "......ooooo.....",
            "....oorrrrro....",
            "...orrrrrrrroo..",
            "..orrrrrrrrrdwo.",
            "..orrrrrrddowwwo",
            ".orrrrrrrdo.owo.",
            ".orrrrrrrddo.o..",
            "owwwwwwwwwwo....",
            "owwwwwwwwsso....",
            ".oossssssoo.....",
        ],
        {"o": OUTLINE, "r": CANE_RED[0], "d": CANE_RED[1], "w": SNOW[0], "s": SNOW[2]},
    )


def stocking_art() -> np.ndarray:
    return drawn(
        [
            "oooooo...",
            "owwwso...",
            "owwwso...",
            ".orrdo...",
            ".orrdo...",
            ".orrdoo..",
            ".orrrrdo.",
            ".orrrrddo",
            "..oddddo.",
            "...oooo..",
        ],
        {"o": OUTLINE, "r": CANE_RED[0], "d": CANE_RED[1], "w": SNOW[0], "s": SNOW[2]},
    )


def wreath_art() -> np.ndarray:
    """Fir green in three tones, with berries and a red bow."""
    size, middle, radius = 19, 9, 6
    art = np.zeros((size, size, 4), np.uint8)
    greens = [(96, 176, 92), (50, 128, 74), (26, 84, 62)]
    picks = np.random.default_rng(3)
    for y in range(size):
        for x in range(size):
            away = abs(((x - middle) ** 2 + (y - middle) ** 2) ** 0.5 - radius)
            if away <= 2.4:
                lit = (middle - y) + (middle - x) + picks.integers(-5, 6)
                art[y, x] = (*greens[0 if lit > 4 else 1 if lit > -5 else 2], 255)
            elif away <= 3.3:
                art[y, x] = (*OUTLINE, 255)
    for x, y in [(9, 3), (4, 6), (14, 6), (3, 11), (15, 11)]:
        art[y, x] = art[y, x + 1] = (*CANE_RED[0], 255)
        art[y - 1, x] = (255, 170, 160, 255)
    bow = drawn(
        [".oo...oo.", "orroorrro", "orrdrdrro", "orroorrro", ".orrorro.", ".od.o.do."],
        {"o": OUTLINE, "r": CANE_RED[0], "d": CANE_RED[1]},
    )
    paste(art, bow, 9, 19)
    return art


def snowman_art() -> np.ndarray:
    height, width = 38, 28
    art = np.zeros((height, width, 4), np.uint8)
    for cx, cy, radius in [(13, 28.5, 9), (13, 15.5, 6.5)]:
        for y in range(height):
            for x in range(width):
                away = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
                if away > radius + 0.4:
                    continue
                lit = ((x - cx) * 0.6 + (y - cy) * 0.8) / radius
                shade = 0 if lit < -0.1 else 1 if lit < 0.4 else 2
                art[y, x] = (*((70, 84, 120) if away > radius - 0.7 else SNOW[shade]), 255)
    coal, carrot = (38, 32, 48), (240, 132, 40)
    for x, y in [(11, 14), (16, 14), (13, 25), (13, 29), (11, 18), (13, 19), (15, 18)]:
        art[y, x] = (*coal, 255)
    art[13, 11] = art[13, 16] = (*coal, 255)
    art[16, 14:18] = (*carrot, 255)
    art[21:23, 8:19] = (*CANE_RED[0], 255)  # scarf
    art[22, 8:19:3] = (*CANE_WHITE[0], 255)
    art[23:28, 17:19] = (*CANE_RED[1], 255)
    for i in range(6):  # twig arms
        art[24 - i, 21 + i] = art[24 - i, max(4 - i, 0)] = (92, 60, 44, 255)
    paste(art, hat_art(), 14, 11)
    return art


def snow_dragon_art(name: str) -> np.ndarray:
    """A dragon built of snow: its sprite in snow colours."""
    sprite = Image.open(DRAGONS / f"dragon_{name}.png").convert("RGBA")
    sprite = sprite.crop(sprite.getbbox())
    scale = 46 / max(sprite.size)
    size = (round(sprite.width * scale), round(sprite.height * scale))
    small = np.array(sprite.convert("RGBa").resize(size, Image.BOX).convert("RGBA"))
    solid = small[..., 3] > 120
    light = small[..., :3].astype(int) @ np.array([30, 59, 11]) / 100
    ranks = light.copy()
    ranks[solid] = np.argsort(np.argsort(light[solid])) / max(solid.sum(), 1)
    out = np.zeros_like(small)
    for limit, colour in [(1.01, SNOW[0]), (0.78, SNOW[1]), (0.52, SNOW[2]), (0.28, SNOW[3]), (0.1, (112, 138, 184))]:
        out[solid & (ranks < limit)] = (*colour, 255)
    inside = np.pad(solid, 1)
    rim = solid & ~(inside[:-2, 1:-1] & inside[2:, 1:-1] & inside[1:-1, :-2] & inside[1:-1, 2:])
    out[rim] = (66, 86, 132, 255)
    return out


def hang_lights(out: np.ndarray, ropes: list[tuple[int, int]]) -> list[tuple[int, int]]:
    """Strings of bulbs across the full width. Returns where the gold ones are."""
    points = ropes + [(WIDTH - 1 - x, y) for x, y in reversed(ropes)]
    points.append((points[0][0] + WIDTH, points[0][1]))
    gold, count, since = [], 0, BULB_GAP / 2
    bulbs = []
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        sag = 5 + (x1 - x0) * 0.09
        for x in range(x0, x1):
            t = (x - x0) / max(x1 - x0, 1)
            y = round(y0 + (y1 - y0) * t + sag * 4 * t * (1 - t))
            out[y, x % WIDTH] = (*WIRE, 255)
            out[y + 1, x % WIDTH] = (*WIRE, 255)
            since += 1
            if since >= BULB_GAP:
                since = 0
                bulbs.append((x % WIDTH, y + 3, count % len(BULBS)))
                count += 1
    for x, y, colour in bulbs:
        bulb(out, x, y, BULBS[colour], 5)
        if colour == GOLD:
            gold.append((x, y))
    return gold


if __name__ == "__main__":
    props = {
        "tree": tree_art(), "cane": cane_art(), "gifts": gifts_art(), "snowman": snowman_art(),
        "wreath": wreath_art(), "hat": hat_art(), "stocking": stocking_art(),
    }
    for name, place in PLACES.items():
        near = np.array(Image.open(BACKGROUNDS / f"{name}_near.png").convert("RGBA"))
        solid = near[..., 3] > 127
        half = np.zeros((HEIGHT, HALF, 4), np.uint8)
        if place["cover"]:  # world 2 has its own snow
            snow_on_edges(half, solid, place["ground"][0], place["tint"])
            snow_on_roofs(half, place.get("roofs", []), place["tint"])
            if "leaves" in place:
                snow_on_leaves(half, near, place["ground"][0] + 10, place["leaves"], place["tint"])
        snow_on_ground(half, solid, place)
        for what, middle, height in place["hung"]:
            paste(half, props[what], middle, height + props[what].shape[0] // 2)
        for what, middle, foot in place["props"]:
            art = snow_dragon_art(what.split(":")[1]) if what.startswith("dragon:") else props[what]
            paste(half, art, middle, foot)
        out = np.hstack([half, half[:, ::-1]])
        gold = hang_lights(out, place["ropes"])
        Image.fromarray(out).save(HERE / f"{name}.png")
        print(f"{name}: {gold[::2]}")
