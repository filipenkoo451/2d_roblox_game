--!strict
-- Puts the fighters into the world: a pixel shadow on the ground under each one and a thin
-- dark edge around it. Everything is drawn in code from pictures the game already has.
-- Numbers: Shared/Config/Depth. Where the feet are: Shared/SpriteFeet.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Depth = require(Shared:WaitForChild("Config"):WaitForChild("Depth"))
local SpriteFeet = require(Shared:WaitForChild("SpriteFeet"))

local Grounding = {}

-- An oval in steps, like the art: { top row, rows, width share }.
local ROWS = 5
local OUTSIDE = { { 0, 0.52 }, { 1, 0.84 }, { 2, 1 }, { 3, 0.84 }, { 4, 0.52 } }
local CORE = { { 1, 0.5 }, { 2, 0.7 }, { 3, 0.5 } }
local FLATNESS = 0.14 -- height of the oval as a share of its width
local ART_HEIGHT = 270 -- the worlds are drawn 270 pixels high; a shadow row is whole art pixels
local DEFAULT_FEET = Vector2.new(0.5, 0.55)
local EDGES = { Vector2.new(-1, 0), Vector2.new(1, 0), Vector2.new(0, -1), Vector2.new(0, 1) }

local function bars(parent: Frame, rows: { { number } }, clear: number)
	for _, row in rows do
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = Depth.SHADOW_COLOR
		bar.BackgroundTransparency = clear
		bar.AnchorPoint = Vector2.new(0.5, 0)
		bar.Position = UDim2.fromScale(0.5, row[1] / ROWS)
		bar.Size = UDim2.fromScale(row[2], 1 / ROWS)
		bar.Parent = parent
	end
end

function Grounding.shadow(stage: GuiObject, flying: boolean, zIndex: number): Frame
	local shadow = Instance.new("Frame")
	shadow.Name = "Shadow"
	shadow.BackgroundTransparency = 1
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.ZIndex = zIndex
	bars(shadow, OUTSIDE, if flying then Depth.FLY_CLEAR else Depth.SHADOW_CLEAR)
	bars(shadow, CORE, if flying then Depth.FLY_CORE_CLEAR else Depth.SHADOW_CORE_CLEAR)
	shadow.Parent = stage
	return shadow
end

-- Lays the shadow of creature `name` on the ground. `x` and `ground` are screen shares,
-- `frame` is the height of its (square) picture in points.
function Grounding.place(shadow: Frame, stage: GuiObject, name: string, x: number, ground: number, frame: number, flying: boolean)
	local screenH = stage.AbsoluteSize.Y
	local feet = SpriteFeet[name] or DEFAULT_FEET
	local width = frame * (if flying then Depth.FLY_WIDTH else feet.Y * Depth.SHADOW_WIDTH)
	local pixel = math.max(1, math.round(screenH / ART_HEIGHT))
	local row = math.max(1, math.round(width * FLATNESS / ROWS / pixel)) * pixel
	shadow.Size = UDim2.fromOffset(math.round(width), row * ROWS)
	shadow.Position = UDim2.new(x, if flying then 0 else math.round((feet.X - 0.5) * frame), ground - Depth.SHADOW_RISE, 0)
end

-- A shadow that stays under a creature that walks, for as long as `sprite` exists.
function Grounding.follow(stage: GuiObject, sprite: GuiObject, name: string, ground: number, flying: boolean, zIndex: number)
	local shadow = Grounding.shadow(stage, flying, zIndex)
	local function update()
		-- Follows the size too: a beaten enemy shrinks away, and so does its shadow.
		local height = sprite.AbsoluteSize.Y
		shadow.Visible = height >= 1
		Grounding.place(shadow, stage, name, sprite.Position.X.Scale, ground, height, flying)
	end
	sprite:GetPropertyChangedSignal("Position"):Connect(update)
	sprite:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	sprite.Destroying:Once(function()
		shadow:Destroy()
	end)
	update()
end

-- A thin dark edge around a sprite from PixelSprites.buildImage, drawn with its flash
-- picture. As in MergeLook.wear, Body keeps its movements and a child draws the picture on
-- top of the edge. The layers follow the Body's frame by themselves. Not for merged dragons:
-- they wear the edge of their tier.
function Grounding.edge(body: ImageLabel)
	local flash = body:FindFirstChild("Flash") :: ImageLabel?
	local layers: { ImageLabel } = {}
	if not flash then
		return
	end
	-- An enemy's flash can sit elsewhere in the same sheet, so each layer keeps its distance.
	local start = body.ImageRectOffset
	local function layer(name: string, from: ImageLabel, zIndex: number): ImageLabel
		local image = Instance.new("ImageLabel")
		image.Name = name
		image.BackgroundTransparency = 1
		image.BorderSizePixel = 0
		image.Image = from.Image
		image.ImageRectOffset = from.ImageRectOffset
		image.ImageRectSize = from.ImageRectSize
		image.ResampleMode = body.ResampleMode
		image.Size = UDim2.fromScale(1, 1)
		image.ZIndex = zIndex
		image.Parent = body
		table.insert(layers, image)
		return image
	end
	local pixel = 1 / body.ImageRectSize.X -- one pixel of the sprite
	for _, side in EDGES do
		local image = layer("Edge", flash, 1)
		image.ImageColor3 = Depth.EDGE_COLOR
		image.ImageTransparency = Depth.EDGE_CLEAR
		image.Position = UDim2.fromScale(side.X * pixel, side.Y * pixel)
	end
	layer("Picture", body, 2)
	body.ImageTransparency = 1
	flash.ZIndex = 4
	local starts = {}
	for i, image in layers do
		starts[i] = image.ImageRectOffset
	end
	body:GetPropertyChangedSignal("ImageRectOffset"):Connect(function()
		local moved = body.ImageRectOffset - start
		for i, image in layers do
			image.ImageRectOffset = starts[i] + moved
		end
	end)
end

return Grounding
