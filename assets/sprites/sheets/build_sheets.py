#!/usr/bin/env python3
"""Packs the enemy sprites and their white hit-flash copies into a few sheets for Roblox.

One upload holds many sprites. Roblox shrinks images above 1024 px, so a sheet never gets bigger.
Each sprite is followed by its flash copy in the next cell, in the order of Enemies.luau and
Bosses.luau. New art can move the sprites after it, so after a rebuild upload every changed sheet
and put the new ids in SHEET_IDS below. That keeps src/shared/EnemySheets.luau and the images in step.

    python3 assets/sprites/sheets/build_sheets.py     # run from the repo root
"""
import os, re
from PIL import Image

ROOT = "assets/sprites"
SIDE = 1024
SHEET_IDS = {
    "mobs_1": "126778711985296",
    "bosses_1": "131940148928185",
    "bosses_2": "77861271812484",
    "bosses_3": "112241961102774",
    "bosses_4": "79075264312040",
}

def names(config, folder):
    text = open(f"src/shared/Config/{config}.luau", encoding="utf-8").read()
    found = re.findall(r'sprite = "(\w+)"', text)
    return [n for n in dict.fromkeys(found) if os.path.exists(f"{ROOT}/{folder}/{n}.png")]

def build(config, folder, size, sheet):
    cols = SIDE // size
    per = cols * cols // 2
    todo = names(config, folder)
    for page in range(0, len(todo), per):
        part = todo[page:page + per]
        out = Image.new("RGBA", (SIDE, SIDE))
        file = f"{sheet}_{page // per + 1}"
        for i, name in enumerate(part):
            art = Image.open(f"{ROOT}/{folder}/{name}.png").convert("RGBA")
            assert art.size == (size, size), name
            flash = Image.new("RGBA", art.size, (255, 255, 255, 0))
            flash.putalpha(art.getchannel("A"))
            x, y = (i * 2) % cols * size, (i * 2) // cols * size
            out.paste(art, (x, y))
            out.paste(flash, (x + size, y))
            image = SHEET_IDS[file]
            entries.append(f"\t{name} = {{ image = \"rbxassetid://{image}\", flash = \"rbxassetid://{image}\", size = {size}, offset = Vector2.new({x}, {y}), flashOffset = Vector2.new({x + size}, {y}) }},")
        out.save(f"{ROOT}/sheets/{file}.png")

entries = []
build("Enemies", "mobs", 128, "mobs")
build("Bosses", "bosses", 256, "bosses")

HEADER = """--!strict
-- Made by assets/sprites/sheets/build_sheets.py; don't edit by hand.
-- Enemy sprites that share an uploaded sheet, by the `sprite` name in Config/Enemies and Config/Bosses.
-- `offset` and `flashOffset` are the top-left corners (ImageRectOffset); both frames are `size` px square.

export type Sheet = { image: string, flash: string, size: number, offset: Vector2, flashOffset: Vector2 }

local EnemySheets: { [string]: Sheet } = {
"""
with open("src/shared/EnemySheets.luau", "w", encoding="utf-8", newline="\n") as f:
    f.write(HEADER + "\n".join(entries) + "\n}\n\nreturn EnemySheets\n")
