--!strict
-- Draws the 2D battle (background, the player's squad, enemies, effects) and plays
-- the events the server sends. The HUD lives in UI/Hud. Nothing here changes game state.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PixelSprites = require(Shared:WaitForChild("PixelSprites"))
local SpriteSheets = require(Shared:WaitForChild("SpriteSheets"))
local SquadLayout = require(Shared:WaitForChild("SquadLayout"))
local MergeLook = require(Shared:WaitForChild("MergeLook"))
local SpriteAnim = require(Shared:WaitForChild("SpriteAnim"))
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Dragons = require(Shared:WaitForChild("Config"):WaitForChild("Dragons"))
local Background = require(script.Parent:WaitForChild("Background"))
local Enemies = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Enemies"))
local Arenas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Arenas"))
local Grounding = require(script.Parent:WaitForChild("Grounding"))
local EffectPlayer = require(script.Parent:WaitForChild("EffectPlayer"))
local SoundPlayer = require(script.Parent:WaitForChild("SoundPlayer"))

-- Hits come many times a second: keep at most one hit sound per HIT_SOUND_GAP.
local HIT_SOUND_GAP = 0.08
local lastHitSound = 0
local function hitSound(crit: boolean?)
	local now = os.clock()
	if crit or now - lastHitSound >= HIT_SOUND_GAP then
		lastHitSound = now
		SoundPlayer.play(if crit then "Crit" else "Hit")
	end
end
local UI = script.Parent:WaitForChild("UI")
local UiKit = require(UI:WaitForChild("UiKit"))
local Hud = require(UI:WaitForChild("Hud")) :: any
local remote = ReplicatedStorage:WaitForChild("CombatEvent") :: RemoteEvent
local collectionEvent = ReplicatedStorage:WaitForChild("CollectionEvent") :: RemoteEvent

local make, label, shortNumber = UiKit.make, UiKit.label, UiKit.shortNumber
local WHITE, GOLD, RED, GREEN, ENERGY = UiKit.WHITE, UiKit.GOLD, UiKit.RED, UiKit.GREEN, UiKit.ENERGY
local SHIELD_BLUE = Color3.fromRGB(140, 200, 255)
local STRONG = Color3.fromRGB(255, 150, 60)
local WEAK = Color3.fromRGB(170, 170, 190)

local GROUND_Y = 0.70
local DRAGON_SIZE = 0.16
local FRONT_X = 0.53 -- where the first enemy stops
local ENEMY_GAP = 0.065
local PHONE_ENEMY_GAP = 0.055 -- phones: a bit closer, so the right-hand menus never cover the last enemy

-- Squad formation: see Shared/SquadLayout (posts by role, fliers above, heads kept clear).
local BODY_WIDTH = SquadLayout.BODY_WIDTH

-- Placeholder looks until each enemy's art is uploaded (SpriteSheets[sprite]).
local ROLE_LOOK = {
	Grunt = { sprite = "Slime", palette = nil, size = 0.09 },
	Swift = { sprite = "Bat", palette = nil, size = 0.07 },
	Brute = { sprite = "Slime", palette = "SlimeKing", size = 0.12 },
	Caster = { sprite = "Bat", palette = nil, size = 0.08 },
}
local TIER_SIZE = { Tutorial = 0.2, Elite = 0.2, World = 0.28, Secret = 0.28 }
local FLY_LIFT = 0.17
local SHADOW_Z = 3 -- under every fighter (enemies are at 5, the squad from 11)

-- World: background + battle stage, shaken as one on ultimates -----------------

local gui = make("ScreenGui", {
	Name = "GameGui",
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, player:WaitForChild("PlayerGui"))

local world = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1 }, gui)
Background.create(world)
-- Each world has its own backdrop (BUG-023): set it now and whenever the world changes.
local function showWorld()
	pcall(Background.setWorld, (player:GetAttribute("World") or 1) :: number)
end
showWorld()
player:GetAttributeChangedSignal("World"):Connect(showWorld)
local stage = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6 }, world)

local flash = make("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 8,
}, gui)

-- Real sprites are drawn at a whole-number scale so every art pixel stays square.
-- A 128 px frame is SquadLayout.IMAGE_HEIGHT of the screen height (its dragon fills ~99 px).
-- sprite -> height factor. Weak keys, and entries are dropped when an enemy goes, so the
-- table doesn't keep every enemy of a long session alive.
local imageSprites: { [GuiObject]: number } = setmetatable({}, { __mode = "k" }) :: any
-- `squeeze` (squad only, 1 = none) takes the normal scale down in quarter steps when a
-- big squad doesn't fit (BUG-049). The normal scale itself is never below 1x.
local function fitImage(sprite: GuiObject, factor: number, squeeze: number?)
	local screenH = gui.AbsoluteSize.Y
	local px = sprite:GetAttribute("PixelSize") :: number
	local wide = sprite:GetAttribute("WidthFactor") :: number
	-- One scale for every 128 px frame, so a 192 px dragon stands 1.5x taller.
	local k = SquadLayout.imageScale(screenH, factor, squeeze)
	sprite.Size = UDim2.fromOffset(px * k * wide, px * k)
end
local layoutSquad: () -> () = function() end -- set below, once the squad exists
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	for sprite, factor in imageSprites do
		if sprite.Parent then
			fitImage(sprite, factor)
		else
			imageSprites[sprite] = nil
		end
	end
	layoutSquad() -- the squad is sized and spread from the screen size
end)

-- Code-driven animation for real sprites: breathing, attack lunge, hit flash.
local function breathe(sprite: CanvasGroup, period: number)
	local body = sprite:FindFirstChild("Body") :: ImageLabel?
	if not body then
		return
	end
	-- A gentle rise and fall by moving the picture, never by stretching it: pixel art
	-- stretched by a few per cent gets uneven lines.
	local rest = body.Position
	TweenService:Create(body, TweenInfo.new(period, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Position = rest + UDim2.fromOffset(0, -2),
	}):Play()
end

local function lunge(sprite: CanvasGroup?, strength: number)
	local body = sprite and sprite:FindFirstChild("Body") :: ImageLabel?
	if not body then
		return
	end
	-- Squash back, then stretch forward, then settle.
	local out = TweenService:Create(body, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(0.5 + 0.12 * strength, 1),
		Rotation = -6 * strength,
	})
	out.Completed:Connect(function()
		TweenService:Create(body, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5, 1),
			Rotation = 0,
		}):Play()
	end)
	out:Play()
end

local function hitFlash(sprite: CanvasGroup?): boolean
	local body = sprite and sprite:FindFirstChild("Body") :: ImageLabel?
	if not body then
		return false
	end
	local flashImage = body:FindFirstChild("Flash") :: ImageLabel?
	if flashImage then
		flashImage.ImageTransparency = 0
		TweenService:Create(flashImage, TweenInfo.new(0.18), { ImageTransparency = 1 }):Play()
	end
	body.Position = UDim2.fromScale(0.44, 1) -- knockback
	TweenService:Create(body, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(0.5, 1),
	}):Play()
	return true
end

-- The squad on screen: rebuilt whenever the server's squad changes.
type Member = {
	uid: string,
	id: string,
	sprite: CanvasGroup,
	color: Color3,
	fainted: boolean?,
	grow: number, -- evolution size
	image: boolean, -- a real sprite (pixel sizes) or a placeholder
	x: number, -- where it stands, as shares of the screen
	y: number,
	height: number,
	bob: Tween?,
	shadow: Frame?, -- on the ground under it
	hidden: boolean?, -- a surprise still to come: not drawn yet
}
local squad: { Member } = {}

-- A new dragon whose hatch scene is still to come (the Mythic gift): it joins the battle
-- only at the first wave after the scene, so the surprise isn't spoiled (GUI item 31).
local function isSurprise(id: string): boolean
	local ok, result = pcall(function()
		local app = Hud.app()
		return app and app.isSurprise and app.isSurprise(id)
	end)
	return ok and result == true
end

local function squadKey(team): string
	local parts = {}
	for _, d in team do
		table.insert(parts, d.uid .. ":" .. d.id .. ":" .. tostring(d.stage) .. ":" .. tostring(d.tier) .. (if isSurprise(d.id) then ":surprise" else ""))
	end
	return table.concat(parts, "|")
end
local currentKey = ""

-- Sizes each dragon at `shrink` and returns how wide the creature looks and how tall it
-- is, as screen shares. (A sprite's canvas is wider than the dragon; the dragon itself
-- is about BODY_WIDTH of its frame wide.)
local function sizeMember(member: Member, shrink: number): (number, number)
	local screen = gui.AbsoluteSize
	if member.image then
		fitImage(member.sprite, member.grow, shrink)
		local h = member.sprite.Size.Y.Offset
		return h * BODY_WIDTH / screen.X, h / screen.Y
	end
	local h = DRAGON_SIZE * member.grow * shrink
	member.sprite.Size = UDim2.fromScale(1, h)
	return h * BODY_WIDTH * screen.Y / screen.X, h -- placeholders are about square
end

-- Places the squad (Shared/SquadLayout). Runs on every rebuild and screen resize.
layoutSquad = function()
	local screen = gui.AbsoluteSize
	if screen.X <= 0 or screen.Y <= 0 or #squad == 0 then
		return
	end
	-- Only the dragons on screen take a place (a surprise dragon waits off stage).
	local ids, shown = {}, {}
	for _, member in squad do
		if not member.hidden then
			table.insert(ids, member.id)
			table.insert(shown, member)
		end
	end
	if #shown == 0 then
		return
	end
	local spots = SquadLayout.layout(screen.X, screen.Y, ids, function(i: number, squeeze: number): (number, number)
		return sizeMember(shown[i], squeeze)
	end)
	for i, member in shown do
		local spot = spots[i]
		member.x, member.y, member.height = spot.x, spot.y, spot.height
		-- Further left is drawn on top (it stays clear of its neighbour's head).
		member.sprite.ZIndex = spot.z
		local flyingNow = spot.flies
		if member.shadow then
			member.shadow:Destroy()
		end
		local shadow = Grounding.shadow(stage, flyingNow, SHADOW_Z)
		Grounding.place(shadow, stage, member.id, spot.x, spot.ground, spot.height * screen.Y, flyingNow)
		shadow.Visible = not member.fainted
		member.shadow = shadow
		if member.bob then
			member.bob:Cancel()
		end
		member.sprite.Position = UDim2.fromScale(member.x, member.y)
		-- Fliers bob high and slowly, like wing beats. On the ground it is only a breath, so
		-- the feet stay on their shadow.
		local lift = if flyingNow then 0.025 else 0.004
		member.bob = TweenService:Create(
			member.sprite,
			TweenInfo.new((if flyingNow then 1.3 else 0.8) + i * 0.07, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Position = UDim2.fromScale(member.x, member.y - lift) }
		)
		local bob = member.bob :: Tween
		bob:Play()
	end
end

-- Squad dragons with drawn frames (SpriteAnim): played by one shared loop further down.
type Animated = {
	sheet: any,
	body: ImageLabel,
	flash: ImageLabel?,
	layers: { ImageLabel }, -- a merged dragon's look, drawn on top of the body
	phase: number,
	shown: Vector2?,
	attackAt: number?, -- os.clock() of the last attack: shows frames.attack for a moment
}
local animated: { Animated } = {}
local animatedBySlot: { [number]: Animated } = {}

local function rebuildSquad(team)
	local key = squadKey(team)
	if key == currentKey then
		return
	end
	currentKey = key
	for _, member in squad do
		member.sprite:Destroy()
		if member.shadow then
			member.shadow:Destroy()
		end
	end
	table.clear(squad)
	table.clear(animated)
	table.clear(animatedBySlot)
	for i, d in team do
		if i > 4 then
			break
		end
		local def = Dragons.List[d.id]
		local image = PixelSprites.buildImage(d.id, 1.6)
		local sprite = image or PixelSprites.build("Dragon", d.id)
		sprite.AnchorPoint = Vector2.new(0.5, 1)
		local grow = d.size or 1 -- evolution stage: bigger as the dragon grows up
		sprite.Size = UDim2.fromScale(1, DRAGON_SIZE * grow)
		local hidden = isSurprise(d.id)
		sprite.Visible = not hidden
		sprite.Parent = stage
		if image then
			breathe(image, 1.1)
			local sheet = (SpriteSheets :: any)[d.id]
			local body = image:FindFirstChild("Body") :: ImageLabel?
			local layers = if sheet and body and (d.tier or 0) > 0 then MergeLook.wear(body, sheet, d.tier, (Dragons.List[d.id] or {} :: any).element == "Shadow") else {}
			if sheet and sheet.frames and body then
				local a: Animated = {
					sheet = sheet,
					body = body,
					flash = body:FindFirstChild("Flash") :: ImageLabel?,
					layers = layers,
					phase = SpriteAnim.phaseOf(d.id, i),
				}
				table.insert(animated, a)
				animatedBySlot[i] = a
			end
			if body and #layers == 0 then -- merged dragons wear the edge of their tier
				Grounding.edge(body)
			end
		end
		squad[i] = {
			hidden = hidden,
			uid = d.uid,
			id = d.id,
			sprite = sprite,
			color = if def then def.color else WHITE,
			grow = grow,
			image = image ~= nil,
			x = 0.3,
			y = GROUND_Y,
			height = DRAGON_SIZE * grow,
		}
	end
	layoutSquad()
end

-- HUD hooks: the HUD owns the cards; the battle view fades fainted dragons.
Hud.init(function(kind, value)
	remote:FireServer(kind, value)
end)
local function updateCard(i: number, hp: number?, maxHp: number?, energy: number?)
	pcall(Hud.updateCard, i, hp, maxHp, energy) -- the HUD may show fewer cards than slots
	local member = squad[i]
	if hp and member then
		member.sprite.GroupTransparency = if hp <= 0 then 0.7 else 0
		member.fainted = hp <= 0
		if member.shadow then
			member.shadow.Visible = hp > 0
		end
	end
end

-- Skill banner with the real dragon (or boss) details.
local function showSkillBanner(info: { name: string, by: string, target: string, color: Color3, art: string?, element: string? })
	local ok = pcall(function()
		Hud.app().showSkill(info.name, info.by, string.upper(info.target), info.color, info.art, info.element)
	end)
	if not ok then
		Hud.showWaveText(info.name, info.color)
	end
end

-- Effects --------------------------------------------------------------------

local shakeToken = 0
local function shake(strength: number, duration: number)
	shakeToken += 1
	local token = shakeToken
	task.spawn(function()
		local endAt = os.clock() + duration
		while os.clock() < endAt and shakeToken == token do
			local k = (endAt - os.clock()) / duration
			world.Position = UDim2.fromOffset((math.random() * 2 - 1) * strength * k, (math.random() * 2 - 1) * strength * k)
			task.wait()
		end
		if shakeToken == token then
			world.Position = UDim2.new()
		end
	end)
end

-- Pop-up numbers on screen at once. At 3x speed with big squads the hits come faster than
-- the eye can read; past this many, small numbers are skipped (big ones always show), so a
-- long session never builds up hundreds of text labels.
local MAX_POPS = 24
local livePops = 0
local function popText(text: string, color: Color3, position: UDim2, scale: number?)
	local s = scale or 1
	if livePops >= MAX_POPS and s <= 1 then
		return
	end
	livePops += 1
	local pop = label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = position,
		Size = UDim2.fromScale(0.11 * s, 0.05 * s),
		Text = text,
		TextColor3 = color,
		TextStrokeTransparency = 0.1,
		ZIndex = 15,
	}, stage)
	TweenService:Create(pop, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = position - UDim2.fromScale(0, 0.08),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	task.delay(0.8, function()
		livePops -= 1
		pop:Destroy()
	end)
end

local function wobble(frame: GuiObject?, angle: number)
	if not frame then
		return
	end
	frame.Rotation = angle
	TweenService:Create(frame, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Rotation = 0 }):Play()
end

local function tint(sprite: CanvasGroup?, color: Color3)
	if not sprite then
		return
	end
	sprite.GroupColor3 = color
	TweenService:Create(sprite, TweenInfo.new(0.2), { GroupColor3 = WHITE }):Play()
end

local function dragonTop(slot: number): UDim2
	local member = squad[slot] or squad[1]
	if not member then
		return UDim2.fromScale(0.3, GROUND_Y - DRAGON_SIZE)
	end
	return UDim2.fromScale(member.x, member.y - member.height * 0.8)
end


-- Damage number colour by the element wheel: strong orange, weak grey.
local function damageColor(element: number?, crit: boolean?): Color3
	if crit then
		return GOLD
	elseif element and element > 1 then
		return STRONG
	elseif element and element < 1 then
		return WEAK
	end
	return WHITE
end

-- Enemies --------------------------------------------------------------------

-- walk: progress along the path (0..1), paid out at the current game speed, so pause
-- and speed changes reach enemies that are still walking in (BUG-008).
type Walk = { y: number, startX: number, stopX: number, seconds: number, progress: number, at: number, tween: Tween? }
type EnemyView = { frame: CanvasGroup, bar: Frame, size: number, walk: Walk?, element: string?, role: string?, tier: string? }
local enemyViews: { [number]: EnemyView } = {}


local gameSpeed, paused = 1, false
local marching = false -- the squad walks between waves; paused keeps the world still

-- Drawn frames for the squad: one loop for all of them (cheap on phones). Wings beat all
-- the time; ground dragons step only while the squad walks. Pause stops the frames; the
-- game speed doesn't change them. Body and flash always show the same frame.
local animClock = 0
RunService.Heartbeat:Connect(function(dt: number)
	if paused or #animated == 0 then
		return
	end
	animClock += dt
	local now = os.clock()
	for _, a in animated do
		-- Just after an attack: the open-mouth frame(s), for a moment of real time, so it
		-- reads the same at 1x and 3x. Without frames.attack this is the usual loop.
		local since = if a.attackAt then now - a.attackAt else math.huge
		local attacking = since < SpriteAnim.ATTACK_SECONDS and a.sheet.frames.attack ~= nil
		local clip = SpriteAnim.clipFor(a.sheet, marching, attacking)
		local offset = if attacking
			then SpriteAnim.frameOffset(a.sheet, clip, since, 0)
			else SpriteAnim.frameOffset(a.sheet, clip, animClock, a.phase)
		if offset ~= a.shown then
			a.shown = offset
			a.body.ImageRectOffset = offset
			if a.flash then
				a.flash.ImageRectOffset = offset
			end
			for _, layer in a.layers do
				layer.ImageRectOffset = offset
			end
		end
	end
end)

local function walkOn(view: EnemyView)
	local walk = view.walk
	if not walk or not view.frame.Parent then
		return
	end
	if walk.tween then
		walk.tween:Cancel()
		walk.tween = nil
	end
	if paused or walk.progress >= 1 then
		return
	end
	local left = (1 - walk.progress) * walk.seconds / gameSpeed
	walk.at = os.clock()
	local tween = TweenService:Create(view.frame, TweenInfo.new(left, Enum.EasingStyle.Linear), {
		Position = UDim2.fromScale(walk.stopX, walk.y),
	})
	walk.tween = tween
	tween:Play()
end

-- Banks how far an enemy walked at the old speed before the speed changes.
local function bankWalk(view: EnemyView)
	local walk = view.walk
	if walk and walk.tween then
		walk.progress = math.min(1, walk.progress + (os.clock() - walk.at) * gameSpeed / walk.seconds)
	end
end

local function clearEnemies()
	for _, view in enemyViews do
		imageSprites[view.frame] = nil
		view.frame:Destroy()
	end
	table.clear(enemyViews)
end

local function enemyGap(): number
	return if gui.AbsoluteSize.Y > 0 and gui.AbsoluteSize.Y < 500 then PHONE_ENEMY_GAP else ENEMY_GAP
end

local function spawnEnemy(info: any)
	local isBoss = info.tier ~= nil
	local size = if isBoss then TIER_SIZE[info.tier] or 0.2 else (ROLE_LOOK[info.role] or ROLE_LOOK.Grunt).size
	local y = GROUND_Y + 0.03 - (if info.flying then FLY_LIFT else 0)

	local frame: CanvasGroup
	local sheet = info.sprite and SpriteSheets[info.sprite]
	if sheet then
		frame = PixelSprites.buildImage(info.sprite) :: CanvasGroup
		imageSprites[frame] = size / DRAGON_SIZE * 0.75
		fitImage(frame, size / DRAGON_SIZE * 0.75)
		local body = frame:FindFirstChild("Body") :: ImageLabel?
		if body then
			Grounding.edge(body)
		end
	else
		local look = if isBoss then { sprite = "Slime", palette = "SlimeKing" } else ROLE_LOOK[info.role] or ROLE_LOOK.Grunt
		frame = PixelSprites.build(look.sprite, look.palette)
		frame.Size = UDim2.fromScale(1, size)
	end
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.fromScale(1.15, y)
	frame.ZIndex = 5
	frame.Parent = stage
	Grounding.follow(stage, frame, info.sprite or "", GROUND_Y + 0.03, info.flying == true, SHADOW_Z)

	-- CanvasGroups clip their children, so the HP bar sits inside the frame, at the top of
	-- what you see: real sprites have empty space above the creature (BUG-024).
	-- The real empty space above this creature, so the bar sits right on its head
	-- (BUG-044); at least 0.05 so a boss that fills its frame doesn't clip the bar.
	local topPad = if sheet then math.max(Enemies.topOf(info.sprite), 0.05) else 0
	local barBack = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, math.max(topPad, 0.05), 0),
		-- Mob bars are narrower than the space between mobs, so neighbours never merge.
		Size = if isBoss then UDim2.new(0.6, 0, 0, 7) else UDim2.fromOffset(math.max(8, math.floor(stage.AbsoluteSize.X * enemyGap() * 0.8)), 7),
		BackgroundColor3 = Color3.fromRGB(24, 20, 37), -- dark edge
		BorderSizePixel = 0,
		ZIndex = 2,
		-- Bosses have the big bar at the top of the HUD instead.
		Visible = not isBoss,
	}, frame)
	local hpBar = make("Frame", { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BackgroundColor3 = RED, BorderSizePixel = 0, ZIndex = 2 }, barBack)

	local stopX = FRONT_X + (if isBoss then 0.1 else 0) + (info.id - 1) * enemyGap()
	local view: EnemyView = { frame = frame, bar = hpBar, size = size * (1 - topPad), element = info.element, role = info.role, tier = info.tier }
	enemyViews[info.id] = view
	-- The server sends real seconds at the current speed; keep game seconds.
	local walkGame = info.walkTime * gameSpeed
	task.delay(info.spawnIn, function()
		if frame.Parent then
			view.walk = { y = y, startX = 1.15, stopX = stopX, seconds = walkGame, progress = 0, at = os.clock() }
			walkOn(view)
		end
	end)
end

local function enemyTop(view: EnemyView): UDim2
	return view.frame.Position - UDim2.fromScale(0, view.size + 0.01)
end

-- Attack effects (src/client/EffectPlayer.luau, recipes in Config/Effects).
local effects = EffectPlayer.new({
	parent = stage,
	groundY = GROUND_Y,
	behindZ = 2,
	frontZ = 13, -- fighters sit at 5 to 9, damage text at 15
	flash = function(color: Color3, strength: number)
		flash.BackgroundColor3 = color
		flash.BackgroundTransparency = 1 - strength
		TweenService:Create(flash, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
	end,
	shake = shake,
	speed = function(): number
		return if paused then 0 else gameSpeed
	end,
})

-- Server events ----------------------------------------------------------------

local handlers: { [string]: (any) -> () } = {}

function handlers.WaveStart(data)
	SoundPlayer.fight(data.world, data.bossTier, data.mode == "rush" or data.mode == "worldBoss")
	-- Boss Rush, secret bosses and the world boss fight in an arena; nil brings the world back.
	pcall(Background.setArena, Arenas.forFight(data.bossTier, data.mode))
	if data.boss then
		SoundPlayer.play(if data.bossTier == "World" or data.bossTier == "Secret" then "WorldBossArrives" else "BossArrives")
	end
	clearEnemies()
	marching = false
	Background.setMarching(false)
	rebuildSquad(data.team)
	for i, d in data.team do
		updateCard(i, d.hp, d.maxHp, d.energy)
	end
	for _, info in data.enemies do
		spawnEnemy(info)
	end
	if data.mode == "rush" then
		Hud.showWaveText(string.format("BOSS RUSH %d/%d", data.rushStage or 1, data.rushTotal or 1), GOLD)
		shake(6, 0.4)
	elseif data.mode == "worldBoss" then
		Hud.showWaveText(string.format("WORLD BOSS: %d SECONDS!", math.floor((data.fightSeconds or 60) + 0.5)), GOLD)
		shake(10, 0.6)
	elseif data.boss then
		local boss = data.enemies[1]
		local title = if boss and boss.name then string.upper(boss.name) else "BOSS"
		Hud.showWaveText(title .. "!", RED)
		shake(6, 0.4)
	else
		-- "WAVE 27: DEWBLOB PARADE" on fixed line-ups (40 letters fit on a phone).
		local text = "WAVE " .. tostring(data.wave)
		if type(data.lineupName) == "string" and data.lineupName ~= "" then
			text = string.sub(text .. ": " .. string.upper(data.lineupName), 1, 40)
		end
		Hud.showWaveText(text, WHITE)
	end
end

-- Fighter centres, as shares of the screen (for the effect player).
local function dragonCentre(slot: number): EffectPlayer.Point
	local member = squad[slot] or squad[1]
	if not member then
		return { x = 0.3, y = GROUND_Y - DRAGON_SIZE * 0.5 }
	end
	return { x = member.x, y = member.y - member.height * 0.45 }
end

-- Where a dragon's shot starts: its mouth, if the sheet says where that is (SpriteSheets
-- `mouth`, in sprite pixels), read from where the picture is on screen right now;
-- otherwise the middle of the dragon, as before.
local function shotFrom(slot: number): EffectPlayer.Point
	local member = squad[slot]
	local sheet = member and (SpriteSheets :: any)[member.id]
	local body = member and member.sprite:FindFirstChild("Body") :: ImageLabel?
	local area = stage.AbsoluteSize
	if sheet and sheet.mouth and body and area.X > 0 and area.Y > 0 then
		local at = SpriteAnim.mouthAt(sheet, body.AbsolutePosition, body.AbsoluteSize)
		if at then
			local share = (at - stage.AbsolutePosition) / area
			return { x = share.X, y = share.Y }
		end
	end
	return dragonCentre(slot)
end

-- The open-mouth frame while it attacks (only for sheets with frames.attack).
local function openMouth(slot: number)
	local a = animatedBySlot[slot]
	if a then
		a.attackAt = os.clock()
	end
end

local function enemyCentre(view: EnemyView): EffectPlayer.Point
	local p = view.frame.Position
	return { x = p.X.Scale, y = p.Y.Scale - view.size * 0.5 }
end

local function squadCentres(): { EffectPlayer.Point }
	local list = {}
	for i, member in squad do
		if not member.fainted then -- heal and shield rings skip fainted dragons
			table.insert(list, dragonCentre(i))
		end
	end
	return list
end

local function elementOf(slot: number): string
	local member = squad[slot]
	local def = member and Dragons.List[member.id]
	return if def then def.element else "Fire"
end

-- Deaths that wait for an ultimate's impact (step 5 of the effects hand-off).
local awaitingImpact: { [number]: number } = {} -- enemy id -> impacts still to land
local heldDeaths: { [number]: () -> () } = {}

local function holdFor(ids: { number })
	for _, id in ids do
		awaitingImpact[id] = (awaitingImpact[id] or 0) + 1
	end
end

local function releaseFor(ids: { number })
	for _, id in ids do
		local left = (awaitingImpact[id] or 1) - 1
		awaitingImpact[id] = if left > 0 then left else nil :: any
		if not awaitingImpact[id] and heldDeaths[id] then
			local run = heldDeaths[id]
			heldDeaths[id] = nil
			run()
		end
	end
end

function handlers.Hit(data)
	updateCard(data.dragon, nil, nil, data.energy)
	local member = squad[data.dragon]
	lunge(member and member.sprite, 1)
	openMouth(data.dragon)
	local view = enemyViews[data.id]
	if not view then
		return
	end
	if data.splash then
		-- Breath splash: a quick burst on each other enemy, numbers right away.
		effects:burst(elementOf(data.dragon) :: any, enemyCentre(view), false)
		view.bar.Size = UDim2.new(data.hp / data.maxHp, -2 * data.hp / data.maxHp, 1, -2)
		popText(shortNumber(data.damage), damageColor(data.element, data.crit), enemyTop(view), 0.8)
		return
	end
	holdFor({ data.id })
	effects:shot(elementOf(data.dragon) :: any, shotFrom(data.dragon), enemyCentre(view), data.crit, function()
		if view.frame.Parent then
			view.bar.Size = UDim2.new(data.hp / data.maxHp, -2 * data.hp / data.maxHp, 1, -2)
			local text = shortNumber(data.damage) .. (if data.crit then "!" else "")
			popText(text, damageColor(data.element, data.crit), enemyTop(view), if data.crit then 1.4 else 1)
			hitSound(data.crit)
			wobble(view.frame, 12)
			tint(view.frame, Color3.fromRGB(255, 150, 150))
		end
		releaseFor({ data.id })
	end)
end

local function playSkill(data, fromGear: boolean)
	local member = squad[data.dragon]
	local def = member and Dragons.List[member.id]
	if def then
		SoundPlayer.ultimate(def.element)
	end
	local color = if member then member.color else WHITE
	if not fromGear then
		updateCard(data.dragon, nil, nil, 0)
	elseif data.energy then
		for i, energy in data.energy do
			updateCard(i, nil, nil, energy)
		end
	end
	showSkillBanner({
		name = data.name,
		by = if def then def.displayName else "",
		target = data.target,
		color = color,
		art = if member then member.id else nil,
		element = if def then def.element else nil,
	})
	lunge(member and member.sprite, 1.5)
	openMouth(data.dragon)

	local ids, targets = {}, {}
	for _, hit in data.hits do
		local view = enemyViews[hit.id]
		if view then
			table.insert(ids, hit.id)
			table.insert(targets, enemyCentre(view))
		end
	end
	holdFor(ids)
	-- The recipe flashes and shakes by itself; numbers, bars and deaths wait for impact.
	effects:ultimate(elementOf(data.dragon) :: any, data.target, {
		caster = dragonCentre(data.dragon),
		targets = targets,
		squad = squadCentres(),
	}, function()
		for _, hit in data.hits do
			local view = enemyViews[hit.id]
			if view and view.frame.Parent then
				view.bar.Size = UDim2.new(hit.hp / hit.maxHp, -2 * hit.hp / hit.maxHp, 1, -2)
				popText(shortNumber(hit.damage) .. "!", color, enemyTop(view), 2)
				wobble(view.frame, 20)
				tint(view.frame, color)
			end
		end
		if data.heals then
			for i, hp in data.heals do
				updateCard(i, hp, nil, nil)
				if hp > 0 then
					popText("HEAL", GREEN, dragonTop(i) - UDim2.fromScale(0, 0.02), 1.2)
				end
			end
		end
		if data.shields then
			for i, shield in data.shields do
				if shield > 0 then
					popText("SHIELD", SHIELD_BLUE, dragonTop(i) - UDim2.fromScale(0, 0.02), 1.2)
				end
			end
		end
		releaseFor(ids)
	end)
end

function handlers.Ultimate(data)
	playSkill(data, false)
end

-- An attack from Legendary-and-up gear: same show as an ultimate, its own name.
function handlers.GearSkill(data)
	playSkill(data, true)
end

function handlers.EnemyDied(data)
	local view = enemyViews[data.id]
	if not view then
		return
	end
	enemyViews[data.id] = nil
	local function die()
		popText("+" .. shortNumber(data.gold), GOLD, enemyTop(view) - UDim2.fromScale(0, 0.04))
		SoundPlayer.play("Coin")
		for _, drop in data.drops or {} do
			if drop.kind == "egg" then
				SoundPlayer.play("EggDrop")
			elseif drop.kind == "gear" then
				SoundPlayer.play("GearDrop")
			end
		end
		for _, drop in data.drops or {} do
			if drop.kind == "egg" then
				popText(string.upper(drop.rarity) .. " EGG!", ENERGY, enemyTop(view) - UDim2.fromScale(0, 0.09), 1.3)
			elseif drop.kind == "fragments" then
				popText("+" .. tostring(drop.count) .. " FRAGMENTS", GOLD, enemyTop(view) - UDim2.fromScale(0, 0.19), 1.3)
			elseif drop.kind == "gear" then
				popText(string.upper(drop.rarity) .. " GEAR!", GOLD, enemyTop(view) - UDim2.fromScale(0, 0.14), 1.2)
			end
		end
		TweenService:Create(view.frame, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
			Size = UDim2.fromOffset(view.frame.AbsoluteSize.X, 0),
			GroupTransparency = 1,
		}):Play()
		task.delay(0.3, function()
			imageSprites[view.frame] = nil
			view.frame:Destroy()
		end)
	end
	if awaitingImpact[data.id] then
		heldDeaths[data.id] = die -- the shot or ultimate that killed it hasn't landed yet
	else
		die()
	end
end

local function dragonHurt(hit: any, attackerId: number?)
	SoundPlayer.play("DragonHurt")
	updateCard(hit.dragon, hit.hp, hit.maxHp, hit.energy)
	local member = squad[hit.dragon]
	local blocked = hit.blocked or 0
	if blocked > 0 then
		popText("BLOCK " .. shortNumber(blocked), SHIELD_BLUE, dragonTop(hit.dragon) - UDim2.fromScale(0, 0.04))
	end
	if hit.damage - blocked > 0 then
		popText("-" .. shortNumber(hit.damage - blocked), RED, dragonTop(hit.dragon))
	end
	if not hitFlash(member and member.sprite) and member then
		wobble(member.sprite, -8)
		tint(member.sprite, Color3.fromRGB(255, 120, 120))
	end
	local view = attackerId and enemyViews[attackerId]
	if view then
		wobble(view.frame, -10) -- the attacker lunges
	end
end

local EFFECT_COLOR = {
	Slow = Color3.fromRGB(120, 180, 255),
	Weaken = Color3.fromRGB(190, 120, 255),
	Stun = Color3.fromRGB(255, 230, 90),
	Burn = Color3.fromRGB(255, 130, 50),
}

-- An effect lands on a dragon: its name above it and a tint.
function handlers.Effect(data)
	local member = squad[data.dragon]
	local color = EFFECT_COLOR[data.kind] or WHITE
	popText(string.upper(data.kind) .. "!", color, dragonTop(data.dragon) - UDim2.fromScale(0, 0.05), 1.1)
	tint(member and member.sprite, color)
end

-- A boss winds up a big skill: warn the player before it lands.
function handlers.BossWarn(data)
	-- (The HUD shows the countdown itself.)
	local view = enemyViews[data.id]
	if view then
		tint(view.frame, RED)
		wobble(view.frame, 6)
	end
end

-- A dragon's normal skill: the same show as a gear attack, with its own name.
function handlers.Skill(data)
	playSkill(data, true)
end

function handlers.DragonHit(data)
	if data.burn then
		updateCard(data.dragon, data.hp, data.maxHp, data.energy)
		popText("-" .. shortNumber(data.damage), EFFECT_COLOR.Burn, dragonTop(data.dragon), 0.8)
		return
	end
	local view = enemyViews[data.id]
	local element = if view and view.element then view.element else "Nature"
	if view and view.role == "Caster" then
		effects:shot(element :: any, enemyCentre(view), dragonCentre(data.dragon), false, function()
			dragonHurt(data, data.id)
		end)
	else
		effects:burst(element :: any, dragonCentre(data.dragon))
		dragonHurt(data, data.id)
	end
end

function handlers.BossSkill(data)
	SoundPlayer.play("BossSkill")
	local view = enemyViews[data.id]
	showSkillBanner({ name = string.upper(data.name), by = "BOSS", target = data.target, color = RED })
	local targets = {}
	for _, hit in data.hits do
		table.insert(targets, dragonCentre(hit.dragon))
	end
	effects:bossSkill(
		(if view and view.element then view.element else "Shadow") :: any,
		if view then view.tier else nil,
		data.target,
		{ caster = if view then enemyCentre(view) else { x = 0.7, y = GROUND_Y - 0.1 }, targets = targets, squad = squadCentres(), mirror = true },
		function()
			for _, hit in data.hits do
				dragonHurt(hit, data.id)
			end
		end
	)
end

function handlers.WaveCleared(data)
	SoundPlayer.play(if data.worldCleared then "WorldCleared" else "WaveCleared")
	if data.worldCleared then
		-- (The GUI's victory scene shows the world cleared and its reward.)
	else
		Hud.showWaveText("WAVE CLEARED!  +" .. shortNumber(data.gold) .. " Gold", GOLD)
	end
	marching = true
	Background.setMarching(not paused)
end

-- Beating a world boss: the GUI's victory scene if it has one (with the reward), else a line.
function handlers.WorldCleared(data)
	local shown = pcall(function()
		Hud.app().showWorldCleared(data) -- { cleared, nextWorld, bossId, rewards = { gems?, egg? }, pauseSeconds }
	end)
	if not shown then
		local parts = {}
		if data.rewards.gems then
			table.insert(parts, "+" .. tostring(data.rewards.gems) .. " GEMS")
		end
		if data.rewards.egg then
			table.insert(parts, string.upper(data.rewards.egg) .. " EGG")
		end
		if #parts > 0 then
			Hud.showToast("World " .. tostring(data.cleared) .. " cleared! " .. table.concat(parts, " + "))
		end
	end
end

function handlers.TeamDown(data)
	SoundPlayer.play("TeamDown")
	Hud.showWaveText("Squad fainted! Back to wave " .. tostring(data.wave), RED)
end

function handlers.Evolved(data)
	popText("EVOLVED: " .. string.upper(data.stage) .. "!", GOLD, UDim2.fromScale(0.3, GROUND_Y - 0.3), 1.8)
	shake(8, 0.4)
end

function handlers.LevelUp(data)
	rebuildSquad(data.team) -- a new stage makes the dragons bigger
	SoundPlayer.play("LevelUp")
	for i, d in data.team do
		updateCard(i, d.hp, d.maxHp, d.energy)
	end
	popText("LEVEL UP!", ENERGY, UDim2.fromScale(0.3, GROUND_Y - 0.22), 1.6)
end

-- Dragons bought levels with Gold: new stats (and maybe a bigger stage) mid-fight.
function handlers.DragonLevel(data)
	rebuildSquad(data.team)
	for i, d in data.team do
		updateCard(i, d.hp, d.maxHp, d.energy)
	end
	if #data.changes == 0 then
		return -- a merge: new stats and look, and it has its own scene
	end
	SoundPlayer.play("LevelUp")
	local count = 0
	for _, change in data.changes do
		count += change.to - change.from
	end
	popText("+" .. tostring(count) .. (if count == 1 then " LEVEL" else " LEVELS"), ENERGY, UDim2.fromScale(0.3, GROUND_Y - 0.22), 1.2)
end

-- (OfflineEarnings: the HUD shows its own welcome-back popup.)

function handlers.SecretBossAppears(data)
	Hud.showWaveText("A HIDDEN GIANT AWAKENS: " .. string.upper(data.name or "???"), GOLD)
	shake(12, 0.6)
end

function handlers.SecretBossBeaten(_data)
	Hud.showToast("Secret boss beaten! Fragments collected")
end

function handlers.SecretBossEscaped(_data)
	Hud.showToast("The secret boss slipped away")
end

function handlers.WorldBossEnd(data)
	Hud.showWaveText(if data.rank then "WORLD BOSS: " .. string.upper(data.rank) .. " RANK" else "WORLD BOSS: NO DAMAGE", GOLD)
end

function handlers.RushEnd(data)
	Hud.showWaveText(string.format("BOSS RUSH OVER: %d/%d", data.beaten, data.total), GOLD)
end

function handlers.WaveRestart(_data)
	effects:clear()
	clearEnemies()
end

function handlers.Controls(data)
	Hud.setControls(data)
	-- The retry note by the wave plate (GUI item 29): { wave, level or after, boss } while the
	-- squad replays an easier wave after a loss, false once that is over.
	local retry = data.retry
	Hud.patch({ retry = if retry then { wave = retry.wave, level = retry.atLevel, after = retry.afterWaves, boss = retry.boss } else false } :: any)
	local changed = data.speed ~= gameSpeed or data.paused ~= paused
	if changed then
		for _, view in enemyViews do
			bankWalk(view)
		end
		gameSpeed, paused = data.speed, data.paused
		for _, view in enemyViews do
			walkOn(view)
		end
		Background.setMarching(marching and not paused)
	end
end

remote.OnClientEvent:Connect(function(kind: string, data)
	local handler = handlers[kind]
	if handler then
		handler(data)
	end
end)

-- Seconds the once-per-visit "bag full" toast waits, so the find's toast doesn't replace it.
local BAG_FULL_TOAST_DELAY = 2

-- Collection news (the GUI's screens read the full state themselves).
collectionEvent.OnClientEvent:Connect(function(kind: string, data)
	-- (Hatches get the full reveal from Controllers/Collection.)
	if kind == "EggDropped" and data.gift then
		-- Gifts get their own announcement from the tutorial or reward flow.
	elseif kind == "EggDropped" then
		Hud.showToast(string.upper(data.rarity) .. " egg found!")
	elseif kind == "BagFull" then
		-- Sent once per bag per visit: from now on finds make room by themselves. It comes with
		-- the find's own "EGG FOUND!" toast, so it waits BAG_FULL_TOAST_DELAY to be read.
		local text = if data.bag == "eggs"
			then "Egg bag full! Your lowest spare eggs now become Gold"
			else "Gear bag full! Your weakest spare gear now becomes Essence"
		task.delay(BAG_FULL_TOAST_DELAY, Hud.showToast, text)
	elseif kind == "EggHatched" and data.outcome ~= "new" then
		local def = Dragons.List[data.dragonId]
		local name = if def then def.displayName else data.dragonId
		local copies = data.copies or 1
		local note = CombatConfig.copyNote(copies, data.tier) or `copy {copies}`
		Hud.showToast(if data.outcome == "star" then name .. " gained a star!" else `{name}: {note}`)
	end
end)

remote:FireServer("Ready")
