#!/usr/bin/env python3
"""Turn the 480 x 270 source pictures into the game's scrolling background layers.

Reads  assets/backgrounds/source/<place>_scene.png (the full picture), _far.png
       (sky and distance only) and _near.png (the rest, on a flat key colour)
Writes assets/backgrounds/<place>_far.png and <place>_near.png (960 x 270)

A place is world1 to world8, arena_worldboss or arena_bossrush.

Each layer is the picture next to its mirror image, so it repeats without a seam.
The near layer has its key colour removed and is raised so the ground starts
where the squad stands.

The backdrops are single pictures, so they are only copied (and greyed, if tinted later).

Usage: python3 assets/backgrounds/build_backgrounds.py [places]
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
PLACES = {
    "world1": {"ground": 205, "key": "magenta"},
    "world2": {"ground": 186, "key": "magenta"},
    "world3": {"ground": 184, "key": "magenta"},
    "world4": {"ground": 193, "key": "magenta"},
    "world5": {"ground": 184, "key": "magenta"},
    "world6": {"ground": 200, "key": "magenta"},
    "world7": {"ground": 196, "key": "magenta"},
    "world8": {"ground": 193, "key": "green"},
    "arena_worldboss": {"ground": 198, "key": "magenta"},
    "arena_bossrush": {"ground": 216, "key": "magenta"},
}
BACKDROPS = {"backdrop_altar": "colour", "backdrop_rarehatch": "grey"}


def load(place: str, name: str) -> np.ndarray:
    source = Image.open(HERE / "source" / f"{place}_{name}.png").convert("RGB")
    assert source.size == (W, H), f"{place} {name} is {source.size}, expected {(W, H)}"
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


def build(place: str) -> None:
    info = PLACES[place]
    rows = info["ground"] - round(GROUND_LINE * H)
    for name in ("far", "near"):
        rgb = load(place, name)
        if name == "far":
            layer = rgb
        else:
            layer = cut_out(rgb, load(place, "scene"), info["key"])
            layer[layer[..., 3] == 0] = 0
            layer = raise_by(layer, rows)
        tile = np.hstack([layer, layer[:, ::-1]])
        Image.fromarray(tile).save(HERE / f"{place}_{name}.png")
    print(f"{place}: raised {rows} px")


def build_backdrop(name: str) -> None:
    picture = Image.open(HERE / "source" / f"{name}.png").convert("RGB")
    assert picture.size == (W, H), f"{name} is {picture.size}, expected {(W, H)}"
    if BACKDROPS[name] == "grey":
        picture = picture.convert("L").convert("RGB")
    picture.save(HERE / f"{name}.png")
    print(name)


if __name__ == "__main__":
    for wanted in sys.argv[1:] or [*PLACES, *BACKDROPS]:
        if wanted in BACKDROPS:
            build_backdrop(wanted)
        else:
            build(wanted)
