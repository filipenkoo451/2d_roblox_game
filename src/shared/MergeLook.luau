--!strict
-- How merged dragons look: Golden, Diamond and Rainbow (CombatConfig.MergeTiers). Each dragon
-- has one colourless picture for all three (`shades` in SpriteSheets, made by
-- assets/sprites/dragons/merge/build_merge_sheets.py), and the colours are added here:
--   edge   its white flash picture, standing out on four sides behind the dragon
--   body   the grey shading, multiplied by the tier's colour: dark parts stay dark
--   light  the white light on top, so scales, eyes and claws stay crisp
--   shine  a bright band that runs over the dragon now and then
-- Used by the battle view and by the menus.

local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local MergeLook = {}

local rgb = Color3.fromRGB

-- Text and button colour of each tier.
MergeLook.Colors = { rgb(255, 206, 64), rgb(140, 232, 255), rgb(255, 128, 230) } :: { Color3 }

type Style = { edge: Color3, body: Color3, light: Color3 }

local STYLES: { Style } = {
	{ edge = rgb(255, 196, 44), body = rgb(230, 152, 18), light = rgb(255, 242, 150) },
	{ edge = rgb(150, 235, 255), body = rgb(66, 164, 240), light = rgb(238, 252, 255) },
	{ edge = rgb(255, 255, 255), body = rgb(255, 255, 255), light = rgb(255, 255, 255) }, -- takes RAINBOW below
}
local RAINBOW_TIER = 3
-- Place along the picture and colour. Red and pink are wide, because the ends of a picture are
-- mostly empty; the blues are light, or that part of the dragon turns black.
local RAINBOW = {
	{ 0, rgb(255, 45, 60) }, { 0.24, rgb(255, 45, 60) }, { 0.35, rgb(255, 140, 25) },
	{ 0.45, rgb(255, 225, 45) }, { 0.55, rgb(60, 225, 85) }, { 0.65, rgb(45, 190, 255) },
	{ 0.76, rgb(150, 110, 255) }, { 0.9, rgb(255, 80, 200) }, { 1, rgb(255, 80, 200) },
} :: { { any } }
local RAINBOW_LIGHT = 0.62 -- how white the light on a Rainbow is
local TILT = 30 -- degrees, for the rainbow and the shine
local SHINE = 0.4 -- how see-through the middle of the shine is
local SHINE_SECONDS = 1.1
local SHINE_PAUSE = 1.6
local EDGES = { Vector2.new(-1, 0), Vector2.new(1, 0), Vector2.new(0, -1), Vector2.new(0, 1) }

-- One picture of the look. `shift` is where its half of the picture starts.
export type Layer = { image: ImageLabel, shift: Vector2 }

local function rainbow(parent: Instance, white: number): UIGradient
	local points = {}
	for i, point in RAINBOW do
		points[i] = ColorSequenceKeypoint.new(point[1], (point[2] :: Color3):Lerp(Color3.new(1, 1, 1), white))
	end
	local new = Instance.new("UIGradient")
	new.Color = ColorSequence.new(points)
	new.Rotation = TILT
	new.Parent = parent
	return new
end

-- Whether this dragon can be drawn merged. (A new dragon needs its `shades` picture first.)
function MergeLook.has(sheet: any, tier: number): boolean
	return STYLES[tier] ~= nil and type(sheet.shades) == "string" and type(sheet.flash) == "string"
end

-- Draws the merged dragon in `parent`, on ZIndex `z` to `z` + 3. It takes the place of the
-- dragon's own picture, so the caller hides that one. `edge` is how far the edge stands out,
-- on both axes. Whoever changes the frame calls MergeLook.show with the layers.
-- `moves`: the shine runs over the dragon and the rainbow flows (one tween; off for small cards).
function MergeLook.layers(parent: Instance, sheet: any, tier: number, edge: UDim, z: number, moves: boolean): { Layer }
	local layers: { Layer } = {}
	if not MergeLook.has(sheet, tier) then
		return layers
	end
	local style = STYLES[tier]
	local function layer(name: string, picture: string, color: Color3, zIndex: number, shift: Vector2?): ImageLabel
		local image = Instance.new("ImageLabel")
		image.Name = name
		image.BackgroundTransparency = 1
		image.BorderSizePixel = 0
		image.Image = picture
		image.ImageColor3 = color
		image.Size = UDim2.fromScale(1, 1)
		image.ZIndex = zIndex
		image.Parent = parent
		table.insert(layers, { image = image, shift = shift or Vector2.zero })
		return image
	end
	for _, side in EDGES do
		local image = layer("MergeEdge", sheet.flash, style.edge, z)
		image.Position = UDim2.new(side.X * edge.Scale, side.X * edge.Offset, side.Y * edge.Scale, side.Y * edge.Offset)
		if tier == RAINBOW_TIER then
			rainbow(image, 0)
		end
	end
	local body = layer("MergeBody", sheet.shades, style.body, z + 1)
	-- The light is the lower half of the picture: two rows of frames further down.
	local light = layer("MergeLight", sheet.shades, style.light, z + 2, Vector2.new(0, 2 * sheet.size))
	local flow: UIGradient? = nil
	if tier == RAINBOW_TIER then
		flow = rainbow(body, 0)
		rainbow(light, RAINBOW_LIGHT)
	end
	if moves and not GuiService.ReducedMotionEnabled then
		local tween: Tween
		if flow then
			flow.Offset = Vector2.new(-0.12, 0)
			tween = TweenService:Create(flow, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Offset = Vector2.new(0.12, 0) })
		else
			local band = Instance.new("UIGradient")
			band.Rotation = TILT
			band.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.44, 1),
				NumberSequenceKeypoint.new(0.5, SHINE),
				NumberSequenceKeypoint.new(0.56, 1),
				NumberSequenceKeypoint.new(1, 1),
			})
			band.Offset = Vector2.new(-1, 0) -- out of the picture until it runs
			band.Parent = layer("MergeShine", sheet.flash, Color3.new(1, 1, 1), z + 3)
			tween = TweenService:Create(band, TweenInfo.new(SHINE_SECONDS, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1, false, SHINE_PAUSE), { Offset = Vector2.new(1, 0) })
		end
		tween:Play()
		body.Destroying:Once(function()
			tween:Cancel()
		end)
	end
	return layers
end

-- Points every layer at one frame: `offset` is the frame's corner in the dragon's own sheet.
function MergeLook.show(layers: { Layer }, offset: Vector2)
	for _, layer in layers do
		layer.image.ImageRectOffset = offset + layer.shift
	end
end

-- Dresses a battle sprite made by PixelSprites.buildImage: the look is drawn inside its Body,
-- which keeps its place and its movements but shows no picture of its own any more.
function MergeLook.wear(body: ImageLabel, sheet: any, tier: number): { Layer }
	local layers = MergeLook.layers(body, sheet, tier, UDim.new(2 / sheet.size, 0), 1, true)
	if #layers == 0 then
		return layers
	end
	for _, layer in layers do
		layer.image.ImageRectSize = body.ImageRectSize
		layer.image.ResampleMode = body.ResampleMode
	end
	MergeLook.show(layers, body.ImageRectOffset)
	body.Image = ""
	local flash = body:FindFirstChild("Flash") :: ImageLabel?
	if flash then
		flash.ZIndex = 5
	end
	return layers
end

return MergeLook
