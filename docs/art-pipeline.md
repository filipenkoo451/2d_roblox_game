# Art pipeline: 16-bit dragon sprites

Code-drawn sprites can't reach the look we want, so all the final art is real sprite sheets. The target is the 16-bit, SNES-era look of the reference clips: chunky pixels, bold dark outlines, rich shading, and painted pixel backgrounds. It should be our own art with dragons, never copies of another game's characters or scenes.

## 1. Style rules

| Thing | Rule |
|---|---|
| Dragon frame | 96 x 96 px canvas, dragon about 80 px tall, facing **right**, feet on the bottom row |
| Mob frame | 64 x 64 px (bosses 192 x 192 px), facing **left** |
| Background | 480 x 270 px per layer (sky, far, near, ground), drawn so it tiles left to right |
| On-screen scale | Each sprite pixel shows as 3 screen pixels at 1080p, so a dragon is about 25% of the screen height, as in the reference |
| Outline | 1 px dark outline, never pure black: use the darkest shade of the sprite's own colour |
| Palette | At most 32 colours per sprite. Each element has its own ramp: Fire is reds and oranges, Water is blues, Earth is browns and greens, Wind is teals and white |
| Light | From the top left, with 3 to 4 shades for each colour |
| Animation | Idle 4 frames, attack 4 frames, hit 2 frames, all in one row per animation |
| Background colour | Solid magenta `#FF00FF` when generating; we remove it later to make it transparent |

## 2. Gemini prompts

Paste a prompt into Gemini (image generation) and swap the words in [brackets]. Make a few versions and keep the best one. Gemini is good at single poses but not at even grids, so get one clean pose first, then build the animation frames from it (step 3).

**Dragon (one pose):**
> 16-bit SNES-style pixel art sprite of a [young fire dragon, red scales, orange wing membranes, yellow belly], full body, side view facing right, standing pose, chunky pixels, 1-pixel dark outline, top-left lighting, limited 32-colour palette, crisp hard pixel edges, no anti-aliasing, no blur, on a solid flat magenta #FF00FF background, game sprite, single character, centered

**Dragon sprite sheet (try it after you have a pose you like, and attach that image):**
> Using this exact dragon, make a 16-bit pixel art sprite sheet: one row of 4 idle animation frames (gentle breathing and wing flap), evenly spaced in equal square cells, same size and palette in every frame, solid magenta #FF00FF background, crisp pixels, no anti-aliasing

Change the words for the other moves: "4 attack frames, rearing back then breathing fire to the right" or "2 hurt frames, flinching backwards".

**Mob:**
> 16-bit SNES-style pixel art enemy sprite, [cute angry green slime monster], side view facing left, chunky pixels, 1-pixel dark outline, top-left lighting, limited palette, crisp edges, no anti-aliasing, solid magenta #FF00FF background, single character, centered

**Boss:**
> 16-bit SNES-style pixel art boss monster, [giant crowned slime king, purple, menacing], large and detailed, side view facing left, 1-pixel dark outline, rich shading, crisp pixels, no anti-aliasing, solid magenta #FF00FF background

**Background layer:**
> 16-bit SNES-style pixel art side-scrolling game background, [fantasy dragon village with wooden houses, red roofs, green trees, dirt road in the foreground], wide 16:9, painted pixel art, rich colours, crisp pixels, no anti-aliasing, flat front view for a 2D side-scroller, no characters, the left and right edges should line up so it can repeat

**HUD frame pieces:**
> 16-bit pixel art game UI kit: rounded dark-purple panels with gold pixel borders, a long banner bar, square menu buttons, an HP bar and an energy bar, crisp pixels, no anti-aliasing, solid magenta #FF00FF background

## 3. Clean-up in Pixelorama (free)

Download Pixelorama from https://orama-interactive.itch.io/pixelorama. Menu names can differ a little between versions.

1. **Open** the Gemini PNG.
2. **Fix the scale.** AI images are blurry "fake pixels". Use Image > Scale Image with **Nearest** interpolation, and shrink until one art pixel equals one real pixel (for example, 1024 px down to about 96 px for a dragon). Then check the size matches the table in section 1.
3. **Remove the background.** Use the Magic Wand on the magenta with tolerance 0 or low, then press Delete. Clean any pink fringe with the eraser.
4. **Fix stray pixels.** Use the pencil to fix broken outlines, extra colours and lone dots. Keep the palette small.
5. **Animate.** Copy the pose into new frames (the timeline at the bottom) and move the wings, head and tail 1 to 2 px per frame. Use onion skinning to check the motion.
6. **Export** with File > Export > Spritesheet, with the frames in a single row, as a PNG. Name it like `dragon_ember_idle.png`.

## 4. Upload to Roblox

1. Keep each PNG at **1024 x 1024 px or smaller**. A 96 px frame fits 10 frames per row.
2. In Studio, open **View > Asset Manager**, then **Bulk Import**, and pick the PNGs. Each one becomes an Image asset.
3. Right-click the image, choose **Copy Asset ID**, and paste it into `src/shared/SpriteSheets.luau` (see below). It looks like `rbxassetid://123456789`.
4. New uploads can show as grey while Roblox moderates them. That usually takes a few minutes.

## 5. How the code swaps placeholders for real art

We'll add a config file, `src/shared/SpriteSheets.luau`, in milestone 1:

```lua
return {
	Ember = {
		image = "rbxassetid://123456789",
		frameSize = Vector2.new(96, 96),
		animations = { idle = { row = 0, frames = 4, fps = 6 }, attack = { row = 1, frames = 4, fps = 10 } },
	},
}
```

`PixelSprites.build(name)` checks this table first. If a sheet exists, it returns an `ImageLabel` with:
- `ResampleMode = Enum.ResamplerMode.Pixelated`, which keeps the pixels crisp instead of blurry.
- `ImageRectSize = frameSize`, with `ImageRectOffset` stepped each frame to play the animation.
- A size that is a whole multiple of the frame size (3x at 1080p), so pixels stay even.

If there is no sheet yet, it falls back to today's code-drawn placeholder. That way art can arrive one sprite at a time without breaking the game.
