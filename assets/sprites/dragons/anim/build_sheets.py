"""Pack animated dragon frames into one sheet per dragon (layout: docs/production/handoffs/dragons.md).

Input:  assets/sprites/dragons/anim/<name>/idle_0..3.png and/or walk_0..2.png,
        each the same square size as the still (128 or 192), same canvas and feet line.
        A flyer with no walk frames may have up to 8 idle frames (they fill row 0, then row 1),
        plus an optional order.txt giving the play order as frame numbers (e.g. "0 1 2 3 2 4").
Output: assets/sprites/dragons/dragon_<name>_sheet.png        (4 columns x 2 rows)
        assets/sprites/dragons/dragon_<name>_sheet_flash.png  (white silhouettes, same grid)
Row 0 = idle/fly frames, row 1 = walk frames (stand, left step, right step).
An optional attack.png (open mouth, same canvas) goes in cell (3,1), shown just after each shot.
Cell (0,0) is always a full frame: idle_0 if it exists, else the still.
Run from the repo root: python3 assets/sprites/dragons/anim/build_sheets.py [names...]
Prints the SpriteSheets `frames` lines for each dragon.
"""
import os, sys
from PIL import Image

D = "assets/sprites/dragons/"
A = D + "anim/"


def flash(im):
    a = im.split()[3].point(lambda v: 255 if v >= 250 else 0)  # soft glow pixels (alpha < 250) stay out of the flash
    w = Image.new("RGBA", im.size, (255, 255, 255, 0))
    w.putalpha(a)
    return w


def build(name):
    still = Image.open(D + f"dragon_{name}.png").convert("RGBA")
    F = still.size[0]
    idle = [Image.open(A + f"{name}/idle_{i}.png").convert("RGBA") for i in range(8) if os.path.exists(A + f"{name}/idle_{i}.png")]
    walk = [Image.open(A + f"{name}/walk_{i}.png").convert("RGBA") for i in range(3) if os.path.exists(A + f"{name}/walk_{i}.png")]
    for f in idle + walk:
        assert f.size == (F, F), f"{name}: frame size {f.size} != still {F}"
    assert len(idle) <= 4 or not walk, f"{name}: more than 4 idle frames only for flyers without walk frames"
    sheet = Image.new("RGBA", (F * 4, F * 2), (0, 0, 0, 0))
    row0 = idle if idle else [still]
    for i, f in enumerate(row0):
        sheet.alpha_composite(f, ((i % 4) * F, (i // 4) * F))
    for i, f in enumerate(walk):
        sheet.alpha_composite(f, (i * F, F))
    attack = A + f"{name}/attack.png"
    if os.path.exists(attack):
        assert len(row0) < 8, f"{name}: cell (3,1) is taken by an idle frame"
        a = Image.open(attack).convert("RGBA")
        assert a.size == (F, F), f"{name}: attack size {a.size} != still {F}"
        sheet.alpha_composite(a, (3 * F, F))
    sheet.save(D + f"dragon_{name}_sheet.png")
    flash(sheet).save(D + f"dragon_{name}_sheet_flash.png")
    v = lambda c, r: f"Vector2.new({c}, {r})"
    order = list(range(len(row0)))
    if os.path.exists(A + f"{name}/order.txt"):
        order = [int(t) for t in open(A + f"{name}/order.txt").read().split()]
        assert all(0 <= i < len(row0) for i in order), f"{name}: order.txt names a missing frame"
    idle_cells = [v(i % 4, i // 4) for i in order]
    if len(walk) == 3:
        walk_cells = [v(0, 1), v(1, 1), v(0, 1), v(2, 1)]
    else:
        walk_cells = idle_cells
    print(f"{name}: sheet {sheet.size}")
    extra = f", attack = {{ {v(3, 1)} }}" if os.path.exists(A + f"{name}/attack.png") else ""
    print(f"\t\tframes = {{ idle = {{ {', '.join(idle_cells)} }}, walk = {{ {', '.join(walk_cells)} }}{extra} }},")


if __name__ == "__main__":
    names = sys.argv[1:] or sorted(n for n in os.listdir(A) if os.path.isdir(A + n))
    for n in names:
        build(n)
