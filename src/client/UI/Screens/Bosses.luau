--!strict
-- Bosses: Boss Rush (every world boss back to back) and the secret bosses with their fragments.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Bosses = require(Config:WaitForChild("Bosses"))
local Theme = require(Config:WaitForChild("UiTheme"))
local Waves = require(Config:WaitForChild("Waves"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Format = require(UI:WaitForChild("Format"))
local Parts = require(UI:WaitForChild("Parts"))

local C = Theme.Colors
local CLOSE = 4 -- levels under what a secret boss needs that a lucky squad can still win from
local BLACK = Color3.new(0, 0, 0)

local SECRET_ORDER: { string } = {}
for world = 1, #Bosses.RushOrder do
	local id = Bosses.forWorld(world, "Secret")
	if id then
		table.insert(SECRET_ORDER, id)
	end
end

local function build(ctx: Context.Context, content: Frame)
	local kit, state = ctx.kit, ctx.store.state
	local tab = if ctx.arg == "Secret" or not state.rush then "Secret" else "Rush"
	local selected: { [string]: number } = {}
	local refresh: () -> ()

	-- Tabs -----------------------------------------------------------------------------------
	local function addTab(id: string, label: string, x: number, w: number): ImageButton
		local root = kit:tap(content, "tile", x, 0, w, 28, nil, function()
			tab = id
			refresh()
		end)
		kit:text(root, label, 0, 9, w, 9, { align = "center", outline = true })
		return root
	end
	local rushTab = addTab("Rush", "BOSS RUSH", 0, 120)
	local secretTab = addTab("Secret", "SECRET BOSSES", 123, 140)
	local stockIcon = kit:image(content, "ticket", 546, 3, 22, 22)
	local stock = kit:text(content, "", 270, 10, 272, 9, { align = "right", color = C.gold })

	-- The eight bosses -------------------------------------------------------------------------
	type Card = { root: ImageButton, picture: ImageLabel, lock: ImageLabel, text: TextLabel, check: ImageLabel, ring: ImageLabel }
	local cards: { Card } = {}
	for i = 1, #Bosses.RushOrder do
		local root = kit:tap(content, "slot", (i - 1) * 71, 32, 69, 86, nil, function()
			selected[tab] = i
			refresh()
		end)
		cards[i] = {
			root = root,
			picture = kit:image(root, "dragon_shadow", 4, 6, 61, 61),
			lock = kit:icon(root, "lock", 29, 30),
			text = kit:text(root, "", 0, 71, 69, 9, { align = "center", outline = true }),
			check = kit:image(root, "check", 5, 5, 10, 8, C.good),
			ring = kit:image(root, "select", -1, -1, 71, 88),
		}
	end

	-- The chosen boss --------------------------------------------------------------------------
	local detail = kit:image(content, "card", 0, 122, 346, 118)
	local frame = kit:image(detail, "slot", 7, 7, 104, 104)
	local picture = kit:image(frame, "dragon_shadow", 4, 4, 96, 96)
	local name = kit:text(detail, "", 118, 10, 222, 9, { outline = true })
	local title = kit:text(detail, "", 118, 23, 222, 9, { color = C.muted })
	local elementIcon = kit:image(detail, "fire", 117, 35, 16, 16)
	local elementText = kit:text(detail, "", 136, 39, 80, 9)
	local worldText = kit:text(detail, "", 220, 39, 118, 9, { align = "right", color = C.muted })
	local skills: { { name: TextLabel, target: TextLabel } } = {}
	for i = 1, 2 do
		skills[i] = {
			name = kit:text(detail, "", 118, 57 + (i - 1) * 27, 222, 9, { color = C.gold }),
			target = kit:text(detail, "", 118, 68 + (i - 1) * 27, 222, 9, { color = C.muted }),
		}
	end

	-- Boss Rush side ---------------------------------------------------------------------------
	local rushSide = kit:image(content, "card", 350, 122, 220, 118)
	kit:image(rushSide, "trophy", 8, 7, 24, 24)
	local bestText = kit:text(rushSide, "", 38, 15, 176, 9, { color = C.gold })
	local rushInfo = kit:text(rushSide, "", 8, 36, 204, 33, { color = C.muted, wrap = true })
	local start = kit:button(rushSide, 8, 74, 204, 36, {
		color = C.green,
		onTap = function()
			ctx.act("startRush")
			ctx.toggle("Bosses") -- out of the way of the fight
		end,
	})

	-- Secret boss side --------------------------------------------------------------------------
	local secretSide = kit:image(content, "card", 350, 122, 220, 118)
	kit:image(secretSide, "shard", 8, 3, 20, 20)
	local shardBar = kit:bar(secretSide, 34, 5, 178, 15, C.pink, true)
	-- Players spread their keys over all bosses and then never fill one bar.
	local fragmentHint = kit:text(secretSide, "FRAGMENTS ARE PER BOSS. USE ALL KEYS ON ONE BOSS.", 8, 23, 204, 22, { wrap = true, top = true })
	local secretInfo = kit:text(secretSide, "", 8, 49, 204, 9, { color = C.muted })
	local lockedInfo = kit:text(secretSide, "", 8, 30, 204, 22, { color = C.muted, wrap = true })
	local levelText = kit:text(secretSide, "", 2, 62, 216, 9, { align = "center", fit = true })
	-- The squad's level: the average of its dragons, so not the player's level at the top.
	local function squadLevel(): number
		local sum, count = 0, 0
		for _, uid in state.team do
			local dragon = ctx.findDragon(uid)
			if dragon then
				sum += dragon.level
				count += 1
			end
		end
		return if count > 0 then sum // count else 1
	end
	local function useKey(id: string)
		ctx.act("useSecretKey", id)
		ctx.toggle("Bosses")
	end
	-- A key is rare, so a fight the squad would most likely lose needs a second tap.
	local function warn(id: string, needed: number, have: number)
		local body, close = ctx.dialog("THIS BOSS IS TOO STRONG!", 340, 190)
		local face = kit:image(body, "slot", 0, 2, 96, 96, C.bad)
		kit:setBoss(kit:image(face, "swords", 4, 4, 88, 88), id)
		kit:text(body, string.upper(Bosses.List[id].name), 106, 4, 214, 9, { outline = true })
		kit:text(body, "RIGHT FOR", 106, 24, 100, 9, { color = C.muted })
		kit:text(body, "LEVEL " .. needed, 206, 24, 112, 9, { align = "right", color = C.gold })
		kit:text(body, "YOUR SQUAD", 106, 38, 100, 9, { color = C.muted })
		kit:text(body, "LEVEL " .. have, 206, 38, 112, 9, { align = "right", color = C.bad })
		kit:text(body, "IT WILL MOST LIKELY BEAT YOU IN SECONDS.", 106, 58, 214, 34, { wrap = true, top = true })
		kit:button(body, 0, 108, 158, 34, { color = C.green, text = "NOT YET", onTap = close })
		kit:button(body, 166, 108, 158, 34, { color = C.red, text = "FIGHT ANYWAY", onTap = function()
			close()
			useKey(id)
		end })
	end
	local hatch = kit:button(secretSide, 8, 76, 100, 36, {
		color = C.pink,
		text = "HATCH",
		onTap = function()
			ctx.act("hatchFragments", SECRET_ORDER[selected.Secret])
		end,
	})
	local key = kit:button(secretSide, 112, 76, 100, 36, {
		color = C.amber,
		text = "USE KEY",
		onTap = function()
			local id = SECRET_ORDER[selected.Secret]
			local needed, have = Theme.SecretBossLevel[Bosses.List[id].world], squadLevel()
			if have < needed - CLOSE then
				warn(id, needed, have)
			else
				useKey(id)
			end
		end,
	})

	local function worldsOpened(): number
		local opened = 0
		for _, world in state.worlds do
			if world.unlocked then
				opened = math.max(opened, world.id)
			end
		end
		return opened
	end

	local function refreshStock()
		kit:setSprite(stockIcon, if tab == "Rush" then "ticket" else "key")
		local rush = state.rush
		if tab == "Rush" and rush then
			local wait = if rush.nextTicketAt then rush.nextTicketAt - ctx.now() else 0
			stock.Text = if rush.tickets == 0 and wait > 0
				then "NEXT TICKET IN " .. Format.time(wait)
				else rush.tickets .. (if rush.tickets == 1 then " TICKET" else " TICKETS")
		elseif state.secret then
			stock.Text = state.secret.keys .. (if state.secret.keys == 1 then " SECRET KEY" else " SECRET KEYS")
		else
			stock.Text = ""
		end
	end

	function refresh()
		local isRush = tab == "Rush"
		local rush, secret = state.rush, state.secret
		local order = if isRush then Bosses.RushOrder else SECRET_ORDER
		local opened = worldsOpened()
		rushTab.Visible, secretTab.Visible = rush ~= nil, secret ~= nil
		kit:setSprite(rushTab, "tile", if isRush then C.amber else C.main)
		kit:setSprite(secretTab, "tile", if isRush then C.main else C.amber)
		if not selected[tab] then
			selected[tab] = if isRush then 1 else math.clamp(state.wave.world, 1, #order)
		end
		refreshStock()

		local function known(i: number): boolean
			return if isRush then rush ~= nil and i <= rush.lineup else i <= opened
		end
		local function fragments(id: string): number
			return if secret then secret.fragments[id] or 0 else 0
		end
		for i, card in cards do
			local id = order[i]
			local boss = Bosses.List[id]
			local met = known(i)
			kit:setSprite(card.root, "slot", if met then Theme.Element[boss.element] else C.empty)
			kit:setBoss(card.picture, id)
			if not met then
				card.picture.ImageColor3 = BLACK
			end
			card.picture.ImageTransparency = if met then 0 else 0.4
			card.lock.Visible = not met
			card.check.Visible = isRush and rush ~= nil and i <= rush.best
			card.text.Text = if not met then "WORLD " .. i elseif isRush then "BOSS " .. i else fragments(id) .. "/" .. (if secret then secret.needed else 0)
			card.text.TextColor3 = if met then C.white else C.muted
			card.ring.Visible = i == selected[tab]
		end

		local index = selected[tab]
		local id = order[index]
		local boss = Bosses.List[id]
		local met = known(index)
		local color = Theme.Element[boss.element]
		kit:setSprite(frame, "slot", if met then color else C.empty)
		kit:setBoss(picture, id)
		if not met then
			picture.ImageColor3 = BLACK
		end
		picture.ImageTransparency = if met then 0 else 0.4
		name.Text = string.upper(boss.name)
		title.Text = string.upper(boss.title)
		kit:setSprite(elementIcon, string.lower(boss.element))
		elementText.Text = string.upper(boss.element)
		elementText.TextColor3 = color
		worldText.Text = "WORLD " .. boss.world
		for i, row in skills do
			local skill = boss.skills[i]
			row.name.Text = if skill then string.upper(skill.name) else ""
			row.target.Text = if skill then "HITS " .. (Parts.Targets[skill.target] or string.upper(skill.target)) else ""
		end

		rushSide.Visible, secretSide.Visible = isRush, not isRush
		if isRush and rush then
			bestText.Text = if rush.lineup == 0 then "" else "BEST RUN " .. rush.best .. "/" .. math.max(rush.lineup, rush.best)
			rushInfo.Text = if rush.lineup == 0
				then "BEAT THE BOSS OF WORLD 1 TO OPEN BOSS RUSH."
				else "FIGHT THE BOSSES YOU HAVE BEATEN BACK TO BACK FOR GEAR AND ESSENCE."
			start.setText(if rush.stage then "BOSS " .. rush.stage .. " IS UP" elseif rush.tickets > 0 or rush.lineup == 0 then "START THE RUSH" else "NO TICKET LEFT")
			start.setEnabled(not rush.stage and rush.tickets > 0 and rush.lineup > 0)
		elseif secret then
			local have = fragments(id)
			shardBar.set(math.min(1, have / secret.needed));
			(shardBar.label :: TextLabel).Text = have .. "/" .. secret.needed
			fragmentHint.Visible, secretInfo.Visible, lockedInfo.Visible = met, met, not met
			lockedInfo.Text = "TRAVEL TO WORLD " .. index .. " TO HUNT THIS BOSS."
			secretInfo.Text = `WAVE {Waves.SECRET_FROM_WAVE}+: {Waves.SECRET_CHANCE}% EACH WAVE`
			local needed, level = Theme.SecretBossLevel[boss.world], squadLevel()
			levelText.Visible = met
			levelText.Text = if level >= needed then `SQUAD LEVEL {level}: READY!` else `SQUAD LEVEL {level}, NEEDS {needed}`
			levelText.TextColor3 = if level >= needed then C.good elseif level >= needed - CLOSE then C.gold else C.bad
			hatch.setEnabled(have >= secret.needed)
			key.setEnabled(met and secret.keys > 0)
		end
	end
	refresh()
	ctx.onTick(refreshStock)
	return function(changed: Context.Changed?)
		if not changed or changed.rush or changed.secret or changed.worlds or changed.wave or changed.dragons or changed.team then
			refresh()
		end
	end
end

local screen: Context.Screen = { title = "BOSSES", icon = "trophy", build = build }
return screen
