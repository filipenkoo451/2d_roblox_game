#!/usr/bin/env python3
"""Pack the painted menu icons into one sheet and write their places in it.

Each source picture holds eight icons, two rows of four, on flat green or
magenta. Every icon is cut out, shrunk to fill its frame, centred and given a dark outline.

Writes assets/sprites/icons/icons.png and src/shared/Config/Icons.luau. The
sheet id already in Icons.luau is kept.

Usage: python3 assets/sprites/icons/build_icons.py
Needs: pillow, numpy
"""

import re
from pathlib import Path

import numpy as np
from PIL import Image, ImageEnhance

HERE = Path(__file__).parent
CONFIG = HERE.parents[2] / "src/shared/Config/Icons.luau"
FRAME = 64
OUTLINE = 2  # thickness around every icon, so it stands out on a button of its own colour
OUTLINE_COLOUR = (26, 14, 36)
SATURATION, BRIGHTNESS = 1.12, 1.06  # a little livelier than the source pictures
SHEET_COLUMNS = 8
GRID_ROWS, GRID_COLUMNS = 2, 4

# Order here is the order in the sheet. New icons go at the end.
SOURCES = {
    "menu": ("magenta", ["dragon", "helmet", "egg_nest", "pet", "map", "shop", "scroll", "trophy"]),
    "actions": ("green", ["book", "crown", "orb", "swords", "cog", "chest", "gift", "gift_open"]),
    "currency": ("green", ["coin", "gem", "star_dust", "shard", "xp", "key", "ticket", "calendar"]),
    "elements": ("magenta", ["fire", "frost", "nature", "storm", "light", "heart", "essence", "nest"]),
    "status": ("green", ["shadow", "weaken", "stun", "slow", "music", "speaker", "warn", "hourglass"]),
    "gear": ("green", ["egg_pet", "armor", "claws", "charm", "saddle", "tail", "wings", "shield"]),
}
KEYED = 90  # how strongly a pixel must show the background colour to be cut
KEYED_BY_ICON = {"gift_open": 25}  # its glow is mixed with the background
# The nest is drawn in front of an egg, so it keeps the old icon's place: left, top, right, bottom.
BOXES = {"nest": (0, 28, 64, 64)}

# Centre and radii of the nest's hollow in its cell. All above the front rim is cut away.
NEST_HOLLOW = (167, 158, 92, 22)


def key_strength(rgb: np.ndarray, key: str) -> np.ndarray:
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    return g - np.maximum(r, b) if key == "green" else np.minimum(r, b) - g


def remove_tint(rgb: np.ndarray, key: str, allowed: int) -> np.ndarray:
    """Limit the background colour in every pixel to `allowed` above the rest."""
    out = rgb.astype(int)
    over = np.maximum(key_strength(rgb, key) - allowed, 0)
    for channel in [1] if key == "green" else [0, 2]:
        out[..., channel] -= over
    return out


def in_front_of_hollow(shape: tuple[int, int]) -> np.ndarray:
    x, y, wide, tall = NEST_HOLLOW
    rows, columns = np.indices(shape)
    across = np.abs(columns - x) / wide
    rim = y + tall * np.sqrt(np.maximum(1 - across**2, 0))
    return (across >= 1) | (rows > rim)


def cut(cell: np.ndarray, key: str, name: str) -> np.ndarray:
    """One icon, cropped to its edges, as colour plus a 0 or 1 cover channel."""
    cover = key_strength(cell, key) < KEYED_BY_ICON.get(name, KEYED)
    if name == "nest":
        cover &= in_front_of_hollow(cover.shape)
    ys, xs = np.where(cover.any(axis=1))[0], np.where(cover.any(axis=0))[0]
    area = np.s_[ys[0] : ys[-1] + 1, xs[0] : xs[-1] + 1]
    # Only the rim touches the background; violet and red inside keep their colour.
    clear = np.pad(~cover, 4, constant_values=True)
    near = np.zeros_like(cover)
    for dy in range(-4, 5):
        for dx in range(-4, 5):
            near |= clear[4 + dy : 4 + dy + cover.shape[0], 4 + dx : 4 + dx + cover.shape[1]]
    colour = cell.astype(int)
    rim = near & cover
    colour[rim] = remove_tint(cell, key, 0)[rim]
    return np.dstack([colour * cover[..., None], cover])[area]


def shrink(art: np.ndarray, width: int, height: int) -> np.ndarray:
    """Each frame pixel is the average of the art under it, fully solid or clear."""
    channels = [
        np.array(Image.fromarray(art[..., i].astype(np.float32)).resize((width, height), Image.BOX)) for i in range(4)
    ]
    share = channels[3]
    shown = share >= 0.45
    out = np.zeros((height, width, 4), np.uint8)
    for i in range(3):
        out[..., i][shown] = np.clip(channels[i][shown] / share[shown], 0, 255)
    out[..., 3][shown] = 255
    return out


def outlined(frame: np.ndarray) -> np.ndarray:
    solid = np.pad(frame[..., 3] > 0, OUTLINE)
    near = np.zeros((FRAME, FRAME), bool)
    for dy in range(-OUTLINE, OUTLINE + 1):
        for dx in range(-OUTLINE, OUTLINE + 1):
            if abs(dx) + abs(dy) <= OUTLINE + 1:  # rounded corners
                near |= solid[OUTLINE + dy : OUTLINE + dy + FRAME, OUTLINE + dx : OUTLINE + dx + FRAME]
    out = np.zeros_like(frame)
    out[near] = (*OUTLINE_COLOUR, 255)
    art = Image.fromarray(frame[..., :3])
    lively = np.array(ImageEnhance.Brightness(ImageEnhance.Color(art).enhance(SATURATION)).enhance(BRIGHTNESS))
    solid_here = frame[..., 3] > 0
    out[..., :3][solid_here] = lively[solid_here]
    return out


def frame_of(art: np.ndarray, name: str) -> np.ndarray:
    left, top, right, bottom = BOXES.get(name, (0, 0, FRAME, FRAME))
    left, top, right, bottom = left + OUTLINE, top + OUTLINE, right - OUTLINE, bottom - OUTLINE
    if name in BOXES:
        width, height = right - left, bottom - top
    else:
        scale = min((right - left) / art.shape[1], (bottom - top) / art.shape[0])
        width, height = round(art.shape[1] * scale), round(art.shape[0] * scale)
    x = left + (right - left - width) // 2
    y = top + (bottom - top - height) // 2
    out = np.zeros((FRAME, FRAME, 4), np.uint8)
    out[y : y + height, x : x + width] = shrink(art, width, height)
    return outlined(out)


def write_config(places: dict[str, tuple[int, int]]) -> None:
    found = re.search(r'SHEET = "([^"]*)"', CONFIG.read_text()) if CONFIG.exists() else None
    lines = "\n".join(f"\t{name} = Vector2.new({x}, {y})," for name, (x, y) in sorted(places.items()))
    CONFIG.write_text(
        f"""--!strict
-- Generated by assets/sprites/icons/build_icons.py. Only SHEET is edited by hand.
-- Painted menu icons. While SHEET is "" the icons in the UI atlas are used.

local Icons = {{}}

Icons.SHEET = "{found.group(1) if found else ""}"
Icons.FRAME = Vector2.new({FRAME}, {FRAME})

-- Top left corner of each icon in the sheet. Same names as in the UI atlas.
Icons.Frames = {{
{lines}
}} :: {{ [string]: Vector2 }}

return Icons
"""
    )


if __name__ == "__main__":
    frames: dict[str, np.ndarray] = {}
    for source, (key, names) in SOURCES.items():
        rgb = np.array(Image.open(HERE / "source" / f"{source}.png").convert("RGB"))
        tall, wide = rgb.shape[0] // GRID_ROWS, rgb.shape[1] // GRID_COLUMNS
        for index, name in enumerate(names):
            row, column = divmod(index, GRID_COLUMNS)
            cell = rgb[row * tall : (row + 1) * tall, column * wide : (column + 1) * wide]
            frames[name] = frame_of(cut(cell, key, name), name)

    sheet = np.zeros((512, SHEET_COLUMNS * FRAME, 4), np.uint8)
    places = {}
    for index, (name, frame) in enumerate(frames.items()):
        row, column = divmod(index, SHEET_COLUMNS)
        places[name] = (column * FRAME, row * FRAME)
        sheet[row * FRAME : (row + 1) * FRAME, column * FRAME : (column + 1) * FRAME] = frame
    Image.fromarray(sheet).save(HERE / "icons.png")
    write_config(places)
    print(f"{len(frames)} icons")
