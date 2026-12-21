--!strict
-- Draws the 2D battle and the HUD, and plays the events the server sends.
-- Nothing here changes game state; it only shows it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("CombatConfig"))
local PixelSprites = require(Shared:WaitForChild("PixelSprites"))
local remote = ReplicatedStorage:WaitForChild("CombatEvent") :: RemoteEvent

local GROUND_Y = 0.78
local DRAGON_X = 0.18
local FRONT_X = 0.34 -- where the first enemy stops
local ENEMY_GAP = 0.07

local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 210, 60)
local RED = Color3.fromRGB(255, 80, 80)
local PANEL = Color3.fromRGB(25, 25, 35)

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className) :: any
	for key, value in props do
		inst[key] = value
	end
	inst.Parent = parent
	return inst
end

local function corner(parent: Instance, radius: number?)
	make("UICorner", { CornerRadius = UDim.new(0, radius or 8) }, parent)
end

local function label(props: { [string]: any }, parent: Instance): TextLabel
	local base: { [string]: any } = {
		BackgroundTransparency = 1,
		TextScaled = true,
		Font = Enum.Font.FredokaOne,
		TextColor3 = WHITE,
		TextStrokeTransparency = 0.4,
	}
	for key, value in props do
		base[key] = value
	end
	return make("TextLabel", base, parent)
end

local function shortNumber(n: number): string
	if n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e3 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(n)
end

-- Scene --------------------------------------------------------------------

local gui = make("ScreenGui", {
	Name = "GameGui",
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, player:WaitForChild("PlayerGui"))

local sky = make("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundColor3 = WHITE }, gui)
make("UIGradient", {
	Color = ColorSequence.new(Color3.fromRGB(90, 150, 230), Color3.fromRGB(200, 230, 255)),
	Rotation = 90,
}, sky)

local ground = make("Frame", {
	Position = UDim2.fromScale(0, GROUND_Y),
	Size = UDim2.fromScale(1, 1 - GROUND_Y),
	BackgroundColor3 = Color3.fromRGB(95, 165, 75),
	BorderSizePixel = 0,
}, gui)
make("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = Color3.fromRGB(60, 120, 50), BorderSizePixel = 0 }, ground)

local stage = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)

local dragon = PixelSprites.build("Dragon")
dragon.AnchorPoint = Vector2.new(0.5, 1)
dragon.Position = UDim2.fromScale(DRAGON_X, GROUND_Y)
dragon.Size = UDim2.fromScale(1, 0.2)
dragon.Parent = stage

-- Idle bob (position); hit reactions use Rotation so the two never fight.
TweenService:Create(
	dragon,
	TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
	{ Position = UDim2.fromScale(DRAGON_X, GROUND_Y - 0.015) }
):Play()

-- HUD ------------------------------------------------------------------------

local topBar = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 10),
	Size = UDim2.fromScale(0.62, 0.09),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
}, gui)
corner(topBar, 12)
make("UIPadding", {
	PaddingLeft = UDim.new(0.02, 0),
	PaddingRight = UDim.new(0.02, 0),
	PaddingTop = UDim.new(0.1, 0),
	PaddingBottom = UDim.new(0.1, 0),
}, topBar)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0.02, 0),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, topBar)

local levelBox = make("Frame", { Size = UDim2.fromScale(0.3, 1), BackgroundTransparency = 1, LayoutOrder = 1 }, topBar)
local levelText = label({ Size = UDim2.fromScale(1, 0.55) }, levelBox)
local xpBack = make("Frame", {
	Position = UDim2.fromScale(0, 0.68),
	Size = UDim2.fromScale(1, 0.28),
	BackgroundColor3 = Color3.fromRGB(60, 60, 75),
	BorderSizePixel = 0,
}, levelBox)
corner(xpBack, 4)
local xpFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(110, 200, 255), BorderSizePixel = 0 }, xpBack)
corner(xpFill, 4)

local waveBox = make("Frame", { Size = UDim2.fromScale(0.36, 1), BackgroundTransparency = 1, LayoutOrder = 2 }, topBar)
local waveText = label({ Size = UDim2.fromScale(1, 0.6) }, waveBox)
local bestText = label({
	Position = UDim2.fromScale(0, 0.62),
	Size = UDim2.fromScale(1, 0.38),
	TextColor3 = Color3.fromRGB(190, 190, 210),
}, waveBox)

local goldText = label({ Size = UDim2.fromScale(0.28, 0.7), TextColor3 = GOLD, LayoutOrder = 3 }, topBar)

-- Dragon card, bottom left.
local card = make("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0.02, 0, 1, -10),
	Size = UDim2.fromScale(0.24, 0.13),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
}, gui)
corner(card, 12)
local portrait = PixelSprites.build("Dragon")
portrait.AnchorPoint = Vector2.new(0, 0.5)
portrait.Position = UDim2.fromScale(0.04, 0.5)
portrait.Size = UDim2.fromScale(1, 0.75)
portrait.Parent = card
label({
	Position = UDim2.fromScale(0.36, 0.1),
	Size = UDim2.fromScale(0.6, 0.38),
	Text = Config.Dragon.name .. " - " .. Config.Dragon.element,
	TextXAlignment = Enum.TextXAlignment.Left,
}, card)
local hpBack = make("Frame", {
	Position = UDim2.fromScale(0.36, 0.56),
	Size = UDim2.fromScale(0.58, 0.3),
	BackgroundColor3 = Color3.fromRGB(60, 60, 75),
	BorderSizePixel = 0,
}, card)
corner(hpBack, 4)
local hpFill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(90, 220, 110), BorderSizePixel = 0 }, hpBack)
corner(hpFill, 4)
local hpText = label({ Size = UDim2.fromScale(1, 1), ZIndex = 2 }, hpBack)

local banner = label({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.32),
	Size = UDim2.fromScale(0.6, 0.1),
	TextTransparency = 1,
	TextStrokeTransparency = 1,
	ZIndex = 10,
}, gui)

local function refreshHud()
	local level = player:GetAttribute("Level") or 1
	local xp = player:GetAttribute("XP") or 0
	local needed = player:GetAttribute("XPNeeded") or 1
	levelText.Text = "Lv " .. tostring(level)
	xpFill.Size = UDim2.fromScale(math.clamp(xp / needed, 0, 1), 1)
	waveText.Text = "World 1 - Wave " .. tostring(player:GetAttribute("Wave") or 1)
	bestText.Text = "Best " .. tostring(player:GetAttribute("BestWave") or 1)
	goldText.Text = shortNumber(player:GetAttribute("Gold") or 0) .. " Gold"
end

for _, name in { "Level", "XP", "XPNeeded", "Gold", "Wave", "BestWave" } do
	player:GetAttributeChangedSignal(name):Connect(refreshHud)
end
refreshHud()

local function setDragonHp(hp: number, maxHp: number)
	hpFill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
	hpText.Text = string.format("%d / %d", hp, maxHp)
end

-- Effects --------------------------------------------------------------------

local bannerToken = 0
local function showBanner(text: string, color: Color3)
	bannerToken += 1
	local token = bannerToken
	banner.Text = text
	banner.TextColor3 = color
	banner.TextTransparency = 0
	banner.TextStrokeTransparency = 0
	banner.Size = UDim2.fromScale(0.3, 0.05)
	TweenService:Create(banner, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromScale(0.6, 0.1) }):Play()
	task.delay(1.2, function()
		if bannerToken == token then
			TweenService:Create(banner, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

local function popText(text: string, color: Color3, position: UDim2, big: boolean?)
	local size = if big then UDim2.fromScale(0.16, 0.08) else UDim2.fromScale(0.12, 0.055)
	local pop = label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = position,
		Size = size,
		Text = text,
		TextColor3 = color,
		TextStrokeTransparency = 0.1,
		ZIndex = 5,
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

local function fireball(target: GuiObject, onHit: () -> ())
	local ball = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(DRAGON_X + 0.06, GROUND_Y - 0.13),
		Size = UDim2.fromScale(1, 0.03),
		BackgroundColor3 = Color3.fromRGB(255, 150, 40),
		BorderSizePixel = 0,
		ZIndex = 4,
	}, stage)
	make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, ball)
	corner(ball, 100)
	local tween = TweenService:Create(ball, TweenInfo.new(0.15, Enum.EasingStyle.Linear), {
		Position = target.Position - UDim2.fromScale(0, 0.05),
	})
	tween.Completed:Connect(function()
		ball:Destroy()
		onHit()
	end)
	tween:Play()
end

-- Enemies --------------------------------------------------------------------

type EnemyView = { frame: Frame, bar: Frame }
local enemyViews: { [number]: EnemyView } = {}

local function clearEnemies()
	for _, view in enemyViews do
		view.frame:Destroy()
	end
	table.clear(enemyViews)
end

local function spawnEnemy(info)
	local frame = PixelSprites.build("Slime")
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.fromScale(1.1, GROUND_Y)
	frame.Size = UDim2.fromScale(1, 0.1)
	frame.Parent = stage

	local barBack = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -4),
		Size = UDim2.new(1, 0, 0, 6),
		BackgroundColor3 = Color3.fromRGB(40, 40, 40),
		BorderSizePixel = 0,
	}, frame)
	local bar = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = RED, BorderSizePixel = 0 }, barBack)

	enemyViews[info.id] = { frame = frame, bar = bar }

	local stopX = FRONT_X + (info.id - 1) * ENEMY_GAP
	task.delay(info.spawnIn, function()
		if frame.Parent then
			TweenService:Create(frame, TweenInfo.new(info.walkTime, Enum.EasingStyle.Linear), {
				Position = UDim2.fromScale(stopX, GROUND_Y),
			}):Play()
		end
	end)
end

-- Server events ----------------------------------------------------------------

local handlers = {}

function handlers.WaveStart(data)
	clearEnemies()
	setDragonHp(data.dragonHp, data.dragonMaxHp)
	for _, info in data.enemies do
		spawnEnemy(info)
	end
	showBanner("WAVE " .. tostring(data.wave), WHITE)
end

function handlers.Hit(data)
	local view = enemyViews[data.id]
	if not view then
		return
	end
	fireball(view.frame, function()
		if not view.frame.Parent then
			return
		end
		view.bar.Size = UDim2.fromScale(data.hp / data.maxHp, 1)
		local text = tostring(data.damage) .. (if data.crit then "!" else "")
		popText(text, if data.crit then GOLD else WHITE, view.frame.Position - UDim2.fromScale(0, 0.11), data.crit)
		wobble(view.frame, 12)
	end)
end

function handlers.EnemyDied(data)
	local view = enemyViews[data.id]
	if not view then
		return
	end
	enemyViews[data.id] = nil
	task.delay(0.2, function() -- let the fireball land first
		popText("+" .. tostring(data.gold), GOLD, view.frame.Position - UDim2.fromScale(0, 0.16))
		TweenService:Create(view.frame, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
			Size = UDim2.fromScale(1, 0),
		}):Play()
		task.delay(0.3, function()
			view.frame:Destroy()
		end)
	end)
end

function handlers.DragonHit(data)
	setDragonHp(data.hp, data.maxHp)
	popText("-" .. tostring(data.damage), RED, UDim2.fromScale(DRAGON_X, GROUND_Y - 0.2))
	wobble(dragon, -8)
end

function handlers.WaveCleared(data)
	showBanner("WAVE CLEARED!  +" .. shortNumber(data.gold) .. " Gold", GOLD)
end

function handlers.DragonDown(data)
	showBanner(Config.Dragon.name .. " fainted! Back to wave " .. tostring(data.wave), RED)
end

function handlers.LevelUp(data)
	setDragonHp(data.dragonHp, data.dragonMaxHp)
	popText("LEVEL UP!", Color3.fromRGB(110, 200, 255), UDim2.fromScale(DRAGON_X, GROUND_Y - 0.26), true)
end

remote.OnClientEvent:Connect(function(kind: string, data)
	local handler = handlers[kind]
	if handler then
		handler(data)
	end
end)

remote:FireServer("Ready")
