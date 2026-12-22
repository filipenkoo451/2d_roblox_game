# Menu icons

48 painted icons replace the ones drawn by code: menu buttons, money, elements, status effects, gear slots and settings.

- Sheet: `assets/sprites/icons/icons.png`, 512 x 512, 64 px frames, eight per row. Places: `src/shared/Config/Icons.luau`.
- Raw pictures: `assets/sprites/icons/source/`. Rebuild both files with `python3 assets/sprites/icons/build_icons.py`.
- A changed sheet needs a new upload and a new `Icons.SHEET`. Add new icons at the end, so the others keep their places.

## Look

- Light from the top left. Same materials as the gear pictures: warm gold, steel, brown leather, violet crystal.
- The script adds a 2 px dark outline. Without it, the red dragon disappears on the red Team button.
- Colours are lifted a little by the script (12% saturation, 6% brightness). Don't push them further: louder colours make the art look machine-made.
- Icons that show at 14 to 16 px (coin, gem, elements, status effects) are one chunky shape with few details.

## Prompts

Gemini, all sheets in one chat, so the style stays the same. Each asks for "exactly eight icons, two rows of four, same style, same pixel size, same outline and light, on a solid flat pure green #00FF00 background, no text, no shadow on the background, wide empty gaps" and then lists the eight. Use magenta #FF00FF when an icon is green, and green when one is pink or violet.
