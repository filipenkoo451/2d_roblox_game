--!strict
-- The HUD: top bar, controls, left menu, right panel, dragon cards, Summon,
-- wave text and the skill banner. Owned by the GUI area.
-- It reads player attributes itself; the battle view calls the functions at the
-- bottom for event-driven parts. Buttons only send requests (see Hud.init).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("CombatConfig"))
local PixelSprites = require(Shared:WaitForChild("PixelSprites"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))

local make, corner, label, panel, bar, shortNumber =
	UiKit.make, UiKit.corner, UiKit.label, UiKit.panel, UiKit.bar, UiKit.shortNumber
local WHITE, GOLD, RED, GREEN, ENERGY, PANEL =
	UiKit.WHITE, UiKit.GOLD, UiKit.RED, UiKit.GREEN, UiKit.ENERGY, UiKit.PANEL
local _ = RED
local _ = GREEN

local Hud = {}

-- Requests go to the server through this; set by Hud.init.
local sendFn: ((string, any) -> ())? = nil
local function send(kind: string, value: any?)
	if sendFn then
		sendFn(kind, value)
	end
end

local gui = make("ScreenGui", {
	Name = "HudGui",
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	DisplayOrder = 10,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, player:WaitForChild("PlayerGui"))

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
	send("SetPaused", not controlState.paused)
end)
speedButton.Activated:Connect(function()
	local speeds = Config.SPEEDS
	local index = table.find(speeds, controlState.speed) or 1
	send("SetSpeed", speeds[index % #speeds + 1])
end)
autoButton.Activated:Connect(function()
	send("SetAuto", not controlState.auto)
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
		send("Ultimate", i)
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


-- API for the battle view ------------------------------------------------------

function Hud.init(sender: (string, any) -> ())
	sendFn = sender
end

Hud.updateCard = updateCard
Hud.setControls = setControls
Hud.showWaveText = showWaveText
Hud.showSkillBanner = showSkillBanner
Hud.showToast = showToast

return Hud
