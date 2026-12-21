#!/usr/bin/env python3
"""Draw the JSON from render.luau as PNGs and report layout problems.

    lune run assets/ui/preview/render OUT && python3 assets/ui/preview/draw.py OUT FONT.ttf

FONT is Press Start 2P (Roblox's Arcade font). Reports text that doesn't fit its box, buttons
that leave the screen, and buttons too small for a finger on the phone.
"""
import json, os, sys
from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT, FONT = sys.argv[1], sys.argv[2]
ONLY = sys.argv[3:]
ATLAS = Image.open(os.path.join(HERE, "..", "ui_atlas.png")).convert("RGBA")
images, fonts = {}, {}
problems = set()


def load(ref):
    if ref == "atlas":
        return ATLAS
    if ref == "eggs":
        images[ref] = Image.open(os.path.join(HERE, "..", "eggs.png")).convert("RGBA")
    elif ref not in images:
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
        im = im.resize((w, h), Image.NEAREST)
    return tint(im, node.get("ImageColor3"), node.get("ImageTransparency", 0))


def wrap(text, chars):
    lines, line = [], ""
    for word in text.split(" "):
        if line and len(line) + 1 + len(word) > chars:
            lines.append(line); line = word
        else:
            line = (line + " " + word) if line else word
    return lines + [line]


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
        x, y = px + a * pw + b * s - ax * w, py + c * ph + d * s - ay * h
    ix, iy, iw, ih = round(x), round(y), round(x + w) - round(x), round(y + h) - round(y)
    name = path + "/" + node.get("Name", cls)
    layer = None
    if iw > 0 and ih > 0:
        bg = node.get("BackgroundTransparency", 0)
        if cls not in ("ScreenGui", "PlayerGui", "Folder") and bg < 1 and "Size" in node:
            layer = Image.new("RGBA", (iw, ih), (*node.get("BackgroundColor3", [163, 162, 165]), int(255 * (1 - bg))))
        if node.get("Image"):
            im = sprite(node, iw, ih, s)
            layer = im if layer is None else Image.alpha_composite(layer, im)
        if cls in ("ImageButton",) and node.get("Selectable", True):
            if x < -3 * s or y < -3 * s or x + w > canvas.width + 3 * s or y + h > canvas.height + 3 * s:
                if clip == (0, 0, canvas.width, canvas.height):
                    problems.add("%s: off screen %s" % (shot, name))
            if shot.startswith("phone") and (w / s < 34 or h / s < 20):
                problems.add("%s: small button %s %dx%d" % (shot, name, w / s, h / s))
    text = node.get("Text", "")
    if text and cls == "TextLabel":
        size = int(node["TextSize"] * s)
        text = text.replace("\ue002", "R$")
        lines = wrap(text, max(1, int((iw + 1) // size))) if node.get("TextWrapped") else [text]
        lh = size * node.get("LineHeight", 1)
        if max(len(l) for l in lines) * size > iw + size * 0.3 or len(lines) * lh - (lh - size) > ih + 2 * s:
            problems.add("%s: text does not fit %s '%s' (%dx%d)" % (shot, name, text, w / s, h / s))
        stroke = next((c for c in node["children"] if c["class"] == "UIStroke"), None)
        t = round(stroke["Thickness"] * s) if stroke else 0
        mask = Image.new("L", (canvas.width, ih + size * 2), 0)
        d = ImageDraw.Draw(mask); d.fontmode = "1"
        total = len(lines) * lh - (lh - size)
        ty = size + (0 if node.get("TextYAlignment") == "Top" else (ih - total) / 2)
        for i, line in enumerate(lines):
            lw = len(line) * size
            tx = {"Left": 0, "Right": iw - lw}.get(node["TextXAlignment"], (iw - lw) / 2)
            d.text((ix + round(tx), round(ty + i * lh)), line, 255, font=font(size))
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
        if content[3] * s > h:
            canvas.paste(tuple(node["ScrollBarImageColor3"]), (int(x + w - 4 * s), int(y), int(x + w), int(y + h * h / (content[3] * s))))
    for child in sorted(node["children"], key=lambda c: c.get("ZIndex", 1)):
        draw(canvas, child, x, y, w, h, s, clip, name, shot)


def backdrop(w, h):
    """A plain meadow, so the HUD is judged over something bright like the real game."""
    im = Image.new("RGBA", (w, h), (112, 172, 240, 255))
    im.paste((86, 150, 84, 255), (0, int(h * .5), w, h))
    im.paste((150, 105, 65, 255), (0, int(h * .7), w, h))
    p = max(1, round(h / 338))
    for i, (d, fx) in enumerate((("sproutwing", .17), ("blazehorn", .25), ("ember", .34), ("hearthscale", .43))):
        s = load("dragon:" + d).resize((128 * p, 128 * p), Image.NEAREST)
        im.alpha_composite(s, (int(w * fx) - 32 * p, int(h * (.70 + .05 * (i % 2))) - 128 * p))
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
