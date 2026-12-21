--!strict
-- The scrolling world behind the fight: a far layer (sky and distance), a near
-- layer (buildings and ground) and a few drifting pixels (snow, embers, bubbles).
-- Which world looks how is set in Shared/Config/Worlds.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Worlds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Worlds"))

local Background = {}

local MARCH_SPEED = 0.35 -- screen heights per second for the ground
local OVERSCAN = 0.03 -- extra picture on each side, so screen shake never shows an edge
local FADE_TIME = 0.35
local FLASH_EVERY = { 5, 11 } -- seconds between lightning flashes, at random

type Layer = { frame: Frame, tiles: { ImageLabel }, speed: number }
type Mote = { frame: Frame, x: number, y: number, phase: number, pace: number }

local root: Frame
local ground: Frame
local cover: Frame
local far: Layer
local near: Layer
local moteFolder: Frame
local motes: { Mote } = {}
local current = 1 -- the world on screen
local wanted = 1 -- the world asked for, different only during a fade
local marching = false
local speed = 0
local scroll = 0
local clock = 0
local nextFlash = math.huge

local function fill(parent: Instance, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	frame.Parent = parent
	return frame
end

local function newLayer(zIndex: number): Layer
	return { frame = fill(root, zIndex), tiles = {}, speed = 1 }
end

-- Lays enough copies of the picture side by side to cover the screen. Tile sizes
-- and positions are whole screen pixels, so no gap shows between them.
local function placeLayer(layer: Layer, image: string, screen: Vector2)
	local width = math.max(1, math.round(screen.Y * Worlds.LAYER_SIZE.X / Worlds.LAYER_SIZE.Y))
	local offset = math.floor(scroll * layer.speed * screen.Y) % width
	local needed = if image == "" then 0 else math.ceil(screen.X / width) + 1
	while #layer.tiles < needed do
		local tile = Instance.new("ImageLabel")
		tile.BackgroundTransparency = 1
		tile.BorderSizePixel = 0
		tile.ResampleMode = Enum.ResamplerMode.Pixelated
		tile.Parent = layer.frame
		table.insert(layer.tiles, tile)
	end
	for i, tile in layer.tiles do
		tile.Visible = i <= needed
		tile.Image = image
		tile.Size = UDim2.fromOffset(width, math.ceil(screen.Y))
		tile.Position = UDim2.fromOffset((i - 1) * width - offset, 0)
	end
end

local function resetMotes(world: Worlds.World)
	for _, mote in motes do
		mote.frame:Destroy()
	end
	table.clear(motes)
	local ambient = world.ambient
	for i = 1, ambient.count do
		local frame = Instance.new("Frame")
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = ambient.colors[(i - 1) % #ambient.colors + 1]
		frame.Parent = moteFolder
		table.insert(motes, {
			frame = frame,
			x = math.random(),
			y = math.random(),
			phase = math.random() * math.pi * 2,
			pace = 0.7 + math.random() * 0.6,
		})
	end
end

local function stepMotes(world: Worlds.World, dt: number, screen: Vector2, marched: number)
	local ambient = world.ambient
	local pixel = math.max(1, math.round(screen.Y / Worlds.LAYER_SIZE.Y)) * ambient.size
	local wide = screen.X / screen.Y -- the screen's width, in screen heights
	for _, mote in motes do
		mote.y = (mote.y - ambient.rise * mote.pace * dt) % 1
		mote.x = (mote.x + (ambient.drift * mote.pace * dt - marched * 0.6) / wide) % 1
		local sway = math.sin(clock * 1.5 * mote.pace + mote.phase) * ambient.sway
		mote.frame.Size = UDim2.fromOffset(pixel, pixel)
		mote.frame.Position = UDim2.fromOffset(
			math.floor((mote.x * wide + sway) * screen.Y),
			math.floor(mote.y * screen.Y)
		)
		mote.frame.BackgroundTransparency = if ambient.twinkle
			then 0.5 + 0.5 * math.sin(clock * 2 * mote.pace + mote.phase)
			else 0.15
	end
end

local function flashLightning()
	cover.BackgroundColor3 = Color3.fromRGB(225, 235, 255)
	cover.BackgroundTransparency = 0.55
	TweenService:Create(cover, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
end

local function show(id: number)
	current = id
	local world = Worlds.get(id)
	root.BackgroundColor3 = world.sky
	ground.BackgroundColor3 = world.ground
	far.speed = world.farSpeed
	resetMotes(world)
	nextFlash = if world.lightning then clock + FLASH_EVERY[1] else math.huge
end

local function preload(id: number)
	if id > Worlds.COUNT then
		return
	end
	local images: { any } = {}
	for _, image in { Worlds.get(id).far, Worlds.get(id).near } do
		if image ~= "" then
			local label = Instance.new("ImageLabel")
			label.Image = image
			table.insert(images, label)
		end
	end
	task.spawn(function()
		ContentProvider:PreloadAsync(images)
	end)
end

-- Builds the background inside `parent` (a full-screen Frame) and shows world 1.
function Background.create(parent: GuiObject)
	root = fill(parent, 1)
	root.Position = UDim2.fromScale(-OVERSCAN, -OVERSCAN)
	root.Size = UDim2.fromScale(1 + OVERSCAN * 2, 1 + OVERSCAN * 2)
	root.BackgroundTransparency = 0
	root.ClipsDescendants = true

	ground = fill(root, 1)
	ground.BackgroundTransparency = 0
	ground.Position = UDim2.fromScale(0, Worlds.GROUND_LINE)
	ground.Size = UDim2.fromScale(1, 1 - Worlds.GROUND_LINE)

	far = newLayer(2)
	near = newLayer(3)
	moteFolder = fill(root, 4)
	cover = fill(root, 5)

	show(1)
	preload(1)
	preload(2)

	RunService.RenderStepped:Connect(function(dt)
		local screen = root.AbsoluteSize
		if screen.X < 1 or screen.Y < 1 then
			return
		end
		local world = Worlds.get(current)
		local target = if marching then MARCH_SPEED else 0
		speed += (target - speed) * math.min(1, dt * 4)
		local marched = dt * speed
		scroll += marched
		clock += dt
		placeLayer(far, world.far, screen)
		placeLayer(near, world.near, screen)
		stepMotes(world, dt, screen, marched)
		if clock >= nextFlash then
			nextFlash = clock + FLASH_EVERY[1] + math.random() * (FLASH_EVERY[2] - FLASH_EVERY[1])
			flashLightning()
		end
	end)
end

-- Switches to another world behind a short fade. Does nothing if it's already showing.
function Background.setWorld(id: number)
	if id == wanted then
		return
	end
	wanted = id
	nextFlash = math.huge -- lightning uses the same cover frame
	preload(id)
	preload(id + 1)
	task.spawn(function()
		cover.BackgroundColor3 = Color3.new(0, 0, 0)
		local out = TweenService:Create(cover, TweenInfo.new(FADE_TIME), { BackgroundTransparency = 0 })
		out:Play()
		out.Completed:Wait()
		if wanted ~= id then
			return -- a newer call took over
		end
		show(id)
		TweenService:Create(cover, TweenInfo.new(FADE_TIME), { BackgroundTransparency = 1 }):Play()
	end)
end

-- The squad "marches" between waves: the world scrolls past.
function Background.setMarching(on: boolean)
	marching = on
end

return Background
