#!/usr/bin/env python3
"""Draw the JSON from render.luau as PNGs and report layout problems.

    lune run assets/ui/preview/render OUT && python3 assets/ui/preview/draw.py OUT FONT.ttf

FONT is Press Start 2P (Roblox's Arcade font). Reports text that doesn't fit its box, buttons
that leave the screen, and buttons too small for a finger on the phone.
"""
import json, math, os, sys
from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT, FONT = sys.argv[1], sys.argv[2]
ONLY = sys.argv[3:]
ASSETS = os.path.join(HERE, "..", "..")
FILES = {"ambient": os.path.join(ASSETS, "backgrounds", "ambient", "ambient.png"), "winter": os.path.join(HERE, "..", "winter.png"), "cane": os.path.join(HERE, "..", "claw_cane.png"), "icons": os.path.join(ASSETS, "sprites", "icons", "icons.png"), "pets": os.path.join(ASSETS, "sprites", "pets", "pets.png"), "pets_golden": os.path.join(ASSETS, "sprites", "pets", "pets_golden.png"), "eggs": os.path.join(ASSETS, "sprites", "eggs", "eggs.png"), "gear": os.path.join(ASSETS, "sprites", "gear", "gear.png")}
images, fonts = {}, {}
problems = set()


def load(ref):
    if ref in images:
        return images[ref]
    if ref in FILES:
        images[ref] = Image.open(FILES[ref]).convert("RGBA")
    elif ref.startswith("atlas:"):
        images[ref] = Image.open(os.path.join(HERE, "..", "ui_atlas_%s.png" % ref.split(":")[1])).convert("RGBA")
    elif ref.startswith("merge:"):
        images[ref] = Image.open(os.path.join(ASSETS, "sprites", "dragons", "merge", ref.split(":")[1] + ".png")).convert("RGBA")
    elif ref.startswith("enemy:"):
        name = ref.split(":")[1]
        images[ref] = Image.open(os.path.join(ASSETS, "sprites", "bosses" if name.startswith("boss") else "mobs", name + ".png")).convert("RGBA")
    elif ref.startswith(("world", "backdrop", "arena")):
        images[ref] = Image.open(os.path.join(ASSETS, "backgrounds", ref + ".png")).convert("RGBA")
    else:
        images[ref] = Image.open(os.path.join(HERE, "..", "..", "sprites", "dragons", "dragon_%s.png" % ref.split(":")[1])).convert("RGBA")
    return images[ref]


def font(size):
    if size not in fonts:
        fonts[size] = ImageFont.truetype(FONT, size)
    return fonts[size]


def tint(im, color, transparency):
    r, g, b, a = im.split()
    c = color or [255, 255, 255]
    if c != [255, 255, 255]:
        r, g, b = (ch.point([i * v // 255 for i in range(256)]) for ch, v in zip((r, g, b), c))
    if transparency:
        a = a.point([int(i * (1 - transparency)) for i in range(256)])
    return Image.merge("RGBA", (r, g, b, a))


def ramp(points, t):
    """The value of a ColorSequence or NumberSequence at t."""
    t = min(1, max(0, t))
    for (a, va), (b, vb) in zip(points, points[1:]):
        if t <= b:
            u = (t - a) / (b - a) if b > a else 0
            return [x + (y - x) * u for x, y in zip(va, vb)] if isinstance(va, list) else va + (vb - va) * u
    return points[-1][1]


def shade(im, grad):
    """A UIGradient: multiplies colour and opacity along a line through the middle."""
    w, h = im.size
    angle = math.radians(grad.get("Rotation", 0))
    dx, dy = math.cos(angle), math.sin(angle)
    reach = abs(w * dx) + abs(h * dy)
    shift = grad.get("Offset", [0, 0])
    line = [i / 255 for i in range(256)]
    colors = [ramp(grad["Color"], t) if "Color" in grad else [255, 255, 255] for t in line]
    clear = [ramp(grad["Transparency"], t) if "Transparency" in grad else 0 for t in line]
    place = Image.new("L", (w, h))
    place.putdata([int(255 * min(1, max(0, 0.5 + ((x - w / 2 - shift[0] * w) * dx + (y - h / 2 - shift[1] * h) * dy) / reach))) for y in range(h) for x in range(w)])
    r, g, b, a = im.split()
    r, g, b = (ImageChops.multiply(ch, place.point([int(c[i]) for c in colors])) for i, ch in enumerate((r, g, b)))
    return Image.merge("RGBA", (r, g, b, ImageChops.multiply(a, place.point([int(255 * (1 - c)) for c in clear]))))


def sprite(node, w, h, s):
    im = load(node["Image"])
    size = node.get("ImageRectSize", [0, 0])
    if size[0]:
        x, y = node.get("ImageRectOffset", [0, 0])
        im = im.crop((int(x), int(y), int(x + size[0]), int(y + size[1])))
    if node.get("ScaleType") == "Slice":
        k = node.get("SliceScale", 1) * s
        x0, y0, x1, y1 = node["SliceCenter"]
        out = Image.new("RGBA", (w, h))
        xs, ys = [0, x0, x1, im.width], [0, y0, y1, im.height]
        l, t, r, b = round(x0 * k), round(y0 * k), round((im.width - x1) * k), round((im.height - y1) * k)
        if l + r > w:
            l = r = w // 2
        if t + b > h:
            t = b = h // 2
        dx, dy = [0, l, w - r, w], [0, t, h - b, h]
        for i in range(3):
            for j in range(3):
                dw, dh = dx[i + 1] - dx[i], dy[j + 1] - dy[j]
                if dw > 0 and dh > 0:
                    out.paste(im.crop((int(xs[i]), int(ys[j]), int(xs[i + 1]), int(ys[j + 1]))).resize((dw, dh), Image.NEAREST), (dx[i], dy[j]))
        im = out
    else:
        if node.get("ScaleType") == "Crop":
            part = min(im.width / w, im.height / h)
            cw, ch = round(w * part), round(h * part)
            left, top = (im.width - cw) // 2, (im.height - ch) // 2
            im = im.crop((left, top, left + cw, top + ch))
        im = im.resize((w, h), Image.BILINEAR if node.get("ResampleMode") == "Default" else Image.NEAREST)
    return tint(im, node.get("ImageColor3"), node.get("ImageTransparency", 0))


def draw(canvas, node, px, py, pw, ph, s, clip, path, shot):
    if node.get("Visible") is False:
        return
    cls = node["class"]
    x, y, w, h = px, py, pw, ph
    if "Size" in node:
        a, b, c, d = node["Size"]
        w, h = a * pw + b * s, c * ph + d * s
        a, b, c, d = node.get("Position", [0, 0, 0, 0])
        ax, ay = node.get("AnchorPoint", [0, 0])
        grow = next((c.get("Scale", 1) for c in node["children"] if c["class"] == "UIScale"), 1)
        w, h = w * grow, h * grow
        x, y = px + a * pw + b * s - ax * w, py + c * ph + d * s - ay * h
        s *= grow
    ix, iy, iw, ih = round(x), round(y), round(x + w) - round(x), round(y + h) - round(y)
    name = path + "/" + node.get("Name", cls)
    layer = None
    if iw > 0 and ih > 0:
        bg = node.get("BackgroundTransparency", 0)
        if cls not in ("ScreenGui", "PlayerGui", "Folder") and bg < 1 and "Size" in node:
            layer = Image.new("RGBA", (iw, ih), (*node.get("BackgroundColor3", [163, 162, 165]), int(255 * (1 - bg))))
        if node.get("Image"):
            im = sprite(node, iw, ih, s)
            grad = next((c for c in node["children"] if c["class"] == "UIGradient"), None)
            if grad:
                im = shade(im, grad)
            layer = im if layer is None else Image.alpha_composite(layer, im)
        if cls in ("ImageButton",) and node.get("Selectable", True):
            if x < -3 * s or y < -3 * s or x + w > canvas.width + 3 * s or y + h > canvas.height + 3 * s:
                if clip == (0, 0, canvas.width, canvas.height):
                    problems.add("%s: off screen %s" % (shot, name))
            if shot.startswith("phone") and node.get("Name") != "VolumeStep" and (w / s < 34 or h / s < 20):
                problems.add("%s: small button %s %dx%d" % (shot, name, w / s, h / s))
    text = node.get("Text", "")
    if text and cls == "TextLabel" and node.get("TextTransparency", 0) >= 1:  # a paragraph; its lines are children
        lines = [c for c in node["children"] if c.get("Text")]
        if any(c["Position"][3] < -2 or c["Position"][3] + c["Size"][3] > h / s + 2 for c in lines):
            problems.add("%s: text does not fit %s '%s' (%dx%d)" % (shot, name, text, w / s, h / s))
    elif text and cls == "TextLabel":
        # Like Roblox: letters are 4/7 of TextSize wide and sit a little below the middle.
        line = node["TextSize"] * s
        size = max(1, round(line * 4 / 7))
        text = text.replace("\ue002", "R$")
        lw = len(text) * size
        if lw > iw + size * 0.3:
            problems.add("%s: text does not fit %s '%s' (%dx%d)" % (shot, name, text, w / s, h / s))
        pad = next((c["PaddingBottom"][1] * s for c in node["children"] if c["class"] == "UIPadding"), 0)
        stroke = next((c for c in node["children"] if c["class"] == "UIStroke"), None)
        t = round(stroke["Thickness"] * s) if stroke else 0
        mask = Image.new("L", (canvas.width, ih + size * 2), 0)
        d = ImageDraw.Draw(mask); d.fontmode = "1"
        ty = size + (ih - pad) / 2 + 0.09 * line - size * 7 / 16
        tx = {"Left": 0, "Right": iw - lw}.get(node["TextXAlignment"], (iw - lw) / 2)
        d.text((ix + round(tx), round(ty)), text, 255, font=font(size))
        at = (0, iy - size)
        if clip:
            m2 = Image.new("L", mask.size, 0)
            m2.paste(255, (int(clip[0]), int(clip[1] - at[1]), int(clip[2]), int(clip[3] - at[1])))
        if t:
            edge = Image.new("L", mask.size, 0)
            for ox in (-t, 0, t):
                for oy in (-t, 0, t):
                    edge = ImageChops.lighter(edge, ImageChops.offset(mask, ox, oy))
            canvas.paste(tuple(stroke["Color"]), at, ImageChops.multiply(edge, m2))
        canvas.paste(tuple(node["TextColor3"]), at, ImageChops.multiply(mask, m2))
    if layer is not None:
        ox, oy = ix, iy
        if node.get("Rotation"):
            big = layer.rotate(-node["Rotation"], Image.NEAREST, expand=True)
            ox, oy = ix - (big.width - iw) // 2, iy - (big.height - ih) // 2
            layer = big
        l, t2 = max(int(clip[0]), ox), max(int(clip[1]), oy)
        r, b2 = min(int(clip[2]), ox + layer.width), min(int(clip[3]), oy + layer.height)
        if r > l and b2 > t2:
            canvas.alpha_composite(layer.crop((l - ox, t2 - oy, r - ox, b2 - oy)), (l, t2))
    if cls == "ScrollingFrame":
        clip = (max(clip[0], x), max(clip[1], y), min(clip[2], x + w), min(clip[3], y + h))
        content = node["CanvasSize"]
        cx, cy = node.get("CanvasPosition", [0, 0])
        x, y = x - cx * s, y - cy * s
        if content[1] * s > w:
            sx, wide = clip[0] + (clip[2] - clip[0]) * cx / content[1], w * w / (content[1] * s)
            canvas.paste(tuple(node["ScrollBarImageColor3"]), (int(sx), int(clip[3] - 4 * s), int(sx + wide), int(clip[3])))
        if content[3] * s > h:
            canvas.paste(tuple(node["ScrollBarImageColor3"]), (int(x + w - 4 * s), int(y), int(x + w), int(y + h * h / (content[3] * s))))
    if node.get("ClipsDescendants"):
        clip = (max(clip[0], x), max(clip[1], y), min(clip[2], x + w), min(clip[3], y + h))
    for child in sorted(node["children"], key=lambda c: (c.get("DisplayOrder", 0), c.get("ZIndex", 1))):
        draw(canvas, child, x, y, w, h, s, clip, name, shot)


def backdrop(w, h):
    """The first world with a squad and a boss, so everything is judged over the real, bright art."""
    im = Image.new("RGBA", (w, h), (112, 172, 240, 255))
    for ref in ("world1_far", "world1_near"):
        layer = load(ref)
        wide = max(w, round(layer.width * h / layer.height))
        im.alpha_composite(layer.resize((wide, h), Image.NEAREST).crop((0, 0, w, h)))
    p = max(1, round(h / 338))
    for i, (d, fx) in enumerate((("sproutwing", .17), ("blazehorn", .25), ("ember", .34), ("hearthscale", .43))):
        s = load("dragon:" + d).resize((128 * p, 128 * p), Image.NEAREST)
        im.alpha_composite(s, (int(w * fx) - 32 * p, int(h * (.70 + .05 * (i % 2))) - 128 * p))
    boss = load("enemy:boss_grumblemill").resize((256 * p, 256 * p), Image.NEAREST)
    im.alpha_composite(boss, (int(w * .7) - 128 * p, int(h * .78) - 256 * p))
    return im


for shot in json.load(open(os.path.join(OUT, "index.json"))):
    if ONLY and not any(shot.startswith(o) for o in ONLY):
        continue
    data = json.load(open(os.path.join(OUT, shot + ".json")))
    s = 2 if data["width"] < 1100 else 1
    W, H = int(data["width"] * s), int(data["height"] * s)
    canvas = backdrop(W, H)
    draw(canvas, data["root"], 0, 0, W, H, s, (0, 0, W, H), "", shot)
    # Roblox's own menu and chat buttons.
    d = ImageDraw.Draw(canvas)
    d.rounded_rectangle((12 * s, 8 * s, 56 * s, 52 * s), 22 * s, (20, 20, 24, 255))
    d.rounded_rectangle((64 * s, 8 * s, 160 * s, 52 * s), 22 * s, (20, 20, 24, 255))
    canvas.convert("RGB").save(os.path.join(OUT, shot + ".png"))
print("\n".join(sorted(problems)) or "no layout problems")
