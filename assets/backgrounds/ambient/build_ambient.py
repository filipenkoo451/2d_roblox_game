"""Packs the small drifting things (petals, snow, embers, fish, clouds) into ambient.png.

Run from the repo root: python3 assets/backgrounds/ambient/build_ambient.py   (needs Pillow, numpy)
16 px cells drawn in white and grey, so the game can tint them, and clouds cut out of world 1's
sky. src/shared/Config/Ambient.luau lists where everything is.
"""
import numpy as np
from PIL import Image

CELL = 16
SHADES = {"#": (255, 255, 255, 255), "+": (205, 205, 215, 255), "-": (150, 150, 165, 255), "o": (255, 255, 255, 110), ".": (255, 255, 255, 45)}

SPRITES = [  # (row, column, drawing)
    # petal, tumbling
    (0, 0, " ## \n####\n+##+\n -- "), (0, 1, "  ##\n ###\n##+ \n-+  "), (0, 2, "  # \n ## \n ## \n +  "), (0, 3, "##  \n### \n +##\n  +-"),
    # leaf, tumbling
    (0, 4, "   ##\n ####\n###+ \n#++  \n-    "), (0, 5, "     \n ### \n#####\n -++-\n     "), (0, 6, "##   \n#### \n +###\n  ++#\n    -"), (0, 7, "  #  \n ##+ \n ##+ \n #+  \n -   "),
    # snow: flake, clump, dot
    (1, 0, "  #  \n # # \n# # #\n # # \n  #  "), (1, 1, " # \n###\n # "), (1, 2, "##\n#+"),
    # ember
    (1, 3, " o \no#o\n o "), (1, 4, "  .  \n .o. \n.o#o.\n .o. \n  .  "),
    # firefly glow, dim and bright
    (1, 5, "  .  \n .o. \n.o#o.\n .o. \n  .  "), (1, 6, "  .o.  \n .ooo. \n.oo#oo.\noo###oo\n.oo#oo.\n .ooo. \n  .o.  "),
    # rain
    (1, 7, "   #\n   #\n  + \n  + \n -  \n -  "),
    # bubble, big and small
    (2, 0, "  ###  \n +   # \n+ ##  #\n+ #   #\n+     #\n -   + \n  -++  "), (2, 1, " ## \n+# #\n+  #\n -+ "), (2, 2, " # \n+ #\n + "),
    # feather, rocking
    (2, 3, "     ##\n   ####\n ####+ \n###+   \n-+     "), (2, 4, "       \n ######\n####++ \n -++   \n       "), (2, 5, "##     \n####   \n +#### \n   +###\n     +-"),
    # void shard, turning
    (2, 6, "  #  \n ##+ \n ##+ \n##+--\n #+- \n  -  "), (2, 7, "  # \n #+ \n #+ \n #+ \n #- \n  - "),
    # fish, two tail beats
    (3, 0, "      ####   \n ##  ####### \n  ## ######-#\n   ##########\n  ## ####### \n ##   ####   "), (3, 1, "      ####   \n  #  ####### \n  ## ######-#\n   ##########\n  ## ####### \n  #   ####   "),
]


CLOUDS = {(0, 64): (70, 8, 190, 50), (109, 64): (255, 12, 380, 56), (128, 0): (165, 54, 232, 76)}  # place in the sheet: box in the sky


def draw(sheet, row, column, drawing):
    lines = drawing.split("\n")
    width = max(map(len, lines))
    left, top = column * CELL + (CELL - width) // 2, row * CELL + (CELL - len(lines)) // 2
    for y, line in enumerate(lines):
        for x, mark in enumerate(line):
            if mark != " ":
                sheet.putpixel((left + x, top + y), SHADES[mark])


def largest(mask):
    """Keeps only the biggest connected blob of a mask."""
    best, seen = [], np.zeros_like(mask)
    for start in zip(*np.nonzero(mask)):
        if seen[start]:
            continue
        seen[start], blob = True, [start]
        for y, x in blob:
            for spot in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= spot[0] < mask.shape[0] and 0 <= spot[1] < mask.shape[1] and mask[spot] and not seen[spot]:
                    seen[spot] = True
                    blob.append(spot)
        best = max(best, blob, key=len)
    keep = np.zeros_like(mask)
    for spot in best:
        keep[spot] = True
    return keep


def cloud(box):
    """Cuts a cloud out of world 1's sky: clouds are bright and hardly blue."""
    art = np.array(Image.open("assets/backgrounds/world1_far.png").convert("RGB").crop(box)).astype(int)
    keep = largest(art[..., 0] > 150)
    grey = np.clip(art.mean(axis=2) * 1.08, 0, 255)  # no blue left, so every world can tint it
    return Image.fromarray(np.dstack([grey, grey, grey, keep * 255]).astype(np.uint8)).crop(Image.fromarray(keep).getbbox())


def main():
    sheet = Image.new("RGBA", (256, 128))
    for sprite in SPRITES:
        draw(sheet, *sprite)
    for spot, box in CLOUDS.items():
        art = cloud(box)
        sheet.alpha_composite(art, spot)
        print("cloud at", spot, "size", art.size)
    sheet.save("assets/backgrounds/ambient/ambient.png")


main()
