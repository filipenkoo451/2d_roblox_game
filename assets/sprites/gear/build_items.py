#!/usr/bin/env python3
"""Pack the egg and gear pictures into game sheets.

Each source picture is one row of seven items, Common to Secret, on flat green.
Every item is read back at one colour per art pixel, cut out, centred in its
frame and stood on the bottom row.

Writes assets/sprites/eggs/eggs.png and assets/sprites/gear/gear.png.
The gear sheet is only written once every slot has a source picture.

Usage: python3 assets/sprites/gear/build_items.py
Needs: pillow, numpy
"""

from pathlib import Path

import numpy as np
from PIL import Image

SPRITES = Path(__file__).parent.parent
FRAME = 64
RARITIES = 7

# Row order is fixed: the UI picks rows by position.
EGG_ROWS = ["eggs_whole", "eggs_cracked", "eggs_hatching"]
EGG_PIXEL = 2.8  # source pixels per art pixel
GEAR_ROWS = ["claws", "helm", "armor", "wings", "tail", "saddle", "charm"]
CLAWS_PIXEL = 4.05  # the claws were drawn one slot per picture, at the frame's own pixel size
FITTED = 0.0  # the other slots share a picture in pairs, with finer pixels: fit each row to the frame


def greenness(rgb: np.ndarray) -> np.ndarray:
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    return g - np.maximum(r, b)


def columns(solid: np.ndarray) -> list[tuple[int, int]]:
    """Start and end of the seven items, split at the widest empty gaps."""
    xs = np.where(solid.any(axis=0))[0]
    gaps = [(b - a, a, b) for a, b in zip(xs, xs[1:]) if b - a > 1]
    widest = sorted(sorted(gaps, reverse=True)[: RARITIES - 1], key=lambda gap: gap[1])
    assert len(widest) == RARITIES - 1, "expected seven separate items"
    edges = [xs[0], *(x for _, a, b in widest for x in (a, b)), xs[-1]]
    return [(edges[i], edges[i + 1] + 1) for i in range(0, len(edges), 2)]


def frame_of(rgb: np.ndarray, solid: np.ndarray, centre: float, base: int, pixel: float) -> np.ndarray:
    out = np.zeros((FRAME, FRAME, 4), np.uint8)
    for row in range(FRAME):
        y = int(base - (FRAME - row - 0.5) * pixel)
        for col in range(FRAME):
            x = int(centre + (col + 0.5 - FRAME / 2) * pixel)
            if 0 <= y < rgb.shape[0] and 0 <= x < rgb.shape[1] and solid[y, x]:
                out[row, col] = [*rgb[y, x], 255]
    return remove_spill(out)


def fitted_frame(rgb: np.ndarray, solid: np.ndarray, centre: float, base: int, pixel: float) -> np.ndarray:
    """Shrink finely drawn art: each frame pixel is the average of the art under it."""
    size = round(FRAME * pixel)
    left, top = round(centre - size / 2), base - size
    patch = np.zeros((size, size, 4))
    ys = slice(max(top, 0), base)
    xs = slice(max(left, 0), min(left + size, rgb.shape[1]))
    cover = solid[ys, xs]
    colour = rgb[ys, xs].astype(int)
    colour[..., 1] = np.minimum(colour[..., 1], colour[..., [0, 2]].max(axis=2) + 15)  # less green on the rim
    patch[ys.start - top : ys.stop - top, xs.start - left : xs.stop - left] = np.dstack([colour * cover[..., None], cover])
    channels = [
        np.array(Image.fromarray(patch[..., i].astype(np.float32)).resize((FRAME, FRAME), Image.BOX)) for i in range(4)
    ]
    share = channels[3]
    out = np.zeros((FRAME, FRAME, 4), np.uint8)
    shown = share >= 0.45
    for i in range(3):
        out[..., i][shown] = np.clip(channels[i][shown] / share[shown], 0, 255)
    out[..., 3][shown] = 255
    return remove_spill(out)


def remove_spill(frame: np.ndarray) -> np.ndarray:
    """Take the green tint off pixels that touch the cut-out."""
    clear = np.pad(frame[..., 3] == 0, 1, constant_values=True)
    edge = clear[:-2, 1:-1] | clear[2:, 1:-1] | clear[1:-1, :-2] | clear[1:-1, 2:]
    tinted = edge & (frame[..., 3] > 0) & (greenness(frame) > 0)
    frame[..., 1][tinted] = np.maximum(frame[..., 0], frame[..., 2])[tinted]
    return frame


def build(folder: Path, names: list[str], pixels: list[float], share_centres: bool) -> np.ndarray:
    rows = []
    centres: list[float] = []
    for name, pixel in zip(names, pixels):
        rgb = np.array(Image.open(folder / "source" / f"{name}.png").convert("RGB"))[:750]  # the last rows can hold page edges
        solid = greenness(rgb) < 90
        items = columns(solid)
        base = np.where(solid.any(axis=1))[0][-1] + 1
        if not (share_centres and centres):
            centres = [(a + b) / 2 for a, b in items]
        fitted = pixel == FITTED
        if fitted:
            top = np.where(solid.any(axis=1))[0][0]
            pixel = max(base - top, *(b - a for a, b in items)) / FRAME
        frames = []
        for (a, b), centre in zip(items, centres):
            own = solid.copy()
            own[:, :a] = False
            own[:, b:] = False
            tall = base - np.where(own.any(axis=1))[0][0]
            if fitted:
                frames.append(fitted_frame(rgb, own, centre, base, pixel))
            else:
                frames.append(frame_of(rgb, own, centre, base, max(pixel, tall / FRAME, (b - a) / FRAME)))
        rows.append(np.hstack(frames))
    return np.vstack(rows)


if __name__ == "__main__":
    # The three egg states share centres and base, so hatching doesn't jump.
    eggs = build(SPRITES / "eggs", EGG_ROWS, [EGG_PIXEL] * 3, share_centres=True)
    Image.fromarray(eggs).save(SPRITES / "eggs" / "eggs.png")
    print("eggs", eggs.shape)

    missing = [name for name in GEAR_ROWS if not (SPRITES / "gear" / "source" / f"{name}.png").exists()]
    if missing:
        print("gear sheet not written, missing:", ", ".join(missing))
    else:
        gear = build(SPRITES / "gear", GEAR_ROWS, [CLAWS_PIXEL] + [FITTED] * 6, share_centres=False)
        Image.fromarray(gear).save(SPRITES / "gear" / "gear.png")
        print("gear", gear.shape)
