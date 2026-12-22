#!/usr/bin/env python3
"""Pack the pet pictures into two 4 x 4 sheets: normal and golden.

source/pets_1.png holds pets 1 to 8 on flat magenta, source/pets_2.png pets 9 to 16 on
flat green, in the order of Pets.List in src/shared/Config/Pets.luau.

Every cell is 128 px. A pet stands on the bottom edge, in the middle, inside a square of
its own size (SIZES here, `size` in the config). The first eight are read back at
one colour per art pixel. The rest are drawn finer, so they are averaged down.

Usage: python3 assets/sprites/pets/build_pets.py
Needs: pillow, numpy
"""

from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).parent
CELL = 128
SIZES = [80] * 8 + [96] + [128] * 7
ART_PIXEL = 3.5  # source pixels per art pixel in pets_1.png
MAGENTA = np.array([255.0, 0.0, 255.0])
GREEN = np.array([17.0, 247.0, 12.0])
WARM = {8, 12, 13}  # moth, gryphlet, phoenix: the green behind them turns their rims lime

# Dark to light. Golden pets keep their shading and swap their colours for these.
GOLD_RAMP = [(0, (38, 18, 12)), (60, (112, 58, 18)), (120, (206, 130, 28)), (180, (252, 202, 66)), (255, (255, 250, 214))]


def cut_out(rgb: np.ndarray, key: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Take the flat background out, also where it shines through a rim or a glow."""
    if key is MAGENTA:
        share = (np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1]) / 255
        share[share < 0.2] = 0  # pink gills and violet shadows belong to the pet
    else:
        share = (rgb[..., 1] - np.maximum(rgb[..., 0], rgb[..., 2])) / 232
        share[share < 0.02] = 0
    share = np.clip(share, 0, 1)
    solid = share < 0.45
    clean = (rgb - share[..., None] * key) / np.maximum(1 - share, 0.5)[..., None]
    return np.clip(clean, 0, 255), solid


def warm_rims(colour: np.ndarray, solid: np.ndarray) -> np.ndarray:
    """Turn lime back into gold and orange, close to the outline only."""
    outside = np.pad(~solid, 7, constant_values=True)
    near = np.zeros_like(solid)
    for dy in range(-7, 8):
        for dx in range(-7, 8):
            near |= outside[7 + dy : 7 + dy + solid.shape[0], 7 + dx : 7 + dx + solid.shape[1]]
    lime = near & (colour[..., 1] > colour[..., 0] * 0.78) & (colour[..., 0] > colour[..., 2] + 40)
    colour[..., 1][lime] = colour[..., 0][lime] * 0.78
    return colour


def grid_start(rgb: np.ndarray, axis: int) -> float:
    """Where the art pixels start, found from where colours change."""
    edges = np.abs(np.diff(rgb, axis=axis)).sum(axis=(1 - axis, 2))
    offsets = np.arange(0, ART_PIXEL, 0.25)

    def strength(offset: float) -> float:
        lines = np.round(np.arange(offset, len(edges), ART_PIXEL)).astype(int) - 1
        return edges[lines[(lines >= 0) & (lines < len(edges))]].sum()

    return max(offsets, key=strength)


def by_art_pixel(rgb: np.ndarray, colour: np.ndarray, solid: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    ys = (np.arange(grid_start(rgb, 0) + ART_PIXEL / 2, rgb.shape[0], ART_PIXEL)).astype(int)
    xs = (np.arange(grid_start(rgb, 1) + ART_PIXEL / 2, rgb.shape[1], ART_PIXEL)).astype(int)
    return colour[np.ix_(ys, xs)], solid[np.ix_(ys, xs)]


def averaged(colour: np.ndarray, solid: np.ndarray, scale: float) -> tuple[np.ndarray, np.ndarray]:
    size = (max(round(solid.shape[1] / scale), 1), max(round(solid.shape[0] / scale), 1))

    def shrink(channel: np.ndarray) -> np.ndarray:
        return np.array(Image.fromarray(channel.astype(np.float32)).resize(size, Image.BOX))

    share = shrink(solid)
    small = np.dstack([shrink(colour[..., i] * solid) / np.maximum(share, 0.01) for i in range(3)])
    return np.clip(small, 0, 255), share >= 0.45


def trim(colour: np.ndarray, solid: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    ys, xs = np.where(solid.any(axis=1))[0], np.where(solid.any(axis=0))[0]
    box = np.s_[ys[0] : ys[-1] + 1, xs[0] : xs[-1] + 1]
    return colour[box], solid[box]


def drop_specks(solid: np.ndarray) -> np.ndarray:
    """Remove single pixels with nothing next to them."""
    p = np.pad(solid, 1)
    around = sum(np.roll(np.roll(p, dy, 0), dx, 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx)
    return solid & (around[1:-1, 1:-1] > 0)


def golden(sheet: np.ndarray) -> np.ndarray:
    light = sheet[..., :3] @ np.array([0.35, 0.5, 0.15])
    at = [stop for stop, _ in GOLD_RAMP]
    gold = np.dstack([np.interp(light, at, [colour[i] for _, colour in GOLD_RAMP]) for i in range(3)])
    out = sheet.copy()
    out[..., :3] = np.where(sheet[..., 3:] > 0, gold * 0.88 + sheet[..., :3] * 0.12, 0)
    return out


def main() -> None:
    sheet = np.zeros((CELL * 4, CELL * 4, 4), np.uint8)
    for index, size in enumerate(SIZES):
        first = index < 8
        source = np.array(Image.open(HERE / "source" / f"pets_{1 if first else 2}.png").convert("RGB")).astype(float)
        row, col = divmod(index % 8, 4)
        cell = source[row * 378 : (row + 1) * 378, col * 336 : (col + 1) * 336]
        colour, solid = cut_out(cell, MAGENTA if first else GREEN)
        if first:
            colour, solid = by_art_pixel(cell, colour, solid)
        if index in WARM:
            colour = warm_rims(colour, solid)
        colour, solid = trim(colour, drop_specks(solid))
        if not first:
            colour, solid = averaged(colour, solid, max(solid.shape) / size)
            solid = drop_specks(solid)
        high, wide = solid.shape
        assert high <= size and wide <= size, f"pet {index + 1} is {wide} x {high}, more than {size}"
        y = (index // 4 + 1) * CELL - high
        x = (index % 4) * CELL + (CELL - wide) // 2
        sheet[y : y + high, x : x + wide] = np.dstack([colour * solid[..., None], solid * 255])
        print(f"pet {index + 1}: {wide} x {high}")
    Image.fromarray(sheet).save(HERE / "pets.png")
    Image.fromarray(golden(sheet)).save(HERE / "pets_golden.png")


if __name__ == "__main__":
    main()
