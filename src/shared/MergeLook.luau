--!strict
-- How merged dragons look: Golden, Diamond and Rainbow (CombatConfig.MergeTiers), made in
-- code from the pictures every dragon already has, so no new picture is needed. A coloured
-- edge stands behind the dragon and a see-through layer of colour lies on top of it, both
-- drawn with its white flash picture. Used by the battle view and by the menus.

local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local MergeLook = {}

local rgb = Color3.fromRGB

-- Text and button colour of each tier.
MergeLook.Colors = { rgb(255, 206, 64), rgb(140, 232, 255), rgb(255, 128, 230) } :: { Color3 }

type Style = {
	edge: Color3,
	body: Color3, -- multiplies the dragon's own colours
	colors: { { any } }, -- { place 0 to 1, colour }, along the picture
	clear: number, -- how see-through the colour layer is
	shine: number?, -- the same for the bright band in the middle, if it has one
	-- For Shadow dragons: a clearer layer, or their black, faces and scales wash out. The others
	-- need the stronger one, or red dragons don't look golden or icy.
	darkClear: number,
	darkShine: number?,
}

local STYLES: { Style } = {
	{
		edge = rgb(255, 190, 40),
		body = rgb(255, 215, 120),
		colors = { { 0, rgb(255, 196, 40) }, { 0.44, rgb(255, 196, 40) }, { 0.5, rgb(255, 255, 220) }, { 0.56, rgb(255, 196, 40) }, { 1, rgb(255, 196, 40) } },
		clear = 0.6,
		shine = 0.35,
		darkClear = 0.8,
		darkShine = 0.5,
	},
	{
		edge = rgb(150, 235, 255),
		body = rgb(110, 200, 255), -- takes the red out, or warm dragons stay orange
		colors = { { 0, rgb(140, 230, 255) }, { 0.44, rgb(140, 230, 255) }, { 0.5, rgb(255, 255, 255) }, { 0.56, rgb(140, 230, 255) }, { 1, rgb(140, 230, 255) } },
		clear = 0.4,
		shine = 0.15,
		darkClear = 0.6,
		darkShine = 0.35,
	},
	{
		edge = rgb(255, 255, 255), -- takes the rainbow below
		body = rgb(255, 255, 255),
		colors = { { 0, rgb(255, 60, 70) }, { 0.18, rgb(255, 60, 70) }, { 0.32, rgb(255, 160, 30) }, { 0.45, rgb(255, 240, 50) }, { 0.58, rgb(50, 235, 110) }, { 0.7, rgb(50, 170, 255) }, { 0.85, rgb(200, 80, 255) }, { 1, rgb(255, 70, 190) } },
		clear = 0.55,
		darkClear = 0.65,
	},
}
local RAINBOW = 3
local SHINE_SECONDS = 1.1
local SHINE_PAUSE = 1.6
local EDGES = { Vector2.new(-1, 0), Vector2.new(1, 0), Vector2.new(0, -1), Vector2.new(0, 1) }

local function gradient(parent: Instance, style: Style, withShine: boolean, dark: boolean): UIGradient
	local new = Instance.new("UIGradient")
	local points = {}
	for i, point in style.colors do
		points[i] = ColorSequenceKeypoint.new(point[1], point[2])
	end
	new.Color = ColorSequence.new(points)
	new.Rotation = 30
	local clear = if dark then style.darkClear else style.clear
	local shine = if dark then style.darkShine else style.shine
	if withShine and shine then
		new.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, clear),
			NumberSequenceKeypoint.new(0.44, clear),
			NumberSequenceKeypoint.new(0.5, shine),
			NumberSequenceKeypoint.new(0.56, clear),
			NumberSequenceKeypoint.new(1, clear),
		})
	elseif withShine then
		new.Transparency = NumberSequence.new(clear)
	end
	new.Parent = parent
	return new
end

-- What to multiply the dragon's own picture with.
function MergeLook.bodyColor(tier: number): Color3
	local style = STYLES[tier]
	return if style then style.body else Color3.new(1, 1, 1)
end

-- Adds the edge (ZIndex `z`) and the colour layer (`z` + 2) to `parent`; the dragon's picture
-- belongs in between. `edge` is how far the edge stands out, on both axes. Returns the layers:
-- they show the same frame as the dragon, so whoever moves its ImageRectOffset moves theirs.
-- `moves`: the shine runs over the dragon (one tween; off for small cards).
-- `dark`: a Shadow dragon, which gets the clearer layer.
function MergeLook.layers(parent: Instance, flashImage: string, tier: number, edge: UDim, z: number, moves: boolean, dark: boolean): { ImageLabel }
	local style = STYLES[tier]
	local layers: { ImageLabel } = {}
	if not style or flashImage == "" then
		return layers
	end
	local function layer(name: string, zIndex: number): ImageLabel
		local image = Instance.new("ImageLabel")
		image.Name = name
		image.BackgroundTransparency = 1
		image.BorderSizePixel = 0
		image.Image = flashImage
		image.Size = UDim2.fromScale(1, 1)
		image.ZIndex = zIndex
		image.Parent = parent
		table.insert(layers, image)
		return image
	end
	for _, side in EDGES do
		local image = layer("MergeEdge", z)
		image.ImageColor3 = style.edge
		image.Position = UDim2.new(side.X * edge.Scale, side.X * edge.Offset, side.Y * edge.Scale, side.Y * edge.Offset)
		if tier == RAINBOW then
			gradient(image, style, false, dark)
		end
	end
	local top = layer("MergeColor", z + 2)
	local shine = gradient(top, style, true, dark)
	if style.shine then
		shine.Offset = Vector2.new(-1, 0) -- out of the picture, unless it runs over the dragon
	end
	if moves and not GuiService.ReducedMotionEnabled then
		local tween: Tween
		if tier == RAINBOW then
			shine.Offset = Vector2.new(-0.3, 0)
			tween = TweenService:Create(shine, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Offset = Vector2.new(0.3, 0) })
		else
			tween = TweenService:Create(shine, TweenInfo.new(SHINE_SECONDS, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1, false, SHINE_PAUSE), { Offset = Vector2.new(1, 0) })
		end
		tween:Play()
		top.Destroying:Once(function()
			tween:Cancel()
		end)
	end
	return layers
end

-- Dresses a battle sprite made by PixelSprites.buildImage. Its Body keeps its place and its
-- movements, but the picture is drawn by a child of it, between the edge and the colour.
-- Returns every layer that has to follow the Body's frame.
function MergeLook.wear(body: ImageLabel, sheet: any, tier: number, dark: boolean): { ImageLabel }
	if not STYLES[tier] or type(sheet.flash) ~= "string" then
		return {}
	end
	local layers = MergeLook.layers(body, sheet.flash, tier, UDim.new(2 / sheet.size, 0), 1, true, dark)
	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.BackgroundTransparency = 1
	picture.Image = body.Image
	picture.ImageColor3 = MergeLook.bodyColor(tier)
	picture.Size = UDim2.fromScale(1, 1)
	picture.ZIndex = 2
	picture.Parent = body
	table.insert(layers, picture)
	for _, layer in layers do
		layer.ImageRectOffset = body.ImageRectOffset
		layer.ImageRectSize = body.ImageRectSize
		layer.ResampleMode = body.ResampleMode
	end
	body.ImageTransparency = 1
	local flash = body:FindFirstChild("Flash") :: ImageLabel?
	if flash then
		flash.ZIndex = 4
	end
	return layers
end

return MergeLook
