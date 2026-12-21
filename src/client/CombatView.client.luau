--!strict
-- Draws the 2D battle and the HUD, and plays the events the server sends.
-- Nothing here changes game state; buttons only send requests the server checks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("CombatConfig"))
local PixelSprites = require(Shared:WaitForChild("PixelSprites"))
local Background = require(script.Parent:WaitForChild("Background"))
local remote = ReplicatedStorage:WaitForChild("CombatEvent") :: RemoteEvent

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

local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 210, 60)
local RED = Color3.fromRGB(255, 80, 80)
local GREEN = Color3.fromRGB(90, 220, 110)
local ENERGY = Color3.fromRGB(110, 200, 255)
local PANEL = Color3.fromRGB(25, 25, 40)
local BAR_BACK = Color3.fromRGB(55, 55, 75)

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

local function panel(props: { [string]: any }, parent: Instance): Frame
	local base: { [string]: any } = { BackgroundColor3 = PANEL, BackgroundTransparency = 0.15, BorderSizePixel = 0 }
	for key, value in props do
		base[key] = value
	end
	local frame = make("Frame", base, parent)
	corner(frame, 10)
	return frame
end

local function bar(parent: Instance, position: UDim2, size: UDim2, color: Color3): Frame
	local back = make("Frame", { Position = position, Size = size, BackgroundColor3 = BAR_BACK, BorderSizePixel = 0 }, parent)
	corner(back, 4)
	local fill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BorderSizePixel = 0 }, back)
	corner(fill, 4)
	return fill
end

local function shortNumber(n: number): string
	if n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e3 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(n)
end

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

-- HUD: top bar ---------------------------------------------------------------

local topBar = panel({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 8),
	Size = UDim2.fromScale(0.62, 0.085),
	ZIndex = 20,
}, gui)
make("UIPadding", {
	PaddingLeft = UDim.new(0.02, 0),
	PaddingRight = UDim.new(0.02, 0),
	PaddingTop = UDim.new(0.12, 0),
	PaddingBottom = UDim.new(0.12, 0),
}, topBar)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0.02, 0),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, topBar)

local levelBox = make("Frame", { Size = UDim2.fromScale(0.27, 1), BackgroundTransparency = 1, LayoutOrder = 1 }, topBar)
local levelText = label({ Size = UDim2.fromScale(1, 0.55) }, levelBox)
local xpFill = bar(levelBox, UDim2.fromScale(0, 0.68), UDim2.fromScale(1, 0.28), ENERGY)

local waveBox = make("Frame", { Size = UDim2.fromScale(0.34, 1), BackgroundTransparency = 1, LayoutOrder = 2 }, topBar)
local waveText = label({ Size = UDim2.fromScale(1, 0.6) }, waveBox)
local bestText = label({
	Position = UDim2.fromScale(0, 0.62),
	Size = UDim2.fromScale(1, 0.38),
	TextColor3 = Color3.fromRGB(190, 190, 215),
}, waveBox)

local goldText = label({ Size = UDim2.fromScale(0.16, 0.65), TextColor3 = GOLD, LayoutOrder = 3 }, topBar)
local gemText = label({ Size = UDim2.fromScale(0.14, 0.65), TextColor3 = Color3.fromRGB(150, 230, 255), LayoutOrder = 4 }, topBar)

-- Controls under the top bar: pause, speed, auto.
local controls = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.085, 14),
	Size = UDim2.fromScale(0.24, 0.05),
	BackgroundTransparency = 1,
	ZIndex = 20,
}, gui)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0.03, 0),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, controls)

local function controlButton(text: string, order: number): TextButton
	local button = make("TextButton", {
		Size = UDim2.fromScale(0.3, 1),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Text = text,
		TextScaled = true,
		Font = Enum.Font.FredokaOne,
		TextColor3 = WHITE,
		LayoutOrder = order,
		AutoButtonColor = true,
	}, controls)
	corner(button, 8)
	make("UIPadding", { PaddingTop = UDim.new(0.15, 0), PaddingBottom = UDim.new(0.15, 0) }, button)
	return button
end

local pauseButton = controlButton("PAUSE", 1)
local speedButton = controlButton("1x", 2)
local autoButton = controlButton("AUTO", 3)

local controlState = { speed = 1, auto = true, paused = false }

pauseButton.Activated:Connect(function()
	remote:FireServer("SetPaused", not controlState.paused)
end)
speedButton.Activated:Connect(function()
	local speeds = Config.SPEEDS
	local index = table.find(speeds, controlState.speed) or 1
	remote:FireServer("SetSpeed", speeds[index % #speeds + 1])
end)
autoButton.Activated:Connect(function()
	remote:FireServer("SetAuto", not controlState.auto)
end)

-- Toast for menus that come in later build steps.
local toast = label({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.62),
	Size = UDim2.fromScale(0.4, 0.05),
	TextTransparency = 1,
	TextStrokeTransparency = 1,
	ZIndex = 30,
}, gui)
local toastToken = 0
local function showToast(text: string)
	toastToken += 1
	local token = toastToken
	toast.Text = text
	toast.TextTransparency = 0
	toast.TextStrokeTransparency = 0.3
	task.delay(1.4, function()
		if toastToken == token then
			TweenService:Create(toast, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

-- Left sidebar menu (design doc section 15). Only Play works in this slice.
local sidebar = make("Frame", {
	Position = UDim2.new(0, 8, 0.12, 0),
	Size = UDim2.fromScale(0.07, 0.62),
	BackgroundTransparency = 1,
	ZIndex = 20,
}, gui)
make("UIListLayout", { Padding = UDim.new(0.015, 0), SortOrder = Enum.SortOrder.LayoutOrder }, sidebar)
local MENU = {
	{ "Play", Color3.fromRGB(255, 120, 40) },
	{ "Dragons", Color3.fromRGB(205, 150, 70) },
	{ "Gear", Color3.fromRGB(150, 160, 190) },
	{ "Hatchery", Color3.fromRGB(240, 200, 120) },
	{ "Pets", Color3.fromRGB(240, 130, 180) },
	{ "Worlds", Color3.fromRGB(70, 200, 160) },
	{ "Shop", Color3.fromRGB(255, 210, 60) },
}
for i, item in MENU do
	local name, color = item[1], item[2]
	local button = make("TextButton", {
		Size = UDim2.fromScale(1, 0.13),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Text = "",
		LayoutOrder = i,
	}, sidebar)
	corner(button, 10)
	make("UIStroke", { Color = color, Thickness = if i == 1 then 3 else 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
	make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.14),
		Size = UDim2.fromScale(0.3, 0.3),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, button)
	label({ Position = UDim2.fromScale(0.05, 0.55), Size = UDim2.fromScale(0.9, 0.35), Text = name }, button)
	if name ~= "Play" then
		button.Activated:Connect(function()
			showToast(name .. " opens in a later update")
		end)
	end
end

-- Right side: players online and team stats.
local rightPanel = panel({
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0.12, 0),
	Size = UDim2.fromScale(0.15, 0.11),
	ZIndex = 20,
}, gui)
local onlineText = label({ Position = UDim2.fromScale(0.06, 0.08), Size = UDim2.fromScale(0.88, 0.38), TextXAlignment = Enum.TextXAlignment.Left }, rightPanel)
local powerText = label({
	Position = UDim2.fromScale(0.06, 0.54),
	Size = UDim2.fromScale(0.88, 0.36),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Color3.fromRGB(255, 170, 90),
}, rightPanel)

local function refreshOnline()
	onlineText.Text = "Online: " .. tostring(#Players:GetPlayers())
end
Players.PlayerAdded:Connect(refreshOnline)
Players.PlayerRemoving:Connect(function()
	task.defer(refreshOnline)
end)
refreshOnline()

local function refreshHud()
	local level = player:GetAttribute("Level") or 1
	local xp = player:GetAttribute("XP") or 0
	local needed = player:GetAttribute("XPNeeded") or 1
	levelText.Text = "Lv " .. tostring(level)
	xpFill.Size = UDim2.fromScale(math.clamp(xp / needed, 0, 1), 1)
	waveText.Text = "World 1 - Wave " .. tostring(player:GetAttribute("Wave") or 1)
	bestText.Text = "Best " .. tostring(player:GetAttribute("BestWave") or 1)
	goldText.Text = shortNumber(player:GetAttribute("Gold") or 0) .. " Gold"
	gemText.Text = shortNumber(player:GetAttribute("Gems") or 0) .. " Gems"
	local power = 0
	for i = 1, #Config.Team do
		power += Config.dragonStats(i, level).power
	end
	powerText.Text = "Team power: " .. shortNumber(power)
end
for _, name in { "Level", "XP", "XPNeeded", "Gold", "Gems", "Wave", "BestWave" } do
	player:GetAttributeChangedSignal(name):Connect(refreshHud)
end
refreshHud()

-- Bottom: friends boost, 4 dragon cards, Summon button ----------------------------

local friends = panel({
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 8, 1, -8),
	Size = UDim2.fromScale(0.11, 0.06),
	ZIndex = 20,
}, gui)
label({ Position = UDim2.fromScale(0.08, 0.15), Size = UDim2.fromScale(0.84, 0.7), Text = "Friends +0%" }, friends)

local summon = make("TextButton", {
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -8, 1, -8),
	Size = UDim2.fromScale(0.13, 0.11),
	BackgroundColor3 = Color3.fromRGB(255, 190, 40),
	BorderSizePixel = 0,
	Text = "SUMMON",
	TextScaled = true,
	Font = Enum.Font.FredokaOne,
	TextColor3 = Color3.fromRGB(90, 40, 0),
	ZIndex = 20,
}, gui)
corner(summon, 14)
make("UIStroke", { Color = Color3.fromRGB(255, 245, 200), Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, summon)
make("UIPadding", { PaddingTop = UDim.new(0.25, 0), PaddingBottom = UDim.new(0.25, 0) }, summon)
summon.Activated:Connect(function()
	showToast("The Summon Altar opens in a later update")
end)

local cardRow = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -8),
	Size = UDim2.fromScale(0.6, 0.15),
	BackgroundTransparency = 1,
	ZIndex = 20,
}, gui)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0.015, 0),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, cardRow)

type Card = { hp: Frame, hpText: TextLabel, energy: Frame, stroke: UIStroke, ready: TextLabel, portrait: CanvasGroup }
local cards: { Card } = {}
for i, def in Config.Team do
	local card = make("TextButton", {
		Size = UDim2.fromScale(0.235, 1),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = i,
	}, cardRow)
	corner(card, 10)
	local stroke = make("UIStroke", { Color = def.color, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)

	local portrait = PixelSprites.buildImage(def.name) or PixelSprites.build("Dragon", def.name)
	portrait.Position = UDim2.fromScale(0.04, 0.08)
	portrait.Size = UDim2.fromScale(1, 0.48)
	portrait.Parent = card
	label({
		Position = UDim2.fromScale(0.42, 0.08),
		Size = UDim2.fromScale(0.54, 0.24),
		Text = def.name,
		TextColor3 = def.color,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, card)
	label({
		Position = UDim2.fromScale(0.42, 0.33),
		Size = UDim2.fromScale(0.54, 0.17),
		Text = def.role,
		TextColor3 = Color3.fromRGB(180, 180, 205),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, card)
	local hp = bar(card, UDim2.fromScale(0.06, 0.6), UDim2.fromScale(0.88, 0.16), GREEN)
	local hpText = label({ Size = UDim2.fromScale(1, 1), ZIndex = 3 }, hp.Parent :: Instance)
	local energy = bar(card, UDim2.fromScale(0.06, 0.82), UDim2.fromScale(0.88, 0.09), ENERGY)
	local ready = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, -0.12),
		Size = UDim2.fromScale(0.9, 0.26),
		Text = "ULTIMATE!",
		TextColor3 = GOLD,
		TextStrokeTransparency = 0,
		Visible = false,
		ZIndex = 4,
	}, card)

	card.Activated:Connect(function()
		remote:FireServer("Ultimate", i)
	end)
	cards[i] = { hp = hp, hpText = hpText, energy = energy, stroke = stroke, ready = ready, portrait = portrait }
end

local cardMaxHp: { number } = {}
local function updateCard(i: number, hp: number?, maxHp: number?, energy: number?)
	local card = cards[i]
	if maxHp then
		cardMaxHp[i] = maxHp
	end
	if hp then
		card.hp.Size = UDim2.fromScale(math.clamp(hp / (cardMaxHp[i] or 1), 0, 1), 1)
		card.hpText.Text = shortNumber(hp)
		local down = hp <= 0
		card.portrait.GroupTransparency = if down then 0.6 else 0
		dragons[i].GroupTransparency = if down then 0.7 else 0
	end
	if energy then
		card.energy.Size = UDim2.fromScale(math.clamp(energy / Config.ENERGY_MAX, 0, 1), 1)
		local full = energy >= Config.ENERGY_MAX
		card.ready.Visible = full
		card.stroke.Thickness = if full then 4 else 1.5
	end
end

local function setControls(data)
	controlState = data
	pauseButton.Text = if data.paused then "PLAY" else "PAUSE"
	speedButton.Text = tostring(data.speed) .. "x"
	autoButton.BackgroundColor3 = if data.auto then Color3.fromRGB(40, 150, 80) else PANEL
end

-- Effects --------------------------------------------------------------------

local waveBanner = label({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.36),
	Size = UDim2.fromScale(0.55, 0.09),
	TextTransparency = 1,
	TextStrokeTransparency = 1,
	ZIndex = 25,
}, gui)
local waveToken = 0
local function showWaveText(text: string, color: Color3)
	waveToken += 1
	local token = waveToken
	waveBanner.Text = text
	waveBanner.TextColor3 = color
	waveBanner.TextTransparency = 0
	waveBanner.TextStrokeTransparency = 0
	waveBanner.Size = UDim2.fromScale(0.3, 0.05)
	TweenService:Create(waveBanner, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromScale(0.55, 0.09) }):Play()
	task.delay(1.2, function()
		if waveToken == token then
			TweenService:Create(waveBanner, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

-- Full-width skill banner that slides in on every ultimate (reference clip 1).
local skillBanner = make("Frame", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.fromScale(-1, 0.25),
	Size = UDim2.fromScale(1, 0.1),
	BorderSizePixel = 0,
	BackgroundColor3 = WHITE,
	ZIndex = 26,
}, gui)
local skillGradient = make("UIGradient", {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.1),
		NumberSequenceKeypoint.new(0.8, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	}),
}, skillBanner)
local skillName = label({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.06),
	Size = UDim2.fromScale(0.6, 0.6),
	TextStrokeTransparency = 0,
	ZIndex = 27,
}, skillBanner)
local skillInfo = label({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.66),
	Size = UDim2.fromScale(0.6, 0.3),
	TextStrokeTransparency = 0.2,
	ZIndex = 27,
}, skillBanner)
local skillToken = 0
local function showSkillBanner(index: number)
	local def = Config.Team[index]
	skillToken += 1
	local token = skillToken
	skillGradient.Color = ColorSequence.new(def.color)
	skillName.Text = def.ultimate.name
	skillInfo.Text = def.name .. "  |  " .. string.upper(def.ultimate.target)
	skillBanner.Position = UDim2.fromScale(-1, 0.25)
	TweenService:Create(skillBanner, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(0, 0.25),
	}):Play()
	task.delay(1.1, function()
		if skillToken == token then
			TweenService:Create(skillBanner, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.fromScale(1, 0.25),
			}):Play()
		end
	end)
end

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
