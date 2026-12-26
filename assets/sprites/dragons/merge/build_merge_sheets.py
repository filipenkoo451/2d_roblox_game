#!/usr/bin/env python3
"""Make the colourless sheet that Golden, Diamond and Rainbow dragons are drawn from.

One picture per dragon serves all three tiers, because the colours are added in the game
(src/shared/MergeLook.luau). It has the dragon's own sheet twice, one above the other:
  top     the shading in grey, from dark to the full colour. Roblox multiplies it by the tier's
          colour (or by the rainbow).
  bottom  the light on top of it: white, see-through where there is none.
The brightness is spread out for each dragon by itself, so black and red dragons get as much
detail as light ones. The still picture decides how, and every frame uses the same steps, so
nothing flickers when a dragon walks or attacks.

Input:  assets/sprites/dragons/dragon_<name>_sheet.png (4 x 2 frames)
Output: assets/sprites/dragons/merge/<name>.png        (4 x 4 frames)

    python3 assets/sprites/dragons/merge/build_merge_sheets.py [names...]     # from the repo root
"""
import glob, os, sys

import numpy as np
from PIL import Image

D = "assets/sprites/dragons/"
FLOOR = 0.12  # the darkest grey: outlines stay a deep gold or blue, not black


def light(rgb):
    return (rgb @ np.array([0.3, 0.5, 0.2])) * 0.6 + rgb.max(axis=-1) * 0.4


def build(name):
    sheet = np.asarray(Image.open(D + f"dragon_{name}_sheet.png").convert("RGBA")) / 255.0
    size = sheet.shape[0] // 2
    assert sheet.shape[1] == size * 4 and size * 4 <= 1024, f"{name}: not a sheet of 4 x 2 frames"
    still = sheet[:size, :size]
    seen = np.sort(light(still[..., :3])[still[..., 3] > 0.5])
    lo, hi = np.percentile(seen, 1), np.percentile(seen, 98)
    level = light(sheet[..., :3])
    # Part contrast, part rank: a dragon with one main colour still gets all the steps.
    v = np.clip(0.6 * np.clip((level - lo) / max(hi - lo, 0.05), 0, 1) + 0.4 * np.searchsorted(seen, level) / len(seen), 0, 1)
    grey = FLOOR + (1 - FLOOR) * np.clip(v * 2, 0, 1)
    glow = np.clip(v * 2 - 1, 0, 1)
    alpha = sheet[..., 3]
    top = np.dstack([grey, grey, grey, alpha])
    bottom = np.dstack([np.ones_like(v)] * 3 + [glow * alpha])
    out = (np.vstack([top, bottom]) * 255).round().astype("uint8")
    Image.fromarray(out, "RGBA").save(D + f"merge/{name}.png")


if __name__ == "__main__":
    names = sys.argv[1:] or sorted(os.path.basename(p)[len("dragon_"):-len("_sheet.png")] for p in glob.glob(D + "dragon_*_sheet.png"))
    for n in names:
        build(n)
    print(len(names), "sheets")
