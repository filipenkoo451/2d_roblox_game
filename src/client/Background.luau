--!strict
-- The scrolling world behind the fight: a far layer (sky and distance), clouds or
-- fish, a near layer (buildings and ground) and small things in the air (petals,
-- snow, embers). A curtain covers the trip to another world.
-- Which world looks how is set in Shared/Config/Worlds and Shared/Config/Ambient.
--
--   Background.setWorld(3)       travel to a world
--   Background.setMarching(true) scroll, between waves
--   Background.setAmbient(false) the low setting: no small things, clouds, flashes or curtain

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Ambient = require(Config:WaitForChild("Ambient"))
local Worlds = require(Config:WaitForChild("Worlds"))

local Background = {}

local MARCH_SPEED = 0.35 -- screen heights per second for the ground
local OVERSCAN = 0.03 -- extra picture on each side, so screen shake never shows an edge
local FADE_TIME = 0.35 -- the low setting fades to black instead of drawing the curtain
local JOIN_TIME = 5 -- seconds after joining in which the saved world just appears, without a trip
local FLASH_EVERY = { 5, 11 } -- seconds between lightning flashes, at random

type Layer = { frame: Frame, tiles: { ImageLabel }, speed: number }
type Mote = {
	label: ImageLabel,
	kind: Ambient.Motes,
	sprite: Ambient.Sprite,
	x: number, -- screen widths
	y: number, -- screen heights
	phase: number,
	pace: number, -- each one is a little faster or slower
	scale: number,
	frame: number,
}
type Drifter = { label: ImageLabel, kind: Ambient.Drifter, sprite: Ambient.Sprite, x: number, frame: number }

local root: Frame
local ground: Frame
local cover: Frame
local far: Layer
local near: Layer
local moteFrame: Frame
local drifterFrame: Frame
local curtain: Frame
local motes: { Mote } = {}
local drifters: { Drifter } = {}
local spare: { ImageLabel } = {} -- labels waiting to be used again
local current = 1 -- the world on screen
local wanted = 1 -- the world asked for, different only while travelling
local travelling = false
local ambientOn = true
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

local function takeLabel(parent: Frame): ImageLabel
	local label = table.remove(spare) or Instance.new("ImageLabel")
	label.BorderSizePixel = 0
	label.ResampleMode = Enum.ResamplerMode.Pixelated
	label.Visible = true
	label.Parent = parent
	return label
end

local function putBack(label: ImageLabel)
	label.Visible = false
	table.insert(spare, label)
end

local function showSprite(label: ImageLabel, sprite: Ambient.Sprite, color: Color3, alpha: number)
	label.Image = Ambient.SHEET
	label.ImageColor3 = color
	label.ImageTransparency = 1 - alpha
	label.ImageRectOffset = sprite.frames[1]
	label.ImageRectSize = sprite.size
	-- Until the sheet is uploaded, a plain pixel stands in for the sprite.
	label.BackgroundColor3 = color
	label.BackgroundTransparency = if Ambient.SHEET == "" then 1 - alpha else 1
end

-- Fills the air of a world. Labels are reused, so travelling creates almost nothing.
local function resetAmbient(world: Worlds.World)
	for _, mote in motes do
		putBack(mote.label)
	end
	for _, drifter in drifters do
		putBack(drifter.label)
	end
	table.clear(motes)
	table.clear(drifters)
	local ambient = Ambient.Worlds[world.key]
	if not ambientOn or not ambient then
		return
	end
	for _, kind in ambient.motes do
		for i = 1, kind.count do
			local sprite = Ambient.Sprites[kind.sprites[(i - 1) % #kind.sprites + 1]]
			local label = takeLabel(moteFrame)
			showSprite(label, sprite, kind.colors[(i - 1) % #kind.colors + 1], kind.alpha or 1)
			table.insert(motes, {
				label = label,
				kind = kind,
				sprite = sprite,
				x = math.random(),
				y = math.random(),
				phase = math.random() * math.pi * 2,
				pace = 0.7 + math.random() * 0.6,
				scale = if i % Ambient.CLOSE_EVERY == 0 then Ambient.CLOSE_SCALE else 1,
				frame = 1,
			})
		end
	end
	if Ambient.SHEET == "" then
		return
	end
	for i, kind in ambient.drifters do
		local sprite = Ambient.Sprites[kind.sprite]
		local label = takeLabel(drifterFrame)
		showSprite(label, sprite, kind.color, kind.alpha)
		-- Spread out, so the sky never starts empty.
		local x = (i - 0.5 + (math.random() - 0.5) * 0.5) / #ambient.drifters
		table.insert(drifters, { label = label, kind = kind, sprite = sprite, x = x, frame = 1 })
	end
end

local function animate(label: ImageLabel, sprite: Ambient.Sprite, shown: number, fps: number?, phase: number): number
	if not fps or #sprite.frames == 1 then
		return shown
	end
	local frame = math.floor(clock * fps + phase) % #sprite.frames + 1
	if frame ~= shown then
		label.ImageRectOffset = sprite.frames[frame]
	end
	return frame
end

local function stepAmbient(world: Worlds.World, dt: number, screen: Vector2, marched: number)
	local pixel = math.max(1, math.round(screen.Y / Worlds.LAYER_SIZE.Y)) -- one art pixel
	local wide = screen.X / screen.Y -- the screen's width, in screen heights
	for _, mote in motes do
		local kind = mote.kind
		local size = (if Ambient.SHEET == "" then Vector2.one else mote.sprite.size) * pixel * mote.scale
		-- The picture's own size is added to the trip, so nothing pops in or out at an edge.
		local spanX = wide + size.X / screen.Y + kind.sway * 2
		local spanY = 1 + size.Y / screen.Y
		mote.y = (mote.y - kind.rise * mote.pace * dt / spanY) % 1
		mote.x = (mote.x + (kind.drift * mote.pace * dt - marched * 0.6) / spanX) % 1
		local sway = math.sin(clock * 1.5 * mote.pace + mote.phase) * kind.sway
		-- Whole art pixels: it fits the art, and a slow mote costs nothing on most frames.
		mote.label.Size = UDim2.fromOffset(size.X, size.Y)
		mote.label.Position = UDim2.fromOffset(
			math.floor(((mote.x * spanX + sway + kind.sway) * screen.Y - size.X) / pixel) * pixel,
			math.floor((mote.y * spanY * screen.Y - size.Y) / pixel) * pixel
		)
		mote.frame = animate(mote.label, mote.sprite, mote.frame, kind.fps, mote.phase)
		if kind.twinkle then
			-- In tenths, so it only changes a few times a second.
			local glow = 0.55 + 0.45 * math.sin(clock * 2 * mote.pace + mote.phase)
			local see = math.round((1 - glow * (kind.alpha or 1)) * 10) / 10
			if Ambient.SHEET == "" then
				mote.label.BackgroundTransparency = see
			else
				mote.label.ImageTransparency = see
			end
		end
	end
	for i, drifter in drifters do
		local kind = drifter.kind
		local size = drifter.sprite.size * pixel * (kind.scale or 1)
		local span = wide + size.X / screen.Y
		drifter.x = (drifter.x + (kind.drift * dt - marched * world.farSpeed * 1.5) / span) % 1
		local bob = math.sin(clock * 1.2 + i * 2) * (kind.bob or 0)
		drifter.label.Size = UDim2.fromOffset(size.X, size.Y)
		drifter.label.Position = UDim2.fromOffset(
			math.floor(drifter.x * span * screen.Y - size.X),
			math.floor((kind.y + bob) * screen.Y - size.Y / 2)
		)
		drifter.frame = animate(drifter.label, drifter.sprite, drifter.frame, kind.fps, i)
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
	resetAmbient(world)
	local ambient = Ambient.Worlds[world.key]
	nextFlash = if ambientOn and ambient and ambient.lightning then clock + FLASH_EVERY[1] else math.huge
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
	drifterFrame = fill(root, 3)
	near = newLayer(4)
	moteFrame = fill(root, 5)
	cover = fill(root, 6)
	curtain = fill(root, 7)
	-- Players who asked their device for less motion start with the low setting.
	ambientOn = not GuiService.ReducedMotionEnabled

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
		stepAmbient(world, dt, screen, marched)
		if clock >= nextFlash then
			nextFlash = clock + FLASH_EVERY[1] + math.random() * (FLASH_EVERY[2] - FLASH_EVERY[1])
			flashLightning()
		end
	end)
end

-- Columns in the new world's colours rise over the old one, then carry on upwards.
local function moveCurtain(world: Worlds.World, from: number, to: number)
	local style = Ambient.Curtain
	for i = 1, style.columns do
		local name = "Column" .. i
		local column = curtain:FindFirstChild(name) :: Frame?
		if not column then
			local new = Instance.new("Frame")
			new.Name = name
			new.BorderSizePixel = 0
			-- A little wider than its share, so no line shows between two columns.
			new.Size = UDim2.new(1 / style.columns, 2, 1.02, 0)
			new.Parent = curtain
			column = new
		end
		local bar = column :: Frame
		bar.BackgroundColor3 = world.accent:Lerp(Color3.new(0, 0, 0), if i % 2 == 0 then 0.45 else 0.55)
		bar.Position = UDim2.fromScale((i - 1) / style.columns, from)
		local ease = if to == 0 then Enum.EasingDirection.Out else Enum.EasingDirection.In
		TweenService:Create(bar, TweenInfo.new(style.slide, Enum.EasingStyle.Quad, ease, 0, false, (i - 1) * style.stagger), {
			Position = UDim2.fromScale((i - 1) / style.columns, to),
		}):Play()
	end
	task.wait(style.slide + style.columns * style.stagger)
end

local function fadeCover(transparency: number)
	TweenService:Create(cover, TweenInfo.new(FADE_TIME), { BackgroundTransparency = transparency }):Play()
	task.wait(FADE_TIME)
end

-- One trip at a time. Asked for another world on the way, it goes there next.
local function travel()
	travelling = true
	while current ~= wanted do
		nextFlash = math.huge -- lightning uses the same cover frame as the fade
		local lively = ambientOn
		if lively then
			curtain.Visible = true
			moveCurtain(Worlds.get(wanted), 1.02, 0)
		else
			cover.BackgroundColor3 = Color3.new(0, 0, 0)
			fadeCover(0)
		end
		show(wanted)
		if lively then
			task.wait(Ambient.Curtain.hold)
			moveCurtain(Worlds.get(current), 0, -1.04)
			curtain.Visible = false
		else
			fadeCover(1)
		end
	end
	travelling = false
end

-- Travels to another world. Does nothing if it's already showing or on its way there.
function Background.setWorld(id: number)
	id = math.clamp(id, 1, Worlds.COUNT)
	if id == wanted then
		return
	end
	wanted = id
	preload(id)
	preload(id + 1)
	if travelling then
		return -- the trip under way goes on to this world
	end
	if clock < JOIN_TIME then
		show(id)
	else
		task.spawn(travel)
	end
end

-- true: everything moves. false is the low setting for weak phones, and for players who
-- want less motion: still pictures, and a plain fade when travelling.
function Background.setAmbient(on: boolean)
	if on == ambientOn then
		return
	end
	ambientOn = on
	show(current)
end

function Background.getAmbient(): boolean
	return ambientOn
end

-- The squad "marches" between waves: the world scrolls past.
function Background.setMarching(on: boolean)
	marching = on
end

return Background
