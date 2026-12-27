#!/usr/bin/env python3
"""Measures where every dragon, mob and boss touches the ground and writes
src/shared/SpriteFeet.luau, so the battle view can lay a shadow right under its feet.

Run from the repo root after adding or redrawing a sprite: python3 tools/build_sprite_feet.py
Needs Pillow and numpy.
"""
import re
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
FOOT_SHARE = 0.1  # the lowest tenth of the frame counts as feet
OPAQUE = 40


def picture(name: str) -> Path | None:
    if name.startswith("mob_"):
        path = ROOT / f"assets/sprites/mobs/{name}.png"
    elif name.startswith("boss_"):
        path = ROOT / f"assets/sprites/bosses/{name}.png"
    else:
        snake = re.sub(r"(?<!^)(?=[A-Z])", "_", name).lower()
        folder = ROOT / "assets/sprites/dragons"
        options = [folder / f"dragon_{name.lower()}.png", folder / f"dragon_{snake}.png"]
        path = next((p for p in options if p.exists()), options[0])
    return path if path.exists() else None


def main() -> None:
    names = []
    for file in ("SpriteSheets", "EnemySheets"):
        text = (ROOT / f"src/shared/{file}.luau").read_text(encoding="utf-8")
        names += re.findall(r"^\t(\w+) = \{", text, re.M)
    lines = []
    for name in sorted(set(names)):
        path = picture(name)
        if not path:
            print("no picture:", name)
            continue
        solid = np.asarray(Image.open(path).convert("RGBA"))[..., 3] > OPAQUE
        size = solid.shape[0]
        columns = np.where(solid[int(size * (1 - FOOT_SHARE)):].any(axis=0))[0]
        if len(columns) == 0:
            print("nothing near the ground:", name)
            continue
        left, right = columns[0] / size, (columns[-1] + 1) / size
        lines.append(f"\t{name} = Vector2.new({(left + right) / 2:.2f}, {right - left:.2f}),")
    out = [
        "--!strict",
        "-- Made by tools/build_sprite_feet.py; don't edit by hand.",
        "-- Where each creature touches the ground: X is the middle of its feet, Y how wide they",
        "-- stand, both as shares of its frame.",
        "",
        "local SpriteFeet: { [string]: Vector2 } = {",
        *lines,
        "}",
        "",
        "return SpriteFeet",
        "",
    ]
    (ROOT / "src/shared/SpriteFeet.luau").write_text("\n".join(out), encoding="utf-8")
    print(len(lines), "sprites")


if __name__ == "__main__":
    main()
