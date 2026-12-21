--!strict
-- Placeholder pixel-art sprites drawn from text grids, so no image uploads are needed.
-- Each character is one pixel; "." is transparent. Swap for real sprite sheets later.

local PixelSprites = {}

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
}

-- Builds a transparent Frame holding the sprite. Set Size with a height scale;
-- the aspect-ratio constraint keeps pixels square.
function PixelSprites.build(name: string): Frame
	local sprite = PixelSprites.Sprites[name]
	assert(sprite, "Unknown sprite: " .. name)

	local rows = sprite.rows
	local h = #rows
	local w = 0
	for _, row in rows do
		w = math.max(w, #row)
	end

	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1

	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = w / h
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = frame

	for y, row in rows do
		for x = 1, #row do
			local color = sprite.palette[row:sub(x, x)]
			if color then
				local px = Instance.new("Frame")
				px.BorderSizePixel = 0
				px.BackgroundColor3 = color
				px.Position = UDim2.fromScale((x - 1) / w, (y - 1) / h)
				px.Size = UDim2.new(1 / w, 1, 1 / h, 1) -- 1px overlap hides seams
				px.Parent = frame
			end
		end
	end

	return frame
end

return PixelSprites
