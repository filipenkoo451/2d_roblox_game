--!strict
-- Draws the 2D battle (background, dragons, enemies, effects) and plays the events
-- the server sends. The HUD lives in UI/Hud. Nothing here changes game state.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("CombatConfig"))
local PixelSprites = require(Shared:WaitForChild("PixelSprites"))
local Background = require(script.Parent:WaitForChild("Background"))
local UI = script.Parent:WaitForChild("UI")
local UiKit = require(UI:WaitForChild("UiKit"))
local Hud = require(UI:WaitForChild("Hud"))
local remote = ReplicatedStorage:WaitForChild("CombatEvent") :: RemoteEvent

local make, corner, label, shortNumber = UiKit.make, UiKit.corner, UiKit.label, UiKit.shortNumber
local WHITE, GOLD, RED, GREEN, ENERGY = UiKit.WHITE, UiKit.GOLD, UiKit.RED, UiKit.GREEN, UiKit.ENERGY

local GROUND_Y = 0.70
local DRAGON_SIZE = 0.16
local FRONT_X = 0.53 -- where the first enemy stops
local ENEMY_GAP = 0.065

-- Front to back, matching Config.Team order.
local TEAM_SPOTS = {
	{ x = 0.41, y = GROUND_Y + 0.05 },
	{ x = 0.33, y = GROUND_Y - 0.01 },
	{ x = 0.26, y = GROUND_Y + 0.06 },
	{ x = 0.18, y = GROUND_Y },
}

local ENEMY_LOOK = {
	Slime = { sprite = "Slime", palette = nil, size = 0.09, lift = 0, stop = 0 },
	Bat = { sprite = "Bat", palette = nil, size = 0.07, lift = 0.17, stop = 0 },
	SlimeKing = { sprite = "Slime", palette = "SlimeKing", size = 0.26, lift = 0, stop = 0.1 },
}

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
-- 0.21 of the screen height: the 128 px frame has ~99 px of dragon in it.
local IMAGE_HEIGHT = 0.21
local imageSprites: { GuiObject } = {}
local function fitImageSprites()
	local screenH = gui.AbsoluteSize.Y
	for _, sprite in imageSprites do
		local px = sprite:GetAttribute("PixelSize") :: number
		local wide = sprite:GetAttribute("WidthFactor") :: number
		local k = math.max(1, math.floor(screenH * IMAGE_HEIGHT / px + 0.5))
		sprite.Size = UDim2.fromOffset(px * k * wide, px * k)
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitImageSprites)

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

local function lunge(sprite: CanvasGroup, strength: number)
	local body = sprite:FindFirstChild("Body") :: ImageLabel?
	if not body then
		return
	end
	-- Squash back, then stretch forward, then settle.
	local rest = UDim2.fromScale(0.5, 1)
	local out = TweenService:Create(body, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(0.5 + 0.12 * strength, 1),
		Rotation = -6 * strength,
	})
	out.Completed:Connect(function()
		TweenService:Create(body, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = rest,
			Rotation = 0,
		}):Play()
	end)
	out:Play()
end

local function hitFlash(sprite: CanvasGroup)
	local body = sprite:FindFirstChild("Body") :: ImageLabel?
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

local dragons: { CanvasGroup } = {}
for i, def in Config.Team do
	local spot = TEAM_SPOTS[i]
	local image = PixelSprites.buildImage(def.name, 1.6)
	local sprite = image or PixelSprites.build("Dragon", def.name)
	sprite.AnchorPoint = Vector2.new(0.5, 1)
	sprite.Position = UDim2.fromScale(spot.x, spot.y)
	sprite.Size = UDim2.fromScale(1, DRAGON_SIZE)
	sprite.ZIndex = 10 - i -- front dragons draw on top
	sprite.Parent = stage
	dragons[i] = sprite
	if image then
		table.insert(imageSprites, image)
		breathe(image, 1.1)
	end
	TweenService:Create(
		sprite,
		TweenInfo.new(0.8 + i * 0.07, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Position = UDim2.fromScale(spot.x, spot.y - 0.012) }
	):Play()
end
fitImageSprites()


-- HUD hooks: the HUD owns the cards; the battle view fades fainted dragons.
Hud.init(function(kind, value)
	remote:FireServer(kind, value)
end)
local function updateCard(i: number, hp: number?, maxHp: number?, energy: number?)
	Hud.updateCard(i, hp, maxHp, energy)
	if hp then
		dragons[i].GroupTransparency = if hp <= 0 then 0.7 else 0
	end
end
local setControls, showWaveText, showSkillBanner = Hud.setControls, Hud.showWaveText, Hud.showSkillBanner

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

local function wobble(frame: GuiObject, angle: number)
	frame.Rotation = angle
	TweenService:Create(frame, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Rotation = 0 }):Play()
end

local function tint(sprite: CanvasGroup, color: Color3)
	sprite.GroupColor3 = color
	TweenService:Create(sprite, TweenInfo.new(0.2), { GroupColor3 = WHITE }):Play()
end

local function projectile(fromIndex: number, target: GuiObject, onHit: () -> ())
	local spot = TEAM_SPOTS[fromIndex]
	local ball = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(spot.x + 0.05, spot.y - DRAGON_SIZE * 0.6),
		Size = UDim2.fromScale(1, 0.025),
		BackgroundColor3 = Config.Team[fromIndex].color,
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

-- Enemies --------------------------------------------------------------------

type EnemyView = { frame: CanvasGroup, bar: Frame, size: number }
local enemyViews: { [number]: EnemyView } = {}

local function clearEnemies()
	for _, view in enemyViews do
		view.frame:Destroy()
	end
	table.clear(enemyViews)
end

local function spawnEnemy(info)
	local look = ENEMY_LOOK[info.kind] or ENEMY_LOOK.Slime
	local y = GROUND_Y + 0.03 - look.lift
	local frame = PixelSprites.build(look.sprite, look.palette)
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.fromScale(1.15, y)
	frame.Size = UDim2.fromScale(1, look.size)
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

	enemyViews[info.id] = { frame = frame, bar = hpBar, size = look.size }

	local stopX = FRONT_X + look.stop + (info.id - 1) * ENEMY_GAP
	task.delay(info.spawnIn, function()
		if frame.Parent then
			TweenService:Create(frame, TweenInfo.new(info.walkTime, Enum.EasingStyle.Linear), {
				Position = UDim2.fromScale(stopX, y),
			}):Play()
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
	Background.setMarching(false)
	for i, d in data.team do
		updateCard(i, d.hp, d.maxHp, d.energy)
	end
	for _, info in data.enemies do
		spawnEnemy(info)
	end
	if data.boss then
		showWaveText("BOSS WAVE " .. tostring(data.wave) .. "!", RED)
		shake(6, 0.4)
	else
		showWaveText("WAVE " .. tostring(data.wave), WHITE)
	end
end

function handlers.Hit(data)
	updateCard(data.dragon, nil, nil, data.energy)
	lunge(dragons[data.dragon], 1)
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
		popText(text, if data.crit then GOLD else WHITE, enemyTop(view), if data.crit then 1.4 else 1)
		wobble(view.frame, 12)
		tint(view.frame, Color3.fromRGB(255, 150, 150))
	end)
end

function handlers.Ultimate(data)
	local def = Config.Team[data.dragon]
	updateCard(data.dragon, nil, nil, 0)
	showSkillBanner(data.dragon)
	screenFlash(def.color)
	shake(if def.ultimate.target == "Single" then 8 else 14, 0.5)
	lunge(dragons[data.dragon], 1.5)
	for _, hit in data.hits do
		local view = enemyViews[hit.id]
		if view then
			view.bar.Size = UDim2.fromScale(hit.hp / hit.maxHp, 1)
			popText(shortNumber(hit.damage) .. "!", def.color, enemyTop(view), 2)
			wobble(view.frame, 20)
			tint(view.frame, def.color)
		end
	end
	if data.heals then
		for i, hp in data.heals do
			local spot = TEAM_SPOTS[i]
			updateCard(i, hp, nil, nil)
			if hp > 0 then
				popText("HEAL", GREEN, UDim2.fromScale(spot.x, spot.y - DRAGON_SIZE - 0.02), 1.2)
			end
		end
	end
end

function handlers.EnemyDied(data)
	local view = enemyViews[data.id]
	if not view then
		return
	end
	enemyViews[data.id] = nil
	task.delay(0.2, function() -- let the shot land first
		popText("+" .. shortNumber(data.gold), GOLD, enemyTop(view) - UDim2.fromScale(0, 0.04))
		TweenService:Create(view.frame, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
			Size = UDim2.fromScale(1, 0),
			GroupTransparency = 1,
		}):Play()
		task.delay(0.3, function()
			view.frame:Destroy()
		end)
	end)
end

function handlers.DragonHit(data)
	updateCard(data.dragon, data.hp, data.maxHp, data.energy)
	local spot = TEAM_SPOTS[data.dragon]
	popText("-" .. shortNumber(data.damage), RED, UDim2.fromScale(spot.x, spot.y - DRAGON_SIZE))
	if not hitFlash(dragons[data.dragon]) then
		wobble(dragons[data.dragon], -8)
		tint(dragons[data.dragon], Color3.fromRGB(255, 120, 120))
	end
	local view = enemyViews[data.id]
	if view then
		wobble(view.frame, -10) -- the attacker lunges
	end
end

function handlers.WaveCleared(data)
	showWaveText("WAVE CLEARED!  +" .. shortNumber(data.gold) .. " Gold", GOLD)
	Background.setMarching(true)
end

function handlers.TeamDown(data)
	showWaveText("Squad fainted! Back to wave " .. tostring(data.wave), RED)
end

function handlers.LevelUp(data)
	for i, d in data.team do
		updateCard(i, d.hp, d.maxHp, d.energy)
	end
	popText("LEVEL UP!", ENERGY, UDim2.fromScale(0.3, GROUND_Y - 0.22), 1.6)
end

function handlers.OfflineEarnings(data)
	local hours = math.floor(data.seconds / 3600)
	local minutes = math.floor((data.seconds % 3600) / 60)
	Hud.showToast(string.format("Welcome back! Away %dh %dm: +%s Gold", hours, minutes, shortNumber(data.gold)))
end

function handlers.Controls(data)
	setControls(data)
end

remote.OnClientEvent:Connect(function(kind: string, data)
	local handler = handlers[kind]
	if handler then
		handler(data)
	end
end)

remote:FireServer("Ready")

