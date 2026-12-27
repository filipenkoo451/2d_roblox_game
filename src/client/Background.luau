--!strict
-- The scrolling world behind the fight: a far layer (sky and distance), clouds or
-- fish, a near layer (buildings and ground) and small things in the air (petals,
-- snow, embers). A curtain covers the trip to another world or arena.
-- How each place looks is set in Shared/Config: Worlds, Arenas, Ambient and Winter.
--
--   Background.setWorld(3)       travel to a world
--   Background.setArena("BossRush") fight in an arena; nil goes back to the world
--   Background.setMarching(true) scroll, between waves
--   Background.setWinter(true)   snow, lights and fir trees everywhere
--   Background.setAmbient(false) the low setting: no small things, clouds, flashes or curtain

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Ambient = require(Config:WaitForChild("Ambient"))
local Arenas = require(Config:WaitForChild("Arenas"))
local Depth = require(Config:WaitForChild("Depth"))
local Winter = require(Config:WaitForChild("Winter"))
local Worlds = require(Config:WaitForChild("Worlds"))

local Background = {}

local MARCH_SPEED = 0.35 -- screen heights per second for the ground
local OVERSCAN = 0.03 -- extra picture on each side, so screen shake never shows an edge
local FADE_TIME = 0.35 -- the low setting fades to black instead of drawing the curtain
local JOIN_TIME = 5 -- seconds after joining in which the saved world just appears, without a trip
local WHITE = Color3.new(1, 1, 1)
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
local snow: Layer -- the winter picture, over the near layer
local haze: Frame -- softens the scenery behind the fighters (Config/Depth)
local moteFrame: Frame
local drifterFrame: Frame
local curtain: Frame
local motes: { Mote } = {}
local drifters: { Drifter } = {}
local lights: { [ImageLabel]: { ImageLabel } } = {} -- glowing bulbs, by the tile of the snow layer they hang on
local spare: { ImageLabel } = {} -- labels waiting to be used again
local worldId = 1 -- the world the player is in, also while an arena is on screen
local current: Arenas.Look = Worlds.get(1) -- the place on screen
local wanted: Arenas.Look = current -- the place asked for, different only while travelling
local secret = false -- a secret boss darkens the place
local dark = 0 -- how dark it is now, from 0 to 1
local travelling = false
local ambientOn = true
local winter = false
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

local function multiply(a: Color3, b: Color3): Color3
	return Color3.new(a.R * b.R, a.G * b.G, a.B * b.B)
end

-- Lays enough copies of the picture side by side to cover the screen. Tile sizes
-- and positions are whole screen pixels, so no gap shows between them.
local function placeLayer(layer: Layer, image: string, screen: Vector2, tint: Color3)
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
		tile.Visible = i <= needed and image ~= ""
		tile.Image = image
		tile.ImageColor3 = tint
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

local function ambientOf(place: Arenas.Look): Ambient.World?
	return Ambient.Worlds[if secret then Arenas.Secret.key else place.key]
end

-- Fills the air of the place on screen. Labels are reused, so travelling creates almost nothing.
local function resetAmbient()
	for _, mote in motes do
		putBack(mote.label)
	end
	for _, drifter in drifters do
		putBack(drifter.label)
	end
	table.clear(motes)
	table.clear(drifters)
	local ambient = ambientOf(current)
	if not ambientOn or not ambient then
		return
	end
	local kinds: { Ambient.Motes } = if winter and Winter.CLEAR_AIR[current.key] and not secret then {} else table.clone(ambient.motes)
	if winter and not Winter.OWN_SNOW[current.key] then
		table.move(Winter.Snow, 1, #Winter.Snow, #kinds + 1, kinds)
	end
	for _, kind in kinds do
		for i = 1, kind.count do
			local sprite = Ambient.Sprites[kind.sprites[(i - 1) % #kind.sprites + 1]]
			local label = takeLabel(if kind.distant then drifterFrame else moteFrame)
			showSprite(label, sprite, kind.colors[(i - 1) % #kind.colors + 1], kind.alpha or 1)
			table.insert(motes, {
				label = label,
				kind = kind,
				sprite = sprite,
				x = math.random(),
				y = math.random(),
				phase = math.random() * math.pi * 2,
				pace = 0.7 + math.random() * 0.6,
				scale = if i % Ambient.CLOSE_EVERY == 0 and not kind.distant then Ambient.CLOSE_SCALE else 1,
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

local function stepAmbient(dt: number, screen: Vector2, marched: number)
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
		drifter.x = (drifter.x + (kind.drift * dt - marched * current.farSpeed * 1.5) / span) % 1
		local bob = math.sin(clock * 1.2 + i * 2) * (kind.bob or 0)
		drifter.label.Size = UDim2.fromOffset(size.X, size.Y)
		drifter.label.Position = UDim2.fromOffset(
			math.floor(drifter.x * span * screen.Y - size.X),
			math.floor((kind.y + bob) * screen.Y - size.Y / 2)
		)
		drifter.frame = animate(drifter.label, drifter.sprite, drifter.frame, kind.fps, i)
	end
end

-- Hangs the glowing bulbs of the place on screen on every tile of the winter picture.
local function resetLights()
	for _, bulbs in lights do
		for _, bulb in bulbs do
			bulb:Destroy()
		end
	end
	table.clear(lights)
end

local function stepLights()
	local place = Winter.Places[current.key]
	if not winter or not ambientOn or not place or place.picture == "" then
		return
	end
	local sprite = Ambient.Sprites.EmberGlow
	for _, tile in snow.tiles do
		if not tile.Visible then
			continue
		end
		local bulbs: { ImageLabel } = lights[tile] or {}
		if not lights[tile] then
			for _, spot in place.lights do
				local bulb = Instance.new("ImageLabel")
				bulb.AnchorPoint = Vector2.new(0.5, 0.5)
				bulb.BorderSizePixel = 0
				bulb.ResampleMode = Enum.ResamplerMode.Pixelated
				bulb.Position = UDim2.fromScale(spot.X / Worlds.LAYER_SIZE.X, spot.Y / Worlds.LAYER_SIZE.Y)
				bulb.Size = UDim2.fromScale(sprite.size.X / Worlds.LAYER_SIZE.X, sprite.size.Y / Worlds.LAYER_SIZE.Y)
				showSprite(bulb, sprite, Winter.LIGHT_COLOR, 1)
				bulb.Parent = tile
				table.insert(bulbs, bulb)
			end
			lights[tile] = bulbs
		end
		for i, bulb in bulbs do
			-- In fifths, so a bulb only changes a few times a second.
			bulb.ImageTransparency = math.round((0.5 + 0.5 * math.sin(clock * 2 + i * 2.4)) * 5) / 5
		end
	end
end

local function flashLightning()
	cover.BackgroundColor3 = Color3.fromRGB(225, 235, 255)
	cover.BackgroundTransparency = 0.55
	TweenService:Create(cover, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
end

local function show(place: Arenas.Look)
	current = place
	root.BackgroundColor3 = place.sky
	ground.BackgroundColor3 = place.ground
	far.speed = place.farSpeed
	local air = Depth.Haze[place.key]
	haze.Visible = air ~= nil
	if air then
		haze.BackgroundColor3 = air.color
		local points = {}
		for i, point in Depth.HAZE_SHAPE do
			points[i] = NumberSequenceKeypoint.new(point[1], 1 - point[2] * air.strength)
		end
		(haze:FindFirstChildOfClass("UIGradient") :: UIGradient).Transparency = NumberSequence.new(points)
	end
	resetAmbient()
	resetLights()
	local ambient = ambientOf(place)
	nextFlash = if ambientOn and ambient and ambient.lightning then clock + FLASH_EVERY[1] else math.huge
end

local function preload(place: Arenas.Look)
	local images: { any } = {}
	local winterPlace = Winter.Places[place.key]
	for _, image in { place.far, place.near, if winter and winterPlace then winterPlace.picture else "" } do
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
	snow = newLayer(5)
	haze = fill(root, 6)
	haze.BackgroundTransparency = 0
	local shape = Instance.new("UIGradient")
	shape.Rotation = 90 -- from the top of the screen down
	shape.Parent = haze
	moteFrame = fill(root, 7)
	cover = fill(root, 8)
	curtain = fill(root, 9)
	-- Players who asked their device for less motion start with the low setting.
	ambientOn = not GuiService.ReducedMotionEnabled

	show(Worlds.get(1))
	preload(Worlds.get(1))
	preload(Worlds.get(2))

	RunService.RenderStepped:Connect(function(dt: number)
		local screen = root.AbsoluteSize
		if screen.X < 1 or screen.Y < 1 then
			return
		end
		local target = if marching then MARCH_SPEED else 0
		speed += (target - speed) * math.min(1, dt * 4)
		local marched = dt * speed
		scroll += marched
		clock += dt
		local step = dt / Arenas.Secret.fade
		dark = math.clamp(dark + (if secret then step else -step), 0, 1)
		local farTint = WHITE:Lerp(Arenas.Secret.far, dark)
		local nearDark = dark * (Arenas.Secret.nearShare[current.key] or 1)
		local nearTint = (current.nearTint or WHITE):Lerp(Arenas.Secret.near, nearDark)
		local winterPlace = if winter then Winter.Places[current.key] else nil
		placeLayer(far, current.far, screen, if winter then multiply(farTint, Winter.FAR_TINT) else farTint)
		placeLayer(near, current.near, screen, if winter then multiply(nearTint, Winter.NEAR_TINT) else nearTint)
		placeLayer(snow, if winterPlace then winterPlace.picture else "", screen, nearTint)
		haze.BackgroundTransparency = dark -- a secret boss brings its own darkness
		stepLights()
		stepAmbient(dt, screen, marched)
		if clock >= nextFlash then
			nextFlash = clock + FLASH_EVERY[1] + math.random() * (FLASH_EVERY[2] - FLASH_EVERY[1])
			flashLightning()
		end
	end)
end

-- Columns in the new place's colours rise over the old one, then carry on upwards.
local function moveCurtain(place: Arenas.Look, from: number, to: number)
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
		bar.BackgroundColor3 = place.accent:Lerp(Color3.new(0, 0, 0), if i % 2 == 0 then 0.45 else 0.55)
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

-- One trip at a time. Asked for another place on the way, it goes there next.
local function travel()
	travelling = true
	while current ~= wanted do
		nextFlash = math.huge -- lightning uses the same cover frame as the fade
		local lively = ambientOn
		if lively then
			curtain.Visible = true
			moveCurtain(wanted, 1.02, 0)
		else
			cover.BackgroundColor3 = Color3.new(0, 0, 0)
			fadeCover(0)
		end
		show(wanted)
		if lively then
			task.wait(Ambient.Curtain.hold)
			moveCurtain(current, 0, -1.04)
			curtain.Visible = false
		else
			fadeCover(1)
		end
	end
	travelling = false
end

local function goTo(place: Arenas.Look)
	if place == wanted then
		return
	end
	wanted = place
	preload(place)
	if travelling then
		return -- the trip under way goes on to this place
	end
	if clock < JOIN_TIME then
		show(place)
	else
		task.spawn(travel)
	end
end

-- The arena on screen, or nil while it is the world.
local arena: Arenas.Look? = nil

-- Travels to another world. Does nothing if it's already showing or on its way there.
-- During an arena fight it only remembers the world to go back to.
function Background.setWorld(id: number)
	id = math.clamp(id, 1, Worlds.COUNT)
	if id == worldId then
		return
	end
	worldId = id
	if id < Worlds.COUNT then
		preload(Worlds.get(id + 1))
	end
	if not arena then
		goTo(Worlds.get(id))
	end
end

-- Where the fight is: "WorldBoss" or "BossRush" for an arena, "Secret" to darken the
-- world, nil for the ordinary world. Safe to call on every wave.
-- Arenas.forFight(bossTier, mode) picks the name.
function Background.setArena(name: string?)
	local place = if name == "WorldBoss" then Arenas.WorldBoss elseif name == "BossRush" then Arenas.BossRush else nil
	arena = if place and place.far ~= "" and place.near ~= "" then place else nil
	if secret ~= (name == "Secret") then
		secret = not secret
		show(current)
	end
	goTo(arena or Worlds.get(worldId))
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

-- The Christmas look, for as long as the winter event runs. Safe to call at any time. On the
-- low setting the picture and the tint stay, and nothing falls or glows.
function Background.setWinter(on: boolean)
	if on == winter then
		return
	end
	winter = on
	if root then
		show(current)
		preload(current)
	end
end

-- The squad "marches" between waves: the world scrolls past.
function Background.setMarching(on: boolean)
	marching = on
end

return Background
