# Pictures for Golden, Diamond and Rainbow dragons

One colourless picture per dragon; `src/shared/MergeLook.luau` adds the colours in the game.

1. After a dragon's sheet changes, run `python3 assets/sprites/dragons/merge/build_merge_sheets.py <name>`.
2. Upload the new `<name>.png` and give the live game access to it.
3. Put `<name> <id>` in `ids.txt` and run `python3 assets/sprites/dragons/merge/fill_ids.py`, which
   writes the `shades` lines in `src/shared/SpriteSheets.luau`.
