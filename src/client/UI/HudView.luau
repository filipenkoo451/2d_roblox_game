--!strict
-- The always-on screen: level, wave, currencies, battle controls, menu tiles, squad cards,
-- Summon button, skill banner and wave messages.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local Context = require(script.Parent:WaitForChild("Context"))
local Format = require(script.Parent:WaitForChild("Format"))
local Guide = require(script.Parent:WaitForChild("Guide"))
local Parts = require(script.Parent:WaitForChild("Parts"))
local Types = require(script.Parent:WaitForChild("Types"))

local C = Theme.Colors
local HudView = {}
local RIBBON_Y = 82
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
	local levelW = 120
	local waveW = math.min(190, W - topLeft - levelW - rightW - 16)
	local levelPlate = kit:image(root, "plate", topLeft, 3, levelW, 36)
	local levelText = kit:text(levelPlate, "", 8, 7, 104, 9, { color = C.gold })
	local xpBar = kit:bar(levelPlate, 7, 18, levelW - 14, 12, C.xp, true)

	local waveX = math.max(topLeft + levelW + 6, (W - waveW) / 2)
	if waveX + waveW > W - rightW - 8 then
		waveX = topLeft + levelW + 6
	end
	local wavePlate = kit:image(root, "plate", waveX, 3, waveW, 36)
	local waveText = kit:text(wavePlate, "", 4, 5, waveW - 8, 17, { size = 2, align = "center", color = C.gold, outline = true })
	local bestText = kit:text(wavePlate, "", 6, 23, waveW - 12, 8, { align = "center", color = C.muted })
	-- A boss's health takes the place of that line: up here nothing ever covers it.
	local bossBar = kit:bar(wavePlate, 8, 21, waveW - 16, 11, C.bad, true)
	bossBar.root.Visible = false

	local moneyPlate = kit:image(root, "plate", 0, 0, rightW, 36, nil, { AnchorPoint = Vector2.new(1, 0), Position = kit:at(1, -4, 0, 3) })
	kit:image(moneyPlate, "coin", 6, 10, 16, 16)
	local goldText = kit:text(moneyPlate, "", 24, 14, 46, 9, { color = C.gold })
	kit:image(moneyPlate, "gem", 69, 10, 16, 16)
	local gemText = kit:text(moneyPlate, "", 87, 14, 48, 9, { color = C.gem })
	local plus = kit:button(moneyPlate, 0, 0, 36, 28, {
		color = C.green,
		onTap = function()
			ctx.open("Shop", "Gems")
		end,
	}, { AnchorPoint = Vector2.new(1, 0), Position = kit:at(1, -4, 0, 4), Name = "BuyGems" })
	kit:icon(plus.root, "plus", 14, 8)

	-- Battle controls ----------------------------------------------------------------
	local controlX = waveX + waveW / 2 - 95
	local pause = kit:button(root, controlX, 41, 62, 34, {
		text = "PAUSE",
		onTap = function()
			ctx.act("setPaused", not state.controls.paused)
		end,
	})
	local speed = kit:button(root, controlX + 64, 41, 62, 34, {
		text = "1X",
		icon = "fast",
		color = C.blue,
		onTap = function()
			ctx.act("setSpeed")
		end,
	})
	local auto = kit:button(root, controlX + 128, 41, 62, 34, {
		text = "AUTO",
		color = C.green,
		onTap = function()
			ctx.act("setAuto", not state.controls.auto)
		end,
	})

	local settings = kit:button(root, controlX + 192, 41, 34, 34, {
		onTap = function()
			ctx.open("Settings")
		end,
	}, { Name = "Settings" })
	kit:image(settings.root, "cog", 7, 5, 20, 20)

	-- Right side: squad power, players, world boss -------------------------------------
	local side = kit:box(root, 0, 0, 130, 122, { AnchorPoint = Vector2.new(1, 0), Position = kit:at(1, -4, 0, 42) })
	local powerPlate = kit:image(side, "card", 0, 0, 130, 20)
	kit:image(powerPlate, "swords", 3, 2, 16, 16)
	local powerText = kit:text(powerPlate, "", 22, 6, 102, 9, { color = C.orange, align = "right" })
	local socialPlate = kit:image(side, "card", 0, 22, 130, 20)
	local onlineText = kit:text(socialPlate, "", 7, 6, 116, 9, { color = C.white })
	local bossPlate = kit:tap(side, "button", 0, 44, 130, 26, C.red, function()
		ctx.toggle("WorldBoss")
	end, { Name = "WorldBoss" })
	local bossDot = kit:icon(bossPlate, "dot", 122, -2)
	kit:text(bossPlate, "WORLD BOSS", 0, 3, 130, 8, { align = "center", outline = true })
	local bossText = kit:text(bossPlate, "", 0, 12, 130, 8, { align = "center", color = C.gold })

	-- Menu tiles -----------------------------------------------------------------------
	local tileTop = math.max(topBottom, 42)
	local step = math.min(50, math.floor((H - tileTop - 4) / #MENU))
	local tiles: { [string]: { root: ImageButton, dot: ImageLabel, mark: ImageLabel } } = {}
	local function addTile(parent: Instance, id: string, label: string, icon: string, color: Color3, x: number, y: number)
		local tile = kit:tap(parent, "tile", x, y, 44, step - 2, color, function()
			ctx.toggle(id)
		end, { Name = id })
		kit:image(tile, icon, 8, 1, 28, 28)
		kit:text(tile, label, 0, step - 13, 45, 9, { align = "center", outline = true }, { ZIndex = 2 }) -- above the mark of the open menu
		local mark = kit:image(tile, "select", -1, -1, 46, step)
		mark.Visible = false
		local dot = kit:icon(tile, "dot", 37, -2)
		tiles[id] = { root = tile, dot = dot, mark = mark }
	end
	-- Two more menus under the world boss; each hides until the server runs it.
	addTile(side, "Quests", "QUEST", "scroll", C.teal, 39, 72)
	addTile(side, "Bosses", "BOSS", "trophy", C.amber, 86, 72)
	addTile(side, "Codex", "CODEX", "book", C.pink, 39, 72)
	addTile(side, "Ranks", "RANKS", "crown", C.blue, 86, 72)
	for i, item in MENU do
		addTile(root, item.id, item.label, item.icon, item.color, 3, tileTop + (i - 1) * step)
	end

	-- Bottom row: friends, squad cards, Summon -------------------------------------------
	local summonW = 104
	local cardW, cardH = 104, 56
	local cardsW = 4 * (cardW + 3) - 3
	local cardsX = math.min((W - cardsW) / 2, W - summonW - 8 - cardsW)
	local friends = kit:image(root, "card", 0, 0, 62, 28, nil, { AnchorPoint = Vector2.new(0, 1), Position = kit:at(0, 51, 1, -4) })
	kit:text(friends, "FRIEND", 0, 5, 62, 8, { align = "center", color = C.muted })
	local friendsText = kit:text(friends, "", 0, 15, 62, 8, { align = "center", color = C.good })
	friends.Visible = cardsX >= 116

	type Card = { effects: { ImageLabel }, root: ImageButton, name: TextLabel, level: TextLabel, hp: any, energy: any, ready: ImageLabel, readyText: TextLabel, dim: Frame, picture: ImageLabel, draw: (string, string, boolean?) -> () }
	local cards: { Card } = {}
	for i = 1, 4 do
		local card = kit:tap(root, "slot", 0, 0, cardW, cardH, C.purple, function()
			ctx.act("ultimate", i)
		end, { AnchorPoint = Vector2.new(0, 1), Position = kit:at(0, cardsX + (i - 1) * (cardW + 3), 1, -4) })
		local picture, draw = kit:dragon(card, 5, 16, 35, "bust")
		local name = kit:text(card, "", 6, 6, cardW - 10, 9)
		local level = kit:text(card, "", 44, 18, 54, 8, { color = C.gold })
		local hp = kit:bar(card, 43, 28, 56, 11, C.hp, true)
		local energy = kit:bar(card, 43, 41, 56, 8, C.energy)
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
		cards[i] = { effects = effects, root = card, name = name, level = level, hp = hp, energy = energy, ready = ready, readyText = readyText, dim = dim, picture = picture, draw = draw }
	end

	local summon = kit:button(root, 0, 0, summonW, cardH, {
		color = C.amber,
		onTap = function()
			ctx.toggle("Summon")
		end,
	}, { AnchorPoint = Vector2.new(1, 1), Position = kit:at(1, -4, 1, -4), Name = "Summon" })
	kit:image(summon.root, "orb", 36, 2, 32, 32)
	kit:text(summon.root, "SUMMON", 0, 37, summonW, 10, { align = "center", outline = true })
	local summonMark = kit:image(summon.root, "select", -1, -1, summonW + 2, cardH + 2)
	summonMark.Visible = false
	tiles.Summon = { root = summon.root, dot = kit:icon(summon.root, "dot", summonW - 7, -2), mark = summonMark }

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
	local toastPlate = kit:image(root, "pill", 0, 0, 40, 26, C.purple, { AnchorPoint = Vector2.new(0.5, 0), Position = kit:at(0.5, 0, 0, RIBBON_Y + 74), Visible = false, ZIndex = 5 })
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
				return { root = summon.root :: GuiObject, w = summonW, h = cardH, side = "top", x = W - 236, y = H - cardH - 50 }
			end
			for i, item in MENU do
				if item.id == id then
					return { root = tiles[id].root :: GuiObject, w = 44, h = step - 2, side = "right", x = 88, y = tileTop + (i - 1) * step + 6 }
				end
			end
			return nil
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

	local fightLeft: number? = nil -- the world boss fight: seconds left in fight time
	local function refresh(changedOrNil: { [string]: boolean }?)
		local changed = changedOrNil or all()
		if changed.player then
			local p = state.player
			levelText.Text = "LEVEL " .. p.level
			xpBar.set(p.xp / math.max(1, p.xpNeeded));
			(xpBar.label :: TextLabel).Text = Format.short(p.xp) .. "/" .. Format.short(p.xpNeeded)
			goldText.Text = Format.short(p.gold)
			gemText.Text = Format.short(p.gems)
		end
		if changed.wave or changed.rush then
			local w = state.wave
			local stage = if state.rush then state.rush.stage else nil
			waveText.Text = if fightLeft then "WORLD BOSS" elseif stage then "RUSH " .. stage elseif w.boss then "BOSS " .. w.wave else "WAVE " .. w.wave
			waveText.TextColor3 = if w.boss or fightLeft then C.bad else C.gold
			bestText.Text = "WORLD " .. w.world .. "  BEST " .. w.best
		end
		if changed.controls then
			local c = state.controls
			pause.setText(if c.paused then "PLAY" else "PAUSE")
			pause.setColor(if c.paused then C.orange else C.purple)
			speed.setText(c.speed .. "X")
			auto.setColor(if c.auto then C.green else C.grey)
		end
		if changed.rush or changed.secret or changed.daily then
			tiles.Bosses.root.Visible = state.rush ~= nil or state.secret ~= nil
			tiles.Quests.root.Visible = state.daily ~= nil
		end
		if changed.social then
			onlineText.Text = state.social.online .. " ONLINE"
			friendsText.Text = "+" .. math.floor(state.social.friendsBoost * 100 + 0.5) .. "%"
		end
		if changed.badges or changed.eggs or changed.nests or changed.autoNest or changed.rush or changed.secret or changed.daily or changed.levelAll or changed.codex then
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
			local codexCalls = false
			if state.codex then
				for _, page in state.codex.worlds do
					for _, reward in page.rewards do
						codexCalls = codexCalls or reward.ready
					end
				end
			end
			tiles.Codex.root.Visible = state.codex ~= nil
			for id, tile in tiles do
				tile.dot.Visible = state.badges[id] == true or (id == "Dragons" and state.levelAll ~= nil and state.levelAll.levels > 0) or (id == "Eggs" and emptyNest and #state.eggs > 0 and not state.autoNest) or (id == "Bosses" and bossCalls) or (id == "Quests" and questCalls) or (id == "Codex" and codexCalls)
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
				card.root.Visible = dragon ~= nil
				if dragon then
					card.name.Text = string.upper(dragon.name)
					card.level.Text = "LV" .. dragon.level
					card.draw(dragon.art, dragon.element)
					kit:setSprite(card.root, "slot", Theme.Rarity[dragon.rarity])
				end
			end
		end
	end

	local fightAt = 0
	ctx.onTick(function()
		local boss = state.worldBoss
		bossPlate.Visible = boss ~= nil
		local y = if boss then 72 else 44
		tiles.Bosses.root.Position = kit:at(0, 86, 0, y)
		tiles.Quests.root.Position = kit:at(0, if tiles.Bosses.root.Visible then 39 else 86, 0, y)
		-- The books fill the next row, or move up while neither of those two is open yet.
		local nextY = if tiles.Bosses.root.Visible or tiles.Quests.root.Visible then y + 51 else y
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
			kit:setSprite(bossPlate, "button", if boss.here or fightLeft then C.red else C.purple)
			bossText.Text = if fightLeft
				then "FIGHT! " .. Format.time(fightLeft / state.controls.speed)
				elseif boss.here then Format.time(boss.endsAt - ctx.now()) .. " LEFT"
				else "IN " .. Format.time(boss.nextAt - ctx.now())
		end
	end)

	local menuOpen = false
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
			for _, item in { pause.root, speed.root, auto.root, settings.root, side, friends } :: { GuiObject } do
				item.Visible = free
			end
			friends.Visible = free and cardsX >= 116
			local showCards = free or roomy and H >= 420
			for i, card in cards do
				card.root.Visible = showCards and inFight()[i] ~= nil
			end
			summon.root.Visible = showCards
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
