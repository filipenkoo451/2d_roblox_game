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
local UI = script.Parent:WaitForChild("UI")
local UiKit = require(UI:WaitForChild("UiKit"))
local Hud = require(UI:WaitForChild("Hud")) :: any
local remote = ReplicatedStorage:WaitForChild("CombatEvent") :: RemoteEvent
local collectionEvent = ReplicatedStorage:WaitForChild("CollectionEvent") :: RemoteEvent

local make, corner, label, shortNumber = UiKit.make, UiKit.corner, UiKit.label, UiKit.shortNumber
local WHITE, GOLD, RED, GREEN, ENERGY = UiKit.WHITE, UiKit.GOLD, UiKit.RED, UiKit.GREEN, UiKit.ENERGY
local SHIELD_BLUE = Color3.fromRGB(140, 200, 255)
local STRONG = Color3.fromRGB(255, 150, 60)
local WEAK = Color3.fromRGB(170, 170, 190)

local GROUND_Y = 0.70
local DRAGON_SIZE = 0.16
local FRONT_X = 0.53 -- where the first enemy stops
local ENEMY_GAP = 0.065

-- Squad slots, front to back.
local TEAM_SPOTS = {
	{ x = 0.41, y = GROUND_Y + 0.05 },
	{ x = 0.33, y = GROUND_Y - 0.01 },
	{ x = 0.26, y = GROUND_Y + 0.06 },
	{ x = 0.18, y = GROUND_Y },
}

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
Background.create(world, GROUND_Y)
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
local function fitImage(sprite: GuiObject, factor: number)
	local screenH = gui.AbsoluteSize.Y
	local px = sprite:GetAttribute("PixelSize") :: number
	local wide = sprite:GetAttribute("WidthFactor") :: number
	-- One scale for every 128 px frame, so a 192 px dragon stands 1.5x taller.
	local k = math.max(1, math.floor(screenH * IMAGE_HEIGHT * factor / 128 + 0.5))
	sprite.Size = UDim2.fromOffset(px * k * wide, px * k)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	for sprite, factor in imageSprites do
		if sprite.Parent then
			fitImage(sprite, factor)
		else
			imageSprites[sprite] = nil
		end
	end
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
type Member = { uid: string, id: string, sprite: CanvasGroup, color: Color3 }
local squad: { Member } = {}

local function squadKey(team): string
	local parts = {}
	for _, d in team do
		table.insert(parts, d.uid .. ":" .. d.id)
	end
	return table.concat(parts, "|")
end
local currentKey = ""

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
		local spot = TEAM_SPOTS[i]
		if not spot then
			break
		end
		local def = Dragons.List[d.id]
		local image = PixelSprites.buildImage(d.id, 1.6)
		local sprite = image or PixelSprites.build("Dragon", d.id)
		sprite.AnchorPoint = Vector2.new(0.5, 1)
		sprite.Position = UDim2.fromScale(spot.x, spot.y)
		sprite.Size = UDim2.fromScale(1, DRAGON_SIZE)
		sprite.ZIndex = 10 - i -- front dragons draw on top
		sprite.Parent = stage
		if image then
			imageSprites[image] = 1
			fitImage(image, 1)
			breathe(image, 1.1)
		end
		TweenService:Create(
			sprite,
			TweenInfo.new(0.8 + i * 0.07, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Position = UDim2.fromScale(spot.x, spot.y - 0.012) }
		):Play()
		squad[i] = { uid = d.uid, id = d.id, sprite = sprite, color = if def then def.color else WHITE }
	end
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

local function screenFlash(color: Color3)
	flash.BackgroundColor3 = color
	flash.BackgroundTransparency = 0.35
	TweenService:Create(flash, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
end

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
	local spot = TEAM_SPOTS[slot] or TEAM_SPOTS[1]
	return UDim2.fromScale(spot.x, spot.y - DRAGON_SIZE)
end

local function projectile(fromIndex: number, target: GuiObject, onHit: () -> ())
	local spot = TEAM_SPOTS[fromIndex] or TEAM_SPOTS[1]
	local member = squad[fromIndex]
	local ball = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(spot.x + 0.05, spot.y - DRAGON_SIZE * 0.6),
		Size = UDim2.fromScale(1, 0.025),
		BackgroundColor3 = if member then member.color else WHITE,
		BorderSizePixel = 0,
		ZIndex = 14,
	}, stage)
	make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, ball)
	corner(ball, 100)
	make("UIStroke", { Color = WHITE, Thickness = 1.5 }, ball)
	local tween = TweenService:Create(ball, TweenInfo.new(0.15, Enum.EasingStyle.Linear), {
		Position = target.Position - UDim2.fromScale(0, 0.04),
	})
	tween.Completed:Connect(function()
		ball:Destroy()
		onHit()
	end)
	tween:Play()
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
type EnemyView = { frame: CanvasGroup, bar: Frame, size: number, walk: Walk? }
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

local function spawnEnemy(info)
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

	-- CanvasGroups clip their children, so the HP bar sits inside the top edge.
	local barBack = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(0.9, 0, 0, 5),
		BackgroundColor3 = Color3.fromRGB(40, 40, 40),
		BorderSizePixel = 0,
		ZIndex = 2,
	}, frame)
	local hpBar = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = RED, BorderSizePixel = 0, ZIndex = 2 }, barBack)

	local stopX = FRONT_X + (if isBoss then 0.1 else 0) + (info.id - 1) * ENEMY_GAP
	local view: EnemyView = { frame = frame, bar = hpBar, size = size }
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

-- Server events ----------------------------------------------------------------

local handlers: { [string]: (any) -> () } = {}

function handlers.WaveStart(data)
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
	if data.boss then
		local boss = data.enemies[1]
		local title = if boss and boss.name then string.upper(boss.name) else "BOSS"
		Hud.showWaveText(title .. "!", RED)
		shake(6, 0.4)
	else
		Hud.showWaveText("WAVE " .. tostring(data.wave), WHITE)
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
	projectile(data.dragon, view.frame, function()
		if not view.frame.Parent then
			return
		end
		view.bar.Size = UDim2.fromScale(data.hp / data.maxHp, 1)
		local text = shortNumber(data.damage) .. (if data.crit then "!" else "")
		popText(text, damageColor(data.element, data.crit), enemyTop(view), if data.crit then 1.4 else 1)
		wobble(view.frame, 12)
		tint(view.frame, Color3.fromRGB(255, 150, 150))
	end)
end

local function playSkill(data, fromGear: boolean)
	local member = squad[data.dragon]
	local def = member and Dragons.List[member.id]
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
	screenFlash(color)
	shake(if data.target == "Single" then 8 else 14, 0.5)
	lunge(member and member.sprite, 1.5)
	for _, hit in data.hits do
		local view = enemyViews[hit.id]
		if view then
			view.bar.Size = UDim2.fromScale(hit.hp / hit.maxHp, 1)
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
	task.delay(0.2, function() -- let the shot land first
		popText("+" .. shortNumber(data.gold), GOLD, enemyTop(view) - UDim2.fromScale(0, 0.04))
		for _, drop in data.drops or {} do
			if drop.kind == "egg" then
				popText(string.upper(drop.rarity) .. " EGG!", ENERGY, enemyTop(view) - UDim2.fromScale(0, 0.09), 1.3)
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
	end)
end

local function dragonHurt(hit, attackerId: number?)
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

function handlers.DragonHit(data)
	dragonHurt(data, data.id)
end

function handlers.BossSkill(data)
	showSkillBanner({ name = string.upper(data.name), by = "BOSS", target = data.target, color = RED })
	shake(10, 0.35)
	for _, hit in data.hits do
		dragonHurt(hit, data.id)
	end
end

function handlers.WaveCleared(data)
	if data.worldCleared then
		Hud.showWaveText("WORLD CLEARED! On to world " .. tostring(data.world), GOLD)
	else
		Hud.showWaveText("WAVE CLEARED!  +" .. shortNumber(data.gold) .. " Gold", GOLD)
	end
	marching = true
	Background.setMarching(not paused)
end

function handlers.TeamDown(data)
	Hud.showWaveText("Squad fainted! Back to wave " .. tostring(data.wave), RED)
end

function handlers.LevelUp(data)
	for i, d in data.team do
		updateCard(i, d.hp, d.maxHp, d.energy)
	end
	popText("LEVEL UP!", ENERGY, UDim2.fromScale(0.3, GROUND_Y - 0.22), 1.6)
end

-- (OfflineEarnings: the HUD shows its own welcome-back popup.)

function handlers.WaveRestart(_data)
	clearEnemies()
end

function handlers.Controls(data)
	Hud.setControls(data)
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
	if kind == "EggDropped" then
		Hud.showToast(string.upper(data.rarity) .. " egg found!")
	elseif kind == "EggHatched" and data.outcome ~= "new" then
		local def = Dragons.List[data.dragonId]
		local name = if def then def.displayName else data.dragonId
		Hud.showToast(if data.outcome == "star" then name .. " gained a star!" else name .. " became Dragon Essence")
	end
end)

remote:FireServer("Ready")
