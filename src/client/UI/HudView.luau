--!strict
-- The always-on screen: level, wave, currencies, battle controls, menu tiles, squad cards,
-- Summon button, skill banner and wave messages.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Season = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Season"))
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local Context = require(script.Parent:WaitForChild("Context"))
local Format = require(script.Parent:WaitForChild("Format"))
local Guide = require(script.Parent:WaitForChild("Guide"))
local Parts = require(script.Parent:WaitForChild("Parts"))
local Winter = require(script.Parent:WaitForChild("Winter"))
local Tour = require(script.Parent:WaitForChild("Tour"))
local Types = require(script.Parent:WaitForChild("Types"))

local C = Theme.Colors
local HudView = {}
local RIBBON_Y = 82
-- The menus open one by one, each once it has something to do. Best wave of World 1 that opens it;
-- `opened` below lists what opens one earlier. The tour shows Dragons, Gear and Eggs, so those
-- three are there from the start.
local OPENS_AT = { Dragons = 0, Shop = 5, Eggs = 0, Gear = 0, Codex = 10, Worlds = 10, Summon = 11, WorldBoss = 10, Pets = 15, Bosses = 20, Ranks = 20, Season = 10 } :: { [string]: number }
local SMALL_PLATE = { ImageTransparency = Theme.SeeThrough.plate } -- no panel lies under these
local everOpened: { [string]: boolean } = {} -- a menu that opened once stays, also after its last egg hatched
local EFFECT_ICONS = { Slow = "slow", Weaken = "weaken", Stun = "stun", Burn = "fire" } :: { [string]: string }

export type Hud = {
	refresh: (changed: { [string]: boolean }?) -> (),
	setActiveMenu: (string?) -> (),
	setFighter: (index: number, fighter: Types.Fighter) -> (),
	showSkill: (skill: string, dragon: string, target: string, color: Color3, art: string?, element: string?) -> (),
	showWave: (text: string, color: Color3?) -> (),
	toast: (text: string, color: Color3?) -> (),
	setEffects: (index: number, effects: { string }) -> (),
	showWarning: (warning: Types.SkillWarning?) -> (),
	setFightTimer: (seconds: number?) -> (), -- real seconds left in a world boss fight
	setBossHealth: (share: number?) -> (), -- 1 to 0; nil when no boss is fighting
	hush: (seconds: number, always: boolean?) -> (), -- hides the tutorial hint for a moment
	isOpen: (id: string) -> boolean, -- whether a menu has something for this player yet
	spot: (id: string) -> Tour.Spot, -- where a menu button is, or "Card": the first dragon card
	setSurprise: (arts: { [string]: any }) -> (), -- dragons whose hatch scene is still to come: no card yet
}

local MENU = {
	{ id = "Dragons", label = "TEAM", icon = "dragon", color = C.red },
	{ id = "Gear", label = "GEAR", icon = "helmet", color = C.blue },
	{ id = "Eggs", label = "EGGS", icon = "egg_nest", color = C.orange },
	{ id = "Pets", label = "PETS", icon = "pet", color = C.green },
	{ id = "Worlds", label = "WORLD", icon = "map", color = C.teal },
	{ id = "Shop", label = "SHOP", icon = "shop", color = C.pink },
}

local function all(): { [string]: boolean }
	return setmetatable({}, {
		__index = function()
			return true
		end,
	}) :: any
end

function HudView.build(ctx: Context.Context, root: Frame, canvas: Vector2, topLeft: number, topBottom: number): Hud
	local kit, state = ctx.kit, ctx.store.state
	local W, H = canvas.X, canvas.Y
	local roomy = W >= 760

	-- Top row: level, wave, currencies ---------------------------------------------
	local rightW = 178
	local levelW = 124
	local waveW = math.min(190, W - topLeft - levelW - rightW - 16)
	local levelPlate = kit:image(root, "plate", topLeft, 3, levelW, 40)
	local levelText = kit:text(levelPlate, "", 8, 8, 108, 9, { color = C.gold, fit = true })
	local xpBar = kit:bar(levelPlate, 7, 20, levelW - 14, 14, C.xp, true)

	local waveX = math.max(topLeft + levelW + 6, (W - waveW) / 2)
	if waveX + waveW > W - rightW - 8 then
		waveX = topLeft + levelW + 6
	end
	local wavePlate = kit:image(root, "plate", waveX, 3, waveW, 40)
	local waveText = kit:text(wavePlate, "", 4, 6, waveW - 8, 17, { size = 2, align = "center", color = C.gold, outline = true, fit = true })
	local bestText = kit:text(wavePlate, "", 6, 26, waveW - 12, 8, { align = "center", color = C.muted, fit = true })
	-- A boss's health takes the place of that line: up here nothing ever covers it.
	local bossBar = kit:bar(wavePlate, 8, 23, waveW - 16, 13, C.bad, true)
	bossBar.root.Visible = false

	local moneyPlate = kit:image(root, "plate", 0, 0, rightW, 40, nil, { AnchorPoint = Vector2.new(1, 0), Position = kit:at(1, -4, 0, 3) })
	kit:image(moneyPlate, "coin", 5, 12, 15, 15)
	local goldText = kit:text(moneyPlate, "", 22, 16, 48, 9, { color = C.gold, fit = true }) -- room for 6 letters
	kit:image(moneyPlate, "gem", 73, 12, 15, 15)
	local gemText = kit:text(moneyPlate, "", 90, 16, 46, 9, { color = C.gem, fit = true })
	local plus = kit:button(moneyPlate, 0, 0, 36, 32, {
		color = C.green,
		onTap = function()
			ctx.open("Shop", "Gems")
		end,
	}, { AnchorPoint = Vector2.new(1, 0), Position = kit:at(1, -4, 0, 4), Name = "BuyGems" })
	kit:icon(plus.root, "plus", 14, 10)

	-- Battle controls ----------------------------------------------------------------
	local controlX = waveX + waveW / 2 - 95
	local pause = kit:button(root, controlX, 45, 62, 34, {
		text = "PAUSE",
		onTap = function()
			ctx.act("setPaused", not state.controls.paused)
		end,
	})
	local speed = kit:button(root, controlX + 64, 45, 62, 34, {
		text = "1X",
		icon = "fast",
		color = C.blue,
		onTap = function()
			ctx.act("setSpeed")
		end,
	})
	local auto = kit:button(root, controlX + 128, 45, 62, 34, {
		text = "AUTO",
		color = C.green,
		onTap = function()
			ctx.act("setAuto", not state.controls.auto)
		end,
	})

	local settings = kit:button(root, controlX + 192, 45, 34, 34, {
		onTap = function()
			ctx.open("Settings")
		end,
	}, { Name = "Settings" })
	kit:image(settings.root, "cog", 7, 5, 20, 20)

	-- Right side: squad power, players, world boss -------------------------------------
	local side = kit:box(root, 0, 0, 130, 128, { AnchorPoint = Vector2.new(1, 0), Position = kit:at(1, -4, 0, 45) })
	local powerPlate = kit:image(side, "card", 0, 0, 130, 20, nil, SMALL_PLATE)
	kit:image(powerPlate, "swords", 3, 2, 16, 16)
	local powerText = kit:text(powerPlate, "", 22, 6, 102, 9, { color = C.orange, align = "right", fit = true })
	local socialPlate = kit:image(side, "card", 0, 22, 130, 20, nil, SMALL_PLATE)
	local onlineText = kit:text(socialPlate, "", 7, 6, 116, 9, { color = C.white })
	local bossPlate = kit:tap(side, "button", 0, 44, 130, 32, C.red, function()
		ctx.toggle("WorldBoss")
	end, { Name = "WorldBoss" })
	local bossDot = kit:icon(bossPlate, "dot", 122, -2)
	kit:text(bossPlate, "WORLD BOSS", 0, 5, 130, 8, { align = "center", outline = true })
	local bossText = kit:text(bossPlate, "", 0, 16, 130, 8, { align = "center", color = C.gold })

	-- Menu tiles -----------------------------------------------------------------------
	local tileTop = math.max(topBottom, 45)
	local step = math.min(50, math.floor((H - tileTop - 4) / #MENU))
	local tiles: { [string]: { root: ImageButton, dot: ImageLabel, mark: ImageLabel } } = {}
	local tileY: { [string]: number } = {}
	local function addTile(parent: Instance, id: string, label: string, icon: string, color: Color3, x: number, y: number)
		local tile = kit:tap(parent, "tile", x, y, 44, step - 2, color, function()
			ctx.toggle(id)
		end, { Name = id })
		-- Icon and label are one group with the same room above and below. The icon gets smaller on low screens.
		local size = math.min(28, step - 22)
		local top = math.floor((step - 4 - size - 9) / 2) + 1
		local nudge = Theme.IconNudge[icon] or Vector2.zero
		kit:image(tile, icon, (44 - size) / 2 + nudge.X, top + nudge.Y, size, size)
		kit:text(tile, label, 0, top + size + 1, 44, 8, { size = 0.875, align = "center", outline = true }, { ZIndex = 2 }) -- above the mark of the open menu
		local mark = kit:image(tile, "select", -1, -1, 46, step)
		mark.Visible = false
		local dot = kit:icon(tile, "dot", 37, -2)
		tiles[id] = { root = tile, dot = dot, mark = mark }
	end
	-- Two more menus under the world boss; each hides until the server runs it.
	addTile(side, "Quests", "QUEST", "scroll", C.teal, 39, 78)
	addTile(side, "Bosses", "BOSS", "trophy", C.amber, 86, 78)
	addTile(side, "Codex", "CODEX", "book", C.pink, 39, 78)
	addTile(side, "Season", "EVENT", "cane", C.green, -8, 78)
	Winter.tile(kit.k, tiles.Season)
	addTile(side, "Ranks", "RANKS", "crown", C.blue, 86, 78)
	for i, item in MENU do
		tileY[item.id] = tileTop + (i - 1) * step
		addTile(root, item.id, item.label, item.icon, item.color, 3, tileY[item.id])
	end

	-- Bottom row: friends, squad cards, Summon -------------------------------------------
	local summonW = 104
	local cardW, cardH = 104, 56
	local cardsW = 4 * (cardW + 3) - 3
	local cardsX = math.min((W - cardsW) / 2, W - summonW - 8 - cardsW)
	local friends = kit:image(root, "card", 0, 0, 62, 28, nil, { AnchorPoint = Vector2.new(0, 1), Position = kit:at(0, 51, 1, -4), ImageTransparency = Theme.SeeThrough.plate })
	kit:text(friends, "FRIEND", 0, 5, 62, 8, { align = "center", color = C.muted })
	local friendsText = kit:text(friends, "", 0, 15, 62, 8, { align = "center", color = C.good })
	friends.Visible = cardsX >= 116

	type Card = { skill: ImageLabel, skillText: TextLabel, effects: { ImageLabel }, root: ImageButton, name: TextLabel, level: TextLabel, hp: any, energy: any, ready: ImageLabel, readyText: TextLabel, dim: Frame, picture: ImageLabel, draw: (string, string, boolean?, number?) -> () }
	local cards: { Card } = {}
	for i = 1, 4 do
		local card = kit:tap(root, "slot", 0, 0, cardW, cardH, C.main, function()
			ctx.act("ultimate", i)
		end, { AnchorPoint = Vector2.new(0, 1), Position = kit:at(0, cardsX + (i - 1) * (cardW + 3), 1, -4) })
		local picture, draw = kit:dragon(card, 5, 16, 35, "bust")
		local name = kit:text(card, "", 4, 5, cardW - 7, 9)
		local level = kit:text(card, "", 44, 16, 54, 8, { color = C.gold, fit = true })
		local hp = kit:bar(card, 43, 26, 56, 14, C.hp, true)
		local energy = kit:bar(card, 43, 42, 56, 8, C.energy)
		local dim = kit:box(card, 4, 4, cardW - 8, cardH - 8, { BackgroundTransparency = 0.45, BackgroundColor3 = C.ink, Visible = false })
		local ready = kit:image(card, "select", -2, -2, cardW + 4, cardH + 4)
		ready.Visible = false
		local readyText = kit:text(card, "ULTIMATE!", 0, -12, cardW, 9, { align = "center", color = C.gold, outline = true })
		readyText.Visible = false
		-- Slow, Burn and so on take the place of the level while they last.
		local effects = {}
		for n = 1, 4 do
			effects[n] = kit:image(card, "slow", 43 + (n - 1) * 14, 13, 14, 14)
			effects[n].Visible = false
		end
		-- What it just did, right above the card: never over the fight.
		local skill = kit:image(card, "pill", 0, 0, cardW, 17, C.main, { AnchorPoint = Vector2.new(0.5, 1), Position = kit:at(0.5, 0, 0, -13), Visible = false, ZIndex = 4, Name = "Skill" })
		local skillText = kit:text(skill, "", 0, 0, cardW - 4, 27, { align = "center", outline = true, wrap = true }, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		cards[i] = { skill = skill, skillText = skillText, effects = effects, root = card, name = name, level = level, hp = hp, energy = energy, ready = ready, readyText = readyText, dim = dim, picture = picture, draw = draw }
	end

	local summon = kit:button(root, 0, 0, summonW, cardH, {
		color = C.amber,
		onTap = function()
			ctx.toggle("Summon")
		end,
	}, { AnchorPoint = Vector2.new(1, 1), Position = kit:at(1, -4, 1, -4), Name = "Summon" })
	local summonOrb = kit:image(summon.root, "orb", 37, 4, 30, 30)
	kit:text(summon.root, "SUMMON", 0, 36, summonW, 10, { align = "center", outline = true })
	-- Until the first boss is beaten the button is there, but locked. A tap shows what is coming.
	local summonLock = kit:box(summon.root, 0, 0, summonW, cardH, { Visible = false })
	kit:icon(summonLock, "lock", 47, 8, 1)
	kit:text(summonLock, "BEAT BOSS 10", 0, 24, summonW, 9, { align = "center", color = C.gold, outline = true })
	local summonMark = kit:image(summon.root, "select", -1, -1, summonW + 2, cardH + 2)
	summonMark.Visible = false
	tiles.Summon = { root = summon.root, dot = kit:icon(summon.root, "dot", summonW - 7, -2), mark = summonMark }

	-- The limited pack, right above Summon: gone once it is bought or over.
	local offerH = 48
	-- On low phones the menu tiles end right above it: no room for a dragon that looks over the edge.
	local tight = H - 4 - cardH - 5 - offerH - 13 < 45 + 78 + 51 + 48
	local offerY = if tight then -5 else -12
	local offer = kit:tap(root, "button", 0, 0, summonW, offerH, C.red, function()
		ctx.open("Shop", "Packs")
	end, { AnchorPoint = Vector2.new(1, 1), Position = kit:at(1, -4, 1, -4 - cardH - 5), Name = "Offer", Visible = false })
	local offerFace = kit:box(offer, 3, 3, summonW - 6, offerH - 9, { ClipsDescendants = true })
	local offerRays = kit:image(offerFace, "rays", 0, 0, 120, 120, C.gold, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.24, 0.5), ImageTransparency = 0.35 })
	local offerPicture, drawOffer = kit:dragon(offer, 1, offerY, if tight then 48 else 54, "bust", { ZIndex = 2 })
	local offerName = kit:text(offer, "", 52, 5, 50, 22, { align = "center", outline = true, wrap = true }, { ZIndex = 3 })
	local offerTime = kit:text(offer, "", 50, 30, 52, 8, { align = "center", color = C.gold, outline = true, fit = true }, { ZIndex = 3 })
	local offerFrame = kit:image(offer, "select", -1, -1, summonW + 2, offerH + 2, C.gold, { ZIndex = 4 })
	local offerSave = kit:image(offer, "pill", summonW - 68, -12, 70, 15, C.green, { ZIndex = 5 })
	local offerSaveText = kit:text(offerSave, "", 0, 0, 70, 15, { align = "center", outline = true })
	local offerKey: string? = nil
	if not GuiService.ReducedMotionEnabled then
		TweenService:Create(offerRays, TweenInfo.new(14, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
		TweenService:Create(offerFrame, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { ImageTransparency = 0.7 }):Play()
		TweenService:Create(offerPicture, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Position = kit:at(0, 1, 0, offerY + (if tight then 2 else -3)) }):Play()
	end

	-- After a loss the squad repeats an easier wave. The wave plate says until when.
	local retry = kit:button(root, controlX + 40, 78, 146, 26, {
		color = C.orange,
		onTap = function()
			ctx.act("retryWave")
		end,
	}, { Name = "Retry", Visible = false })

	-- Messages -----------------------------------------------------------------------------
	-- The ribbon slides between the menu tiles and the plates on the right.
	side.ZIndex = 6
	local ribbonLane = kit:box(root, 0, 0, 0, 0, { Size = UDim2.new(1, -kit:px(51 + 138), 0, kit:px(46)), Position = kit:at(0, 51, 0, RIBBON_Y), ClipsDescendants = true, ZIndex = 5 })
	local ribbon = kit:image(ribbonLane, "ribbon", 0, 0, 10, 46, C.blue, { Size = UDim2.new(1, 0, 0, kit:px(46)), Position = kit:at(-1, 0, 0, 0), Visible = false })
	local ribbonPicture, drawRibbon = kit:dragon(ribbon, 6, 3, 40, "bust")
	local skillText = kit:text(ribbon, "", 0, 8, 10, 18, { size = 2, align = "center", outline = true })
	skillText.Size = UDim2.new(1, 0, 0, kit:px(18))
	local skillInfo = kit:text(ribbon, "", 0, 29, 10, 9, { align = "center", outline = true })
	skillInfo.Size = UDim2.new(1, 0, 0, kit:px(9))

	local function message(y: number, size: number): TextLabel
		return kit:text(root, "", 0, y, 10, size * 8 + 4, { size = size, align = "center", outline = true }, {
			Size = UDim2.new(1, 0, 0, kit:px(size * 8 + 4)),
			Visible = false,
			ZIndex = 6,
		})
	end
	local waveMessage = message(RIBBON_Y + 54, 2)
	-- On its own plate, so it stays readable over an open window.
	local toastPlate = kit:image(root, "pill", 0, 0, 40, 26, C.main, { AnchorPoint = Vector2.new(0.5, 0), Position = kit:at(0.5, 0, 0, RIBBON_Y + 74), Visible = false, ZIndex = 5 })
	local toastText = kit:text(toastPlate, "", 0, 0, 0, 0, { align = "center", outline = true }, { Size = UDim2.fromScale(1, 1) })

	-- A big boss skill on its way: what it is, who it hits and how long is left.
	local warnPlate = kit:image(root, "ribbon", 0, 0, 324, 46, C.bad, { AnchorPoint = Vector2.new(0.5, 0), Position = kit:at(0.5, 0, 0, RIBBON_Y), Visible = false, ZIndex = 5, Name = "Warning" })
	local warnIcon = kit:image(warnPlate, "warn", 8, 7, 32, 32)
	local warnName = kit:text(warnPlate, "", 48, 8, 210, 9, { color = C.gold, outline = true })
	local warnTarget = kit:text(warnPlate, "", 48, 19, 210, 9, { outline = true })
	local warnBar = kit:bar(warnPlate, 48, 31, 210, 8, C.gold)
	local warnTime = kit:text(warnPlate, "", 262, 15, 54, 18, { size = 2, align = "center", outline = true })
	local warnToken = 0

	-- Shows a label, then hides it unless a newer message took its place.
	local tokens: { [Instance]: number } = {}
	local function flash(target: GuiObject, seconds: number, onEnd: (() -> ())?)
		local token = (tokens[target] or 0) + 1
		tokens[target] = token
		target.Visible = true
		task.delay(seconds, function()
			if tokens[target] == token and target.Parent then
				if onEnd then
					onEnd()
				else
					target.Visible = false
				end
			end
		end)
	end

	-- Tutorial guide -------------------------------------------------------------------------
	local activeMenu: string? = nil
	local guide, hushGuide = Guide.build(ctx, root, {
		menu = function(id)
			if id == "Summon" then
				return { root = summon.root :: GuiObject, w = summonW, h = cardH, side = "top", x = W - 236, y = H - cardH - 50, rest = true }
			end
			local y = tileY[id]
			return if y then { root = tiles[id].root :: GuiObject, w = 44, h = step - 2, side = "right", x = 88, y = y + 6 } else nil
		end,
		readyCard = function()
			for i, card in cards do
				if card.root.Visible and card.ready.Visible then
					return { root = card.root :: GuiObject, w = cardW, h = cardH, side = "top", x = math.min(cardsX + (i - 1) * (cardW + 3), W - 236), y = H - cardH - 50 }
				end
			end
			return nil
		end,
		restX = 52,
		restY = tileTop,
		maxWidth = math.clamp(controlX - 58, 180, 232),
		bannerBottom = RIBBON_Y + 46,
	})

	local fighters: { Types.Fighter } = {}
	local function drawFighter(i: number)
		local card, f = cards[i], fighters[i]
		if not card or not f then
			return
		end
		local fraction = if f.maxHp > 0 then f.hp / f.maxHp else 0
		card.hp.set(fraction, if fraction < 0.3 then C.hpLow else C.hp)
		card.hp.label.Text = Format.short(f.hp)
		card.energy.set(f.energy)
		local alive = f.hp > 0
		card.dim.Visible = not alive
		card.ready.Visible = alive and f.energy >= 1
		if card.readyText.Visible ~= card.ready.Visible then
			card.readyText.Visible = card.ready.Visible
			guide(activeMenu)
		end
	end

	-- Until the first wave starts, the team is the best guess.
	local function inFight(): { string }
		return if ctx.findDragon(state.fighting[1]) then state.fighting else state.team
	end

	local surprise: { [string]: any } = {}
	local function isShown(dragon: Types.Dragon?): boolean
		return dragon ~= nil and surprise[dragon.art] == nil
	end

	local menuOpen = false
	-- Whether a menu has something to do for this player yet.
	local function hasOpened(id: string): boolean
		local best = math.max(state.wave.best, state.wave.wave)
		for _, world in state.worlds do
			best = math.max(best, if world.id > 1 and world.unlocked then math.huge else world.best)
		end
		if best >= OPENS_AT[id] then
			return true
		elseif id == "Eggs" then
			for _, nest in state.nests do
				if nest.egg then
					return true
				end
			end
			return #state.eggs > 0
		elseif id == "Gear" then
			return #state.gear > 0
		elseif id == "Pets" then
			return #state.pets > 0 or state.petSlots > 0
		elseif id == "Summon" then
			return state.tutorial ~= nil and state.tutorial.altarOpen
		elseif id == "Bosses" then
			return state.rush ~= nil and state.rush.lineup > 0
		end
		return false
	end
	local function opened(id: string): boolean
		everOpened[id] = everOpened[id] or hasOpened(id)
		return everOpened[id]
	end
	-- Puts the open menus under each other. One that opens while the player watches pops in.
	local drawn = false
	local function arrangeMenus()
		local row = 0
		for _, item in MENU do
			local tile = tiles[item.id].root
			local open = opened(item.id)
			if open then
				tileY[item.id] = tileTop + row * step
				tile.Position = kit:at(0, 3, 0, tileY[item.id])
				row += 1
				if drawn and not tile.Visible then
					kit:pop(tile, 0.4)
				end
			end
			tile.Visible = open
		end
		drawn = true
		tiles.Codex.root.Visible = state.codex ~= nil and opened("Codex")
		tiles.Ranks.root.Visible = opened("Ranks")
		tiles.Bosses.root.Visible = (state.rush ~= nil or state.secret ~= nil) and opened("Bosses")
		tiles.Quests.root.Visible = state.daily ~= nil
		tiles.Season.root.Visible = (state.season or nil) ~= nil and opened("Season")
		local altar = opened("Summon")
		summon.setColor(if altar then C.amber else C.grey)
		summonOrb.Visible, summonLock.Visible = altar, not altar
	end

	local fightLeft: number? = nil -- the world boss fight: seconds left in fight time
	local function refresh(changedOrNil: { [string]: boolean }?)
		local changed = changedOrNil or all()
		if changed.player or changed.worlds then
			local p = state.player
			local capped, world = Parts.levelCap(state)
			levelText.Text = `LEVEL {p.level}{if capped then " MAX" else ""}`
			xpBar.set(if capped then 1 else p.xp / math.max(1, p.xpNeeded));
			(xpBar.label :: TextLabel).Text = if not capped then Format.short(p.xp) .. "/" .. Format.short(p.xpNeeded) elseif world then "BEAT WORLD " .. world else "TOP LEVEL"
			goldText.Text = Format.short(p.gold)
			gemText.Text = Format.short(p.gems)
		end
		if changed.wave or changed.rush then
			local w = state.wave
			local stage = if state.rush then state.rush.stage else nil
			waveText.Text = if fightLeft then "WORLD BOSS" elseif stage then "RUSH " .. stage elseif w.boss then "BOSS " .. w.wave else "WAVE " .. w.wave
			waveText.TextColor3 = if w.boss or fightLeft then C.bad else C.gold
		end
		if changed.wave or changed.rush or changed.retry then
			local again = if state.rush and state.rush.stage or fightLeft then nil else state.retry or nil
			local what = if again and again.boss then "BOSS" else "WAVE"
			bestText.Text = if again and again.level then `{what} {again.wave} AGAIN AT LV{again.level}`
				elseif again and again.after then `{what} {again.wave} IN {again.after} {if again.after == 1 then "WAVE" else "WAVES"}`
				elseif again then "UPGRADE YOUR DRAGONS"
				else `WORLD {state.wave.world}  BEST {state.wave.best}`
			if again then
				retry.setText(`FIGHT {what} {again.wave}`)
			end
			bestText.TextColor3 = if again then C.orange else C.muted
			retry.root.Visible = again ~= nil and not menuOpen
		end
		if changed.controls then
			local c = state.controls
			pause.setText(if c.paused then "PLAY" else "PAUSE")
			pause.setColor(if c.paused then C.orange else C.main)
			speed.setText(c.speed .. "X")
			auto.setColor(if c.auto then C.green else C.grey)
		end
		if changed.season or changed.rush or changed.secret or changed.daily or changed.codex or changed.wave or changed.worlds or changed.eggs or changed.nests or changed.gear or changed.pets or changed.petSlots or changed.tutorial then
			arrangeMenus()
		end
		if changed.social then
			onlineText.Text = state.social.online .. " ONLINE"
			friendsText.Text = "+" .. math.floor(state.social.friendsBoost * 100 + 0.5) .. "%"
		end
		if changed.dragons or changed.season or changed.badges or changed.eggs or changed.pets or changed.nests or changed.autoNest or changed.rush or changed.secret or changed.daily or changed.levelAll or changed.codex or changed.summon or changed.tutorial then
			-- The Eggs tile also calls when an egg could go into a nest right now.
			local emptyNest = false
			local rush, secret = state.rush, state.secret
			local bossCalls = rush ~= nil and rush.tickets > 0 and rush.lineup > 0 and not rush.stage
			if secret then
				for _, have in secret.fragments do
					bossCalls = bossCalls or have >= secret.needed
				end
			end
			for _, nest in state.nests do
				emptyNest = emptyNest or (nest.unlocked and not nest.egg)
			end
			local daily = state.daily
			local questCalls = daily ~= nil and (daily.login.canClaim or Parts.questsReady(daily) or daily.weekly ~= nil and Parts.questsReady(daily.weekly))
			local season = state.season
			local seasonCalls = season and (#Parts.seasonReady(season) > 0 or season.ownsPass and season.level >= Season.LEVELS and not season.flavor)
			local codexCalls = false
			if state.codex then
				for _, page in state.codex.worlds do
					for _, reward in page.rewards do
						codexCalls = codexCalls or reward.ready
					end
				end
			end
			local petCalls = false -- five of the same pet: one golden one
			for _, pet in state.pets do
				petCalls = petCalls or Parts.petReady(pet)
			end
			local altar = state.summon.open and state.summon.free > 0 and (state.tutorial == nil or state.tutorial.altarOpen)
			local canMerge = false
			for _, dragon in state.dragons do
				local _, ready = Parts.nextMerge(dragon)
				canMerge = canMerge or ready
			end
			for id, tile in tiles do
				tile.dot.Visible = state.badges[id] == true or (id == "Dragons" and canMerge) or (id == "Dragons" and state.levelAll ~= nil and state.levelAll.levels > 0) or (id == "Pets" and petCalls) or (id == "Eggs" and emptyNest and #state.eggs > 0 and not state.autoNest) or (id == "Bosses" and bossCalls) or (id == "Quests" and questCalls) or (id == "Codex" and codexCalls) or (id == "Season" and seasonCalls == true) or (id == "Summon" and altar)
			end
		end
		if changed.dragons or changed.team or changed.fighting then
			local power = 0
			for _, uid in state.team do
				local dragon = ctx.findDragon(uid)
				power += if dragon then dragon.power else 0
			end
			powerText.Text = Format.short(power)
			for i, card in cards do
				local dragon = ctx.findDragon(inFight()[i])
				card.root.Visible = isShown(dragon) and (not menuOpen or roomy and H >= 420)
				if dragon then
					card.name.Text = Parts.cardName(dragon.name, 12)
					card.level.Text = "LV" .. dragon.level
					card.draw(dragon.art, dragon.element, nil, dragon.tier)
					kit:setSprite(card.root, "slot", Theme.Rarity[dragon.rarity])
				end
			end
		end
	end

	-- The pack on offer, if it can still be bought and this player's shop is open.
	local function drawOfferButton()
		local found: Types.Product? = nil
		for _, product in state.shop do
			if product.endsAt and not product.owned and product.endsAt > ctx.now() then
				found = product
			end
		end
		offer.Visible = found ~= nil and summon.root.Visible and opened("Shop") and not summon.root:FindFirstChild("Pointer") -- the tutorial's arrow stands here
		if not found then
			return
		end
		if offerKey ~= found.key then
			offerKey = found.key
			offerName.Text = string.upper(found.name)
			drawOffer(found.art or "", "")
		end
		local saving = if found.saving then `SAVE {found.saving}%` else nil
		offerSave.Visible = saving ~= nil and not tight
		offerSaveText.Text = saving or ""
		-- Without room for the green tag, the saving and the countdown take turns.
		local turn = tight and saving ~= nil and os.clock() % 6 < 2.5
		offerTime.Text = if turn and saving then saving else Format.time((found.endsAt :: number) - ctx.now())
	end

	local fightAt = 0
	ctx.onTick(function()
		drawOfferButton()
		local boss = state.worldBoss
		bossPlate.Visible = boss ~= nil and (opened("WorldBoss") or boss.canFight and boss.here and opened("Summon"))
		local y = if bossPlate.Visible then 78 else 44
		-- Bosses, quests and the event fill the row from the right.
		local x = 86
		for _, id in { "Bosses", "Quests", "Season" } do
			if tiles[id].root.Visible then
				tiles[id].root.Position = kit:at(0, x, 0, y)
				x -= 47
			end
		end
		-- The books fill the next row, or move up while neither of those two is open yet.
		local nextY = if x < 86 then y + 51 else y
		tiles.Codex.root.Position = kit:at(0, 39, 0, nextY)
		tiles.Ranks.root.Position = kit:at(0, 86, 0, nextY)
		if boss then
			-- During the fight the plate counts down the fight itself, in fight time.
			local now = os.clock()
			if fightLeft and not state.controls.paused then
				fightLeft = math.max(0, fightLeft - (now - fightAt) * state.controls.speed)
			end
			fightAt = now
			bossDot.Visible = boss.here and boss.canFight and not fightLeft
			kit:setSprite(bossPlate, "button", if boss.here or fightLeft then C.red else C.main)
			bossText.Text = if fightLeft
				then "FIGHT! " .. Format.time(fightLeft / state.controls.speed)
				elseif boss.here then Format.time(boss.endsAt - ctx.now()) .. " LEFT"
				else "IN " .. Format.time(boss.nextAt - ctx.now())
		end
	end)

	refresh()
	guide(nil)
	return {
		refresh = function(changedOrNil: { [string]: boolean }?)
			refresh(changedOrNil)
			local changed = changedOrNil or all()
			if changed.tutorial or changed.needsStarter or changed.eggs or changed.nests or changed.gear or changed.summon or changed.fighting or changed.team then
				guide(activeMenu)
			end
		end,
		setActiveMenu = function(id: string?)
			for tileId, tile in tiles do
				tile.mark.Visible = tileId == id
			end
			-- A window covers the middle of the screen, so hide what would peek out around it.
			local free = id == nil
			menuOpen = not free
			if menuOpen then
				waveMessage.Visible = false
				ribbon.Visible = false
				warnPlate.Visible = false
			end
			for _, item in { pause.root, speed.root, auto.root, settings.root, side } :: { GuiObject } do
				item.Visible = free
			end
			friends.Visible = free and cardsX >= 116
			local showCards = free or roomy and H >= 420
			for i, card in cards do
				card.root.Visible = showCards and isShown(ctx.findDragon(inFight()[i]))
			end
			summon.root.Visible = showCards
			drawOfferButton()
			retry.root.Visible = free and (state.retry or nil) ~= nil and not fightLeft and not (state.rush and state.rush.stage)
			activeMenu = id
			guide(id)
		end,
		setFighter = function(index: number, fighter: Types.Fighter)
			fighters[index] = fighter
			drawFighter(index)
		end,
		showSkill = function(skill, dragon, target, color, art, element)
			if menuOpen then
				return -- it would cover the window's title and close button
			end
			-- Dragons use skills all the time, so theirs only pop up at their own card.
			for i, card in cards do
				local member = ctx.findDragon(inFight()[i])
				if art and member and member.art == art then
					-- As wide as the card, so two skills at once never cover each other; long names take two lines.
					local two = #skill > 12
					card.skillText.Text = string.upper(skill)
					card.skill.Size = kit:size(cardW, if two then 27 else 17)
					kit:setSprite(card.skill, "pill", color)
					kit:pop(card.skill, 0.7)
					flash(card.skill, 1.1)
					return
				end
			end
			kit:setSprite(ribbon, "ribbon", color)
			skillText.Text = string.upper(skill)
			skillInfo.Text = string.upper(dragon .. (if dragon ~= "" and target ~= "" then " - " else "") .. target)
			ribbonPicture.Visible = art ~= nil
			if art then
				drawRibbon(art, element or "")
			end
			ribbon.Position = kit:at(-1, 0, 0, 0)
			TweenService:Create(ribbon, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = kit:at(0, 0, 0, 0) }):Play()
			hushGuide(1.4)
			flash(ribbon, 1.2, function()
				TweenService:Create(ribbon, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = kit:at(1, 0, 0, 0) }):Play()
			end)
		end,
		hush = hushGuide,
		isOpen = opened,
		spot = function(id)
			if id == "Card" then
				return { x = cardsX, y = H - 4 - cardH, w = cardW, h = cardH, side = "top" :: "top" }
			elseif id == "Summon" then
				return { x = W - 4 - summonW, y = H - 4 - cardH, w = summonW, h = cardH, side = "top" :: "top" }
			end
			return { x = 3, y = tileY[id], w = 44, h = step - 2, side = "right" :: "right" }
		end,
		setSurprise = function(arts)
			surprise = arts
			refresh({ fighting = true })
		end,
		setBossHealth = function(share)
			bossBar.root.Visible, bestText.Visible = share ~= nil, share == nil
			if share then
				bossBar.set(share);
				(bossBar.label :: TextLabel).Text = math.ceil(share * 100) .. "%"
			end
		end,
		setFightTimer = function(seconds)
			fightLeft = if seconds then seconds * state.controls.speed else nil
			fightAt = os.clock()
			refresh({ wave = true })
		end,
		setEffects = function(index, effects)
			local card = cards[index]
			if not card then
				return
			end
			for n, icon in card.effects do
				local sprite = EFFECT_ICONS[effects[n] or ""]
				icon.Visible = sprite ~= nil
				if sprite then
					kit:setSprite(icon, sprite)
				end
			end
			card.level.Visible = #effects == 0
		end,
		showWarning = function(warning)
			warnToken += 1
			local token = warnToken
			warnPlate.Visible = warning ~= nil and not menuOpen
			if not warning then
				hushGuide(0)
			end
			if not warning or menuOpen then
				return
			end
			hushGuide(warning.seconds + 60) -- the countdown stops while the game is paused
			ribbon.Visible = false
			warnName.Text = string.upper(warning.name)
			warnTarget.Text = "HITS " .. (Parts.Targets[warning.target] or string.upper(warning.target))
			task.spawn(function()
				local left = warning.seconds
				while token == warnToken and warnPlate.Parent do
					if left <= 0 then
						warnPlate.Visible = false
						hushGuide(0)
						return
					end
					warnTime.Text = string.format("%.1f", left)
					warnBar.set(left / warning.seconds)
					warnIcon.ImageTransparency = if math.floor(left * 5) % 2 == 0 then 0 else 0.6
					local passed = task.wait(0.05)
					left -= if state.controls.paused then 0 else passed
				end
			end)
		end,
		showWave = function(text, color)
			if menuOpen then
				return
			end
			waveMessage.Text = string.upper(text)
			waveMessage.TextColor3 = color or C.gold
			flash(waveMessage, 1.4)
		end,
		toast = function(text, color)
			toastText.Text = string.upper(text)
			toastText.TextColor3 = color or C.white
			toastPlate.Size = kit:size(#text * Theme.TEXT + 28, 26)
			flash(toastPlate, 1.6)
		end,
	}
end

return HudView
