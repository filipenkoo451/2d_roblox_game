#!/usr/bin/env python3
"""Turn the 480 x 270 source pictures into the game's scrolling background layers.

Reads  assets/backgrounds/source/world<N>_scene.png (the full picture), _far.png
       (sky and distance only) and _near.png (the rest, on a flat key colour)
Writes assets/backgrounds/world<N>_far.png and world<N>_near.png (960 x 270)

Each layer is the picture next to its mirror image, so it repeats without a seam.
The near layer has its key colour removed and is raised so the ground starts
where the squad stands.

Usage: python3 assets/backgrounds/build_backgrounds.py [world numbers]
Needs: pillow, numpy
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).parent
W, H = 480, 270
GROUND_LINE = 0.68  # fraction of the height where the walkable ground starts

# ground: row where the walkable ground starts in the source picture.
# key: the flat colour behind the near layer.
WORLDS = {
    1: {"ground": 205, "key": "magenta"},
    2: {"ground": 186, "key": "magenta"},
    3: {"ground": 184, "key": "magenta"},
    4: {"ground": 193, "key": "magenta"},
    5: {"ground": 184, "key": "magenta"},
    6: {"ground": 200, "key": "magenta"},
    7: {"ground": 196, "key": "magenta"},
    8: {"ground": 193, "key": "green"},
}


def load(world: int, name: str) -> np.ndarray:
    source = Image.open(HERE / "source" / f"world{world}_{name}.png").convert("RGB")
    assert source.size == (W, H), f"world {world} {name} is {source.size}, expected {(W, H)}"
    return np.array(source)


def key_strength(rgb: np.ndarray, key: str) -> np.ndarray:
    """How much of the key colour each pixel has (about 255 for the pure key)."""
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    if key == "magenta":
        return np.minimum(r, b) - g
    return g - np.maximum(r, b)


def cut_out(rgb: np.ndarray, scene: np.ndarray, key: str) -> np.ndarray:
    """Alpha mask, with outline pixels the key colour bled into taken from the scene."""
    # Compared with the scene, so purple or green things in the art are kept.
    added = key_strength(rgb, key) - key_strength(scene, key)
    solid = (added < 45) & (key_strength(rgb, key) < 200)
    out = rgb.copy()
    spill = solid & (added > 10)
    out[spill] = scene[spill]
    return np.dstack([out, np.where(solid, 255, 0).astype(np.uint8)])


def raise_by(layer: np.ndarray, rows: int) -> np.ndarray:
    """Move the picture up and fill the bottom with mirrored ground rows."""
    if rows <= 0:
        return layer
    return np.vstack([layer[rows:], layer[-rows:][::-1]])


def build(world: int) -> None:
    info = WORLDS[world]
    rows = info["ground"] - round(GROUND_LINE * H)
    for name in ("far", "near"):
        rgb = load(world, name)
        if name == "far":
            layer = rgb
        else:
            layer = cut_out(rgb, load(world, "scene"), info["key"])
            layer[layer[..., 3] == 0] = 0
            layer = raise_by(layer, rows)
        tile = np.hstack([layer, layer[:, ::-1]])
        Image.fromarray(tile).save(HERE / f"world{world}_{name}.png")
    print(f"world {world}: raised {rows} px")


if __name__ == "__main__":
    for number in [int(a) for a in sys.argv[1:]] or sorted(WORLDS):
        build(number)
