--!strict
-- Pixel-art parallax background: sky, clouds, mountains, hills and ground.
-- Each layer is a tile of square "pixels" (one Frame per column run) repeated
-- across the screen. Layers scroll at different speeds while the squad marches.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PixelSprites = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PixelSprites"))

local Background = {}

local COPIES = 6
local MARCH_SPEED = 0.35 -- screen heights per second for the ground layer
local CLOUD_DRIFT = 10 -- pixels per second, always on

type Layer = { strip: Frame, tile: GuiObject, factor: number, drift: boolean }
local layers: { Layer } = {}
local marching = false
local speed = 0
local scroll = 0
local drift = 0

local function newTile(cols: number, rows: number): Frame
	local tile = Instance.new("Frame")
	tile.BackgroundTransparency = 1
	tile.Size = UDim2.fromScale(1, 1)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = cols / rows
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = tile
	return tile
end

-- One vertical run of pixels in column x, from row `top` down to row `bottom`.
local function run(tile: Frame, cols: number, rows: number, x: number, top: number, bottom: number, color: Color3)
	if bottom <= top then
		return
	end
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Position = UDim2.fromScale(x / cols, top / rows)
	f.Size = UDim2.new(1 / cols, 1, (bottom - top) / rows, 1)
	f.Parent = tile
end

local function mountains(): Frame
	local cols, rows = 48, 16
	local tile = newTile(cols, rows)
	local peaks = { { x = 6, h = 14 }, { x = 19, h = 10 }, { x = 31, h = 15 }, { x = 42, h = 11 } }
	local light = Color3.fromRGB(130, 140, 200)
	local dark = Color3.fromRGB(95, 100, 165)
	local snow = Color3.fromRGB(240, 245, 255)
	for x = 0, cols - 1 do
		local best, bestX = 0, 0
		for _, p in peaks do
			for _, shift in { -cols, 0, cols } do -- wrap so tiles join seamlessly
				local px = p.x + shift
				local h = p.h - math.abs(x + 0.5 - px) * 1.2
				if h > best then
					best, bestX = h, px
				end
			end
		end
		local h = math.max(3, math.floor(best))
		local top = rows - h
		local body = if x + 0.5 > bestX then dark else light
		if h >= 10 then
			run(tile, cols, rows, x, top, top + 2, snow)
			run(tile, cols, rows, x, top + 2, rows, body)
		else
			run(tile, cols, rows, x, top, rows, body)
		end
	end
	return tile
end

local function hills(): Frame
	local cols, rows = 40, 10
	local tile = newTile(cols, rows)
	local edge = Color3.fromRGB(125, 205, 95)
	local body = Color3.fromRGB(70, 150, 75)
	for x = 0, cols - 1 do
		local t = (x + 0.5) / cols * math.pi * 2
		local h = math.floor(6 + 2 * math.sin(t) + math.sin(t * 2 + 1))
		local top = rows - h
		run(tile, cols, rows, x, top, top + 1, edge)
		run(tile, cols, rows, x, top + 1, rows, body)
	end
	return tile
end

local function ground(): Frame
	local cols, rows = 24, 8
	local tile = newTile(cols, rows)
	local tuft = Color3.fromRGB(140, 220, 95)
	local grass = Color3.fromRGB(85, 170, 65)
	local dirt = Color3.fromRGB(150, 105, 65)
	local speck = Color3.fromRGB(115, 78, 48)
	local rng = Random.new(7)
	for x = 0, cols - 1 do
		local depth = if x % 3 == 0 then 1 else 2
		run(tile, cols, rows, x, 0, 1, if x % 4 == 1 then tuft else grass)
		run(tile, cols, rows, x, 1, depth + 1, grass)
		run(tile, cols, rows, x, depth + 1, rows, dirt)
		local s = rng:NextInteger(depth + 2, rows - 1)
		run(tile, cols, rows, x, s, s + 1, speck)
	end
	return tile
end

local function clouds(): Frame
	local tile = newTile(64, 12)
	for _, spot in { { 0.08, 0.15, 0.45 }, { 0.55, 0.5, 0.35 } } do
		local cloud = PixelSprites.build("Cloud")
		cloud.Position = UDim2.fromScale(spot[1], spot[2])
		cloud.Size = UDim2.fromScale(1, spot[3])
		cloud.Parent = tile
	end
	return tile
end

local function addLayer(parent: Instance, builder: () -> Frame, y: number, height: number, factor: number, z: number, isDrift: boolean)
	local layer = Instance.new("Frame")
	layer.BackgroundTransparency = 1
	layer.Position = UDim2.fromScale(0, y)
	layer.Size = UDim2.fromScale(1, height)
	layer.ZIndex = z
	layer.Parent = parent

	local strip = Instance.new("Frame")
	strip.BackgroundTransparency = 1
	strip.Size = UDim2.fromScale(1, 1)
	strip.Parent = layer

	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = strip

	local first: Frame? = nil
	for i = 1, COPIES do
		local tile = builder()
		tile.LayoutOrder = i
		tile.Parent = strip
		first = first or tile
	end
	table.insert(layers, { strip = strip, tile = first :: Frame, factor = factor, drift = isDrift })
end

-- Builds every layer inside `parent` (a full-screen Frame). groundY is where feet stand.
function Background.create(parent: GuiObject, groundY: number)
	local sky = Instance.new("Frame")
	sky.Size = UDim2.fromScale(1, 1)
	sky.BorderSizePixel = 0
	sky.BackgroundColor3 = Color3.new(1, 1, 1)
	sky.ZIndex = 1
	sky.Parent = parent
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(80, 140, 230), Color3.fromRGB(205, 230, 255))
	gradient.Rotation = 90
	gradient.Parent = sky

	addLayer(parent, clouds, 0.07, 0.16, 0.08, 2, true)
	addLayer(parent, mountains, groundY - 0.40, 0.40, 0.2, 3, false)
	addLayer(parent, hills, groundY - 0.20, 0.22, 0.45, 4, false)
	addLayer(parent, ground, groundY, 1 - groundY, 1, 5, false)

	RunService.RenderStepped:Connect(function(dt)
		local target = if marching then MARCH_SPEED else 0
		speed += (target - speed) * math.min(1, dt * 4)
		scroll += dt * speed * parent.AbsoluteSize.Y
		drift += dt * CLOUD_DRIFT
		for _, layer in layers do
			local width = layer.tile.AbsoluteSize.X
			if width > 0 then
				local offset = scroll * layer.factor + (if layer.drift then drift else 0)
				layer.strip.Position = UDim2.new(0, -(offset % width), 0, 0)
			end
		end
	end)
end

-- The squad "marches" between waves: the world scrolls past.
function Background.setMarching(on: boolean)
	marching = on
end

return Background
