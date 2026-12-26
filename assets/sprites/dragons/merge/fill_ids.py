#!/usr/bin/env python3
"""Write the uploaded ids (ids.txt, one "<name> <id>" per line) into SpriteSheets.luau as `shades`.

    python3 assets/sprites/dragons/merge/fill_ids.py     # from the repo root
"""
import re

HERE = "assets/sprites/dragons/merge/"
SHEETS = "src/shared/SpriteSheets.luau"

ids = dict(line.split()[:2] for line in open(HERE + "ids.txt") if line.strip())
assert all(i.isdigit() for i in ids.values()), "an id is not a number"
assert len(set(ids.values())) == len(ids), "two dragons share an id"
used = set()


def fill(block):
    # SugarmawBaby's files are called sugarmaw_baby, all others are just lower case.
    key = block.group(1)
    names = [key.lower(), re.sub(r"(?<=[a-z])(?=[A-Z])", "_", key).lower()]
    name = next((n for n in names if n in ids), None)
    if not name:
        return block.group(0)
    used.add(name)
    body = re.sub(r"\n\t\tshades = [^\n]*", "", block.group(2))
    line = f'\n\t\tshades = "rbxassetid://{ids[name]}", -- merge/{name}.png'
    body, count = re.subn(r"(\n\t\tflash = [^\n]*)", lambda m: m.group(1) + line, body, count=1)
    assert count == 1, f"{key} has no flash line"
    return f"\n\t{key} = {{{body}\n\t}}"


text = open(SHEETS, newline="").read()
text = re.sub(r"\n\t(\w+) = \{(.*?)\n\t\}", fill, text, flags=re.S)
assert used == set(ids), f"not in SpriteSheets: {sorted(set(ids) - used)}"
open(SHEETS, "w", newline="").write(text)
print(len(used), "ids written")
