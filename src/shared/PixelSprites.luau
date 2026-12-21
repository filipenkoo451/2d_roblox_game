--!strict
-- Placeholder pixel-art sprites drawn from text grids, so no image uploads are needed.
-- Each character is one pixel; "." is transparent. Swap for real sprite sheets later.

local PixelSprites = {}

type Sprite = { palette: { [string]: Color3 }, rows: { string } }

PixelSprites.Sprites = {
	Dragon = {
		palette = {
			R = Color3.fromRGB(220, 70, 50),
			D = Color3.fromRGB(130, 30, 30),
			Y = Color3.fromRGB(250, 200, 90),
			O = Color3.fromRGB(255, 140, 40),
			W = Color3.fromRGB(255, 255, 255),
			K = Color3.fromRGB(20, 20, 20),
		},
		rows = {
			"..........DD....",
			".........DRRD...",
			"........DRRRRD..",
			"...OO...DRWKRRD.",
			"..OOOO..DRRRRRRD",
			".OOOOOO.DRRRDDD.",
			"OOOOOODDRRRD....",
			".OOODRRRRRRD....",
			"...DRRYYYRRD....",
			"..DRRYYYYRRD....",
			"DDRRRYYYRRD.....",
			".DD.DRRRRD......",
			"....DD..DD......",
		},
	},
	Slime = {
		palette = {
			G = Color3.fromRGB(110, 200, 90),
			L = Color3.fromRGB(190, 240, 170),
			D = Color3.fromRGB(60, 130, 50),
			K = Color3.fromRGB(20, 20, 20),
		},
		rows = {
			"....GGGG....",
			"..GGGGGGGG..",
			".GGLGGGGGGG.",
			".GLLGGGGGGG.",
			"GGGKGGGKGGGG",
			"GGGKGGGKGGGG",
			"GGGGGGGGGGGG",
			"GGGGGGGGGGGG",
			".DDDDDDDDDD.",
		},
	},
	Bat = {
		palette = {
			P = Color3.fromRGB(120, 70, 160),
			Y = Color3.fromRGB(255, 220, 80),
		},
		rows = {
			"P..........P",
			"PP..PPPP..PP",
			"PPPPPPPPPPPP",
			".PPPYPPYPPP.",
			"..PPPPPPPP..",
			"...P....P...",
		},
	},
	Cloud = {
		palette = {
			W = Color3.fromRGB(255, 255, 255),
			S = Color3.fromRGB(210, 225, 245),
		},
		rows = {
			".....WWW......",
			"...WWWWWWW....",
			".WWWWWWWWWWWW.",
			"WWWWWWWWWWWWWW",
			".SSSSSSSSSSSS.",
		},
	},
} :: { [string]: Sprite }

-- Colour swaps: one dragon grid, a different look per element.
PixelSprites.Palettes = {
	Terra = {
		R = Color3.fromRGB(175, 125, 65),
		D = Color3.fromRGB(90, 60, 30),
		Y = Color3.fromRGB(235, 205, 130),
		O = Color3.fromRGB(120, 170, 70),
	},
	Ember = {},
	Gale = {
		R = Color3.fromRGB(60, 190, 150),
		D = Color3.fromRGB(20, 100, 80),
		Y = Color3.fromRGB(220, 250, 200),
		O = Color3.fromRGB(180, 240, 255),
	},
	Tide = {
		R = Color3.fromRGB(60, 120, 230),
		D = Color3.fromRGB(20, 50, 130),
		Y = Color3.fromRGB(170, 220, 255),
		O = Color3.fromRGB(120, 230, 255),
	},
	SlimeKing = {
		G = Color3.fromRGB(200, 80, 160),
		L = Color3.fromRGB(250, 170, 220),
		D = Color3.fromRGB(120, 40, 100),
	},
} :: { [string]: { [string]: Color3 } }

-- Builds a transparent CanvasGroup holding the sprite. Set Size with a height scale;
-- the aspect-ratio constraint keeps pixels square. GroupTransparency and GroupColor3
-- give cheap fades and hit tints. Runs of same-coloured pixels share one Frame.
function PixelSprites.build(name: string, paletteName: string?): CanvasGroup
	local sprite = PixelSprites.Sprites[name]
	assert(sprite, "Unknown sprite: " .. name)
	local overrides: { [string]: Color3 } = if paletteName then PixelSprites.Palettes[paletteName] or {} else {}

	local rows = sprite.rows
	local h = #rows
	local w = 0
	for _, row in rows do
		w = math.max(w, #row)
	end

	local group = Instance.new("CanvasGroup")
	group.Name = paletteName or name
	group.BackgroundTransparency = 1

	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = w / h
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = group

	for y, row in rows do
		local x = 1
		while x <= #row do
			local ch = row:sub(x, x)
			local last = x
			while last < #row and row:sub(last + 1, last + 1) == ch do
				last += 1
			end
			local color = overrides[ch] or sprite.palette[ch]
			if color then
				local px = Instance.new("Frame")
				px.BorderSizePixel = 0
				px.BackgroundColor3 = color
				px.Position = UDim2.fromScale((x - 1) / w, (y - 1) / h)
				px.Size = UDim2.new((last - x + 1) / w, 1, 1 / h, 1) -- 1px overlap hides seams
				px.Parent = group
			end
			x = last + 1
		end
	end

	return group
end

return PixelSprites
