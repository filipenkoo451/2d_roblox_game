"""Builds the Discord server pictures (welcome picture, emoji) from the game's own sprites.

Run from anywhere: python3 assets/discord/build_discord.py   (needs Pillow)
"""
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "assets/store"))
import build_store as store  # noqa: E402

OUT = ROOT / "assets/discord"
RARITIES = ["common", "uncommon", "rare", "epic", "legendary", "mythic", "secret"]
BABIES = ["ember", "frostnip", "sproutwing", "clovertail", "gloomlet", "cinderpup", "gustlet", "glintkit", "foamfin", "featherkin"]
KEY = (255, 0, 255)  # sheet background, so the emoji can be cut out of a screenshot


def dragon(name):
    return store.o(store.dragon(name))


def welcome():
    scene = store.scene(2).crop((0, 60, 480, 260))
    for name, x, foot in (("empyrix", 425, 180), ("blazehorn", 362, 192), ("sugarmaw", 92, 190), ("sproutwing", 285, 196), ("frostnip", 205, 196), ("ember", 34, 196)):
        store.put(scene, dragon(name), x, foot)
    scene.alpha_composite(store.logo("Dragon Hatchers"), (163, 6))
    store.up(scene, 3).convert("RGB").save(OUT / "welcome_banner.png")


def emoji(sprite, name):
    """128 x 128, hard edges, the sprite as large as it fits."""
    sprite = sprite.crop(sprite.getchannel("A").point(lambda a: 255 * (a > 90)).getbbox())
    side = max(sprite.size)
    square = Image.new("RGBA", (side, side))
    square.alpha_composite(sprite, ((side - sprite.width) // 2, side - sprite.height))
    square = square.resize((side * 4, side * 4), 0).resize((128, 128), Image.LANCZOS)
    square.putalpha(square.getchannel("A").point(lambda a: 255 * (a > 127)))
    square.save(OUT / "emoji" / f"{name}.png")
    return square


if __name__ == "__main__":
    (OUT / "emoji").mkdir(exist_ok=True)
    welcome()
    cells = [emoji(store.o(store.egg(i, 2)), "egg_" + r) for i, r in enumerate(RARITIES)]
    cells += [emoji(dragon(b), b) for b in BABIES]
    cane = Image.open(ROOT / "assets/discord/clawcane.png").convert("RGBA")
    cells.append(emoji(store.o(cane), "clawcane"))
    for page in range(2):
        sheet = Image.new("RGB", (5 * 128, 2 * 128), KEY)
        for i, cell in enumerate(cells[page * 10 : page * 10 + 10]):
            sheet.paste(cell, (i % 5 * 128, i // 5 * 128), cell)
        store.up(sheet, 2).save(OUT / f"emoji_sheet_{page + 1}.png")
