--!strict
-- Draws the 2D battle (background, the player's squad, enemies, effects) and plays
-- the events the server sends. The HUD lives in UI/Hud. Nothing here changes game state.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PixelSprites = require(Shared:WaitForChild("PixelSprites"))
local SpriteSheets = require(Shared:WaitForChild("SpriteSheets"))
local Dragons = require(Shared:WaitForChild("Config"):WaitForChild("Dragons"))
local Background = require(script.Parent:WaitForChild("Background"))
local Enemies = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Enemies"))
local Arenas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Arenas"))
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

-- Squad layout (BUG-049): four dragons in two staggered rows, laid out from their real
-- drawn widths, so big Elders never hide each other. The front dragon's right edge stays
-- left of FRONT_RIGHT (ground effects start there), the last one right of LEFT_LIMIT (the
-- menu column). If they still don't fit, all four are drawn a step smaller together, so
-- rarer dragons stay clearly bigger.
local FRONT_RIGHT = 0.46
local LEFT_LIMIT = 0.08
local ROW_Y = { GROUND_Y + 0.06, GROUND_Y - 0.01 } -- front row (nearer, lower), back row
-- Slots alternate rows (1 and 3 in front, 2 and 4 behind), so neighbours are staggered.
local NEIGHBOUR_GAP = 0.65 -- neighbours (other row) may overlap 35% of their widths
-- Phones (screens shorter than PHONE_HEIGHT points) let dragons overlap a bit more and
-- use a little more of the left edge, so a big squad stays at 0.75x instead of 0.5x.
local PHONE_HEIGHT = 500
local PHONE_NEIGHBOUR_GAP = 0.45
local PHONE_SAME_ROW_GAP = 0.75
local PHONE_LEFT_LIMIT = 0.06
local BODY_WIDTH = 0.78 -- a dragon's body is about this share of its frame wide
local SAME_ROW_GAP = 0.9 -- two dragons in one row may overlap 10%

-- Placeholder looks until each enemy's art is uploaded (SpriteSheets[sprite]).
local ROLE_LOOK = {
	Grunt = { sprite = "Slime", palette = nil, size = 0.09 },
	Swift = { sprite = "Bat", palette = nil, size = 0.07 },
	Brute = { sprite = "Slime", palette = "SlimeKing", size = 0.12 },
	Caster = { sprite = "Bat", palette = nil, size = 0.08 },
}
local TIER_SIZE = { Tutorial = 0.2, Elite = 0.2, World = 0.28, Secret = 0.28 }
local FLY_LIFT = 0.17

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
-- A 128 px frame is 0.21 of the screen height (its dragon fills ~99 px of it).
local IMAGE_HEIGHT = 0.21
local imageSprites: { [GuiObject]: number } = {} -- sprite -> height factor
-- `squeeze` (squad only, 1 = none) takes the normal scale down in quarter steps when a
-- big squad doesn't fit (BUG-049). The normal scale itself is never below 1x.
local function fitImage(sprite: GuiObject, factor: number, squeeze: number?)
	local screenH = gui.AbsoluteSize.Y
	local px = sprite:GetAttribute("PixelSize") :: number
	local wide = sprite:GetAttribute("WidthFactor") :: number
	-- One scale for every 128 px frame, so a 192 px dragon stands 1.5x taller.
	local k = math.max(1, math.floor(screenH * IMAGE_HEIGHT * factor / 128 + 0.5))
	if squeeze and squeeze < 1 then
		k = math.max(0.25, math.floor(k * squeeze * 4 + 0.5) / 4)
	end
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
	local rest = body.Size
	TweenService:Create(body, TweenInfo.new(period, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Size = UDim2.new(rest.X.Scale * 1.03, 0, rest.Y.Scale * 0.96, 0),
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
}
local squad: { Member } = {}

local function squadKey(team): string
	local parts = {}
	for _, d in team do
		table.insert(parts, d.uid .. ":" .. d.id .. ":" .. tostring(d.stage))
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

-- Places the squad (see FRONT_RIGHT above). Runs on every rebuild and screen resize.
layoutSquad = function()
	local screen = gui.AbsoluteSize
	if screen.X <= 0 or screen.Y <= 0 or #squad == 0 then
		return
	end
	local count = #squad
	local widths, heights, xs = {}, {}, {}
	for i, member in squad do
		widths[i], heights[i] = sizeMember(member, 1)
	end
	-- Smaller dragons draw on top, so a big one never hides a small one.
	local bySize = {}
	for i = 1, count do
		bySize[i] = i
	end
	table.sort(bySize, function(a, b)
		if heights[a] ~= heights[b] then
			return heights[a] < heights[b]
		end
		return a < b
	end)
	local row, rank = {}, {}
	for r, i in bySize do
		row[i] = if i % 2 == 1 then 1 else 2
		rank[i] = r
	end
	local shrink = 1
	local phone = screen.Y < PHONE_HEIGHT
	local neighbourGap = if phone then PHONE_NEIGHBOUR_GAP else NEIGHBOUR_GAP
	local sameRowGap = if phone then PHONE_SAME_ROW_GAP else SAME_ROW_GAP
	local leftLimit = if phone then PHONE_LEFT_LIMIT else LEFT_LIMIT
	for _ = 1, 10 do
		-- Front (slot 1) on the right, the rest to its left in squad order.
		xs[1] = FRONT_RIGHT - widths[1] / 2
		for i = 2, count do
			xs[i] = xs[i - 1] - (widths[i - 1] + widths[i]) / 2 * neighbourGap
			if i > 2 then -- and far enough from the one before it in the same row
				xs[i] = math.min(xs[i], xs[i - 2] - (widths[i - 2] + widths[i]) / 2 * sameRowGap)
			end
		end
		if xs[count] - widths[count] / 2 >= leftLimit or shrink <= 0.25 then
			break
		end
		shrink -= 0.25 -- all four a quarter step smaller together, so rare ones stay bigger
		for i, member in squad do
			widths[i], heights[i] = sizeMember(member, shrink)
		end
	end
	for i, member in squad do
		member.x, member.y, member.height = xs[i], ROW_Y[row[i]], heights[i]
		-- The smaller dragon on top; for equal sizes, the front row.
		member.sprite.ZIndex = 20 - rank[i] * 2 + (if row[i] == 1 then 1 else 0)
		if member.bob then
			member.bob:Cancel()
		end
		member.sprite.Position = UDim2.fromScale(member.x, member.y)
		member.bob = TweenService:Create(
			member.sprite,
			TweenInfo.new(0.8 + i * 0.07, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Position = UDim2.fromScale(member.x, member.y - 0.012) }
		)
		local bob = member.bob :: Tween
		bob:Play()
	end
end
local function rebuildSquad(team)
	local key = squadKey(team)
	if key == currentKey then
		return
	end
	currentKey = key
	for _, member in squad do
		member.sprite:Destroy()
	end
	table.clear(squad)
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
		sprite.Parent = stage
		if image then
			breathe(image, 1.1)
		end
		squad[i] = {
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

local function popText(text: string, color: Color3, position: UDim2, scale: number?)
	local s = scale or 1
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
	else
		local look = if isBoss then { sprite = "Slime", palette = "SlimeKing" } else ROLE_LOOK[info.role] or ROLE_LOOK.Grunt
		frame = PixelSprites.build(look.sprite, look.palette)
		frame.Size = UDim2.fromScale(1, size)
	end
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.fromScale(1.15, y)
	frame.ZIndex = 5
	frame.Parent = stage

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
	effects:shot(elementOf(data.dragon) :: any, dragonCentre(data.dragon), enemyCentre(view), data.crit, function()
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
	SoundPlayer.play("LevelUp")
	for i, d in data.team do
		updateCard(i, d.hp, d.maxHp, d.energy)
	end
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
	-- The retry note by the wave plate (GUI item 29): { wave, level, boss } while the
	-- squad replays an easier wave after a loss, false once that is over.
	local retry = data.retry
	Hud.patch({ retry = if retry then { wave = retry.wave, level = retry.atLevel, boss = retry.boss } else false } :: any)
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

-- Collection news (the GUI's screens read the full state themselves).
collectionEvent.OnClientEvent:Connect(function(kind: string, data)
	-- (Hatches get the full reveal from Controllers/Collection.)
	if kind == "EggDropped" and data.gift then
		-- Gifts get their own announcement from the tutorial or reward flow.
	elseif kind == "EggDropped" then
		Hud.showToast(string.upper(data.rarity) .. " egg found!")
	elseif kind == "EggHatched" and data.outcome ~= "new" then
		local def = Dragons.List[data.dragonId]
		local name = if def then def.displayName else data.dragonId
		Hud.showToast(if data.outcome == "star" then name .. " gained a star!" else name .. " became Dragon Essence")
	end
end)

remote:FireServer("Ready")
