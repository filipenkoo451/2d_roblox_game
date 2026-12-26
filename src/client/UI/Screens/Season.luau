--!strict
-- The winter event and its season pass: the pass dragon that grows with the season level, the
-- rewards of every level, and the shop for Claw Canes. Rewards and prices come from
-- Config/Season, the player's progress from State.season (docs/design/season/season.md).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dragons = require(Shared:WaitForChild("Config"):WaitForChild("Dragons"))
local Season = require(Shared:WaitForChild("Config"):WaitForChild("Season"))
local Theme = require(Shared:WaitForChild("Config"):WaitForChild("UiTheme"))
local SpriteSheets = require(Shared:WaitForChild("SpriteSheets"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Format = require(UI:WaitForChild("Format"))
local Kit = require(UI:WaitForChild("Kit"))
local Parts = require(UI:WaitForChild("Parts"))
local Types = require(UI:WaitForChild("Types"))
local Winter = require(UI:WaitForChild("Winter"))

local ICE = Color3.fromRGB(196, 220, 255) -- the free row on the red window
local CELL_W, CELL_H = 76, 74

local function dragonInfo(id: string): any
	return (Dragons.List :: any)[id] or { displayName = id, element = "", rarity = "" }
end

-- The pass dragon as it looks now. A look without a picture yet shows the grown dragon.
local function lookOf(info: Season.SeasonInfo, season: Types.Season): string
	local flavored = info.flavors[season.flavor or ""]
	if flavored then
		return flavored
	end
	local forms = info.forms
	local form = forms[math.clamp(season.look, 1, #forms)]
	return if (SpriteSheets :: any)[form] then form else forms[#forms]
end

-- A dragon standing on the lower edge of a w x h box. Its picture has empty room around the dragon,
-- the more the younger it is, so `size` may be bigger than the box.
local function portrait(kit: Kit.Kit, parent: Instance, x: number, y: number, w: number, h: number, size: number): (ImageLabel, (string, string) -> ())
	local box = kit:box(parent, x, y, w, h, { ClipsDescendants = true })
	return kit:dragon(box, 0, 0, size, nil, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1) })
end

local function listed(numbers: { number }): string
	local last = #numbers
	return if last < 2 then tostring(numbers[1]) else table.concat(numbers, ", ", 1, last - 1) .. " AND " .. numbers[last]
end

local function build(ctx: Context.Context, content: Frame)
	local kit, state = ctx.kit, ctx.store.state
	local winter = kit.skin ~= nil
	local C = if winter then Theme.Winter else Theme.Colors
	local over = kit:text(content, "THIS SEASON IS OVER. YOUR REWARDS COME BY THEMSELVES.", 125, 90, 320, 40, { align = "center", color = C.gold, wrap = true })
	local first = state.season
	if not first then
		return function() end
	end
	local info = Season.List[first.id]
	local forms = info.forms -- first the baby, last the grown dragon
	local grown = forms[#forms]
	local passInfo = dragonInfo(grown)
	-- The levels where it grows. The last look of all, in `growsAt` too, is the flavor.
	local growth = table.move(info.growsAt, 1, #info.growsAt - 1, 1, {})
	local flavorAt = info.growsAt[#info.growsAt]
	local tab = if ctx.arg == "Shop" then "Shop" else "Season"
	local refresh: () -> ()

	-- The purchase needs the live Roblox price; until that is known nothing can be bought.
	local function product(): Types.Product?
		for _, item in state.shop do
			if item.key == info.passKey then
				return item
			end
		end
		return nil
	end

	-- Top row --------------------------------------------------------------------------------
	local page = kit:box(content, 0, 0, Context.WIDTH, Context.HEIGHT)
	local tabs: { [string]: { root: ImageButton, dot: ImageLabel } } = {}
	for i, def in { { "Season", string.upper(info.name) }, { "Shop", "CANDY SHOP" } } do
		local root = kit:tap(page, "tile", (i - 1) * 113, 0, 110, 28, nil, function()
			tab = def[1]
			refresh()
		end)
		kit:text(root, def[2], 0, 9, 110, 9, { align = "center", outline = true })
		tabs[def[1]] = { root = root, dot = kit:icon(root, "dot", 103, -2) }
	end
	local timer = kit:text(page, "", 228, 10, 252, 9, { align = "center", color = C.muted })
	kit:image(page, "cane", 486, 3, 22, 22)
	local canes = kit:text(page, "", 511, 10, 57, 9, { color = C.gold, fit = true })

	-- What the pass holds, all of it, before the Roblox prompt opens ----------------------------
	local function showPass()
		local item = product()
		local gems, sweets, gold, stars = 0, 0, 0, 0
		for level = 1, Season.LEVELS do
			local reward = Season.reward(info, "pass", level)
			gems += reward.gems or 0
			sweets += reward.canes or 0
			gold += reward.goldMinutes or 0
			stars += if reward.star then 1 else 0
		end
		local body, close = ctx.dialog(string.upper(info.name) .. " PASS", 470, 250)
		local plate = kit:image(body, "slot", 0, 0, 118, 118, Theme.Rarity[passInfo.rarity] or C.main)
		-- The grown dragon, and the level where it looks like this.
		local _, draw = portrait(kit, plate, 5, 5, 108, 95, 130)
		draw(grown, passInfo.element)
		if #forms > 1 then
			kit:text(plate, "AT LEVEL " .. growth[#growth], 0, 103, 118, 9, { align = "center", color = C.gold, outline = true })
		end
		if winter then
			kit:image(body, "card", 121, -3, 337, 127) -- keeps the red "MYTHIC" readable on the red window
		end
		kit:text(body, string.upper(passInfo.displayName), 126, 2, 200, 9, { color = C.gold, outline = true })
		kit:text(body, string.upper(passInfo.rarity) .. " DRAGON", 330, 2, 122, 9, { align = "right", color = Theme.Rarity[passInfo.rarity], outline = winter })
		kit:text(body, `YOURS RIGHT AWAY. IT GROWS AT LEVELS {listed(growth)}.`, 126, 15, 326, 22, { wrap = true, top = true })
		local y = 41
		local function line(icon: string, text: string)
			kit:image(body, icon, 126, y, 14, 14, if icon == "star" then C.gold else nil)
			kit:text(body, text, 145, y + 3, 308, 9)
			y += 16
		end
		line("star", `{stars} STAR AND A FLAVOR AT LEVEL {Season.LEVELS}`)
		line("gem", gems .. " GEMS" .. (if state.summon.balance then " (NOT FOR SUMMONS)" else ""))
		line("cane", sweets .. " CLAW CANES TO SPEND")
		if gold > 0 then
			line("coin", gold .. " MINUTES OF GOLD")
		end
		line("xp", `ITS LEVELS COST {math.floor((1 - Season.PASS_DRAGON_LEVEL_COST) * 100 + 0.5)}% LESS GOLD`)
		kit:text(body, `YOU EARN THE LEVELS BY PLAYING, UNTIL THE SEASON ENDS IN {Format.time(first.endsAt - ctx.now())}. YOU GET EVERY REWARD UP TO YOUR LEVEL, ALSO IF YOU BUY LATE.`, 0, 128, 454, 33, { wrap = true, top = true, color = C.muted })
		local buy = kit:button(body, 254, 170, 200, 38, {
			color = C.green,
			text = if item then "BUY " .. Format.robux(item.price) else "NOT FOR SALE YET",
			onTap = function()
				close()
				ctx.act("buyProduct", info.passKey)
			end,
		})
		buy.setEnabled(item ~= nil)
		kit:text(body, "NOTHING IN IT IS RANDOM.", 0, 184, 246, 9, { color = C.good })
	end

	-- The last level's choice -------------------------------------------------------------------
	local flavors: { string } = {}
	for flavor in info.flavors do
		table.insert(flavors, flavor)
	end
	table.sort(flavors)
	local function showFlavors()
		local season = state.season
		if not season then
			return
		end
		local body, close = ctx.dialog("CHOOSE ITS FLAVOR", 464, 226)
		for i, flavor in flavors do
			local form = dragonInfo(info.flavors[flavor])
			local chosen = season.flavor == flavor
			local card = kit:image(body, "slot", (i - 1) * 151, 0, 146, 162, if chosen then C.gold else Theme.Element[form.element] or C.main)
			local _, draw = portrait(kit, card, 5, 6, 136, 94, 132)
			draw(info.flavors[flavor], form.element)
			kit:text(card, string.upper(flavor), 0, 104, 146, 9, { align = "center", color = C.gold, outline = true })
			if form.element ~= "" then
				kit:text(card, string.upper(form.element), 0, 115, 146, 9, { align = "center", color = Theme.Element[form.element] })
			end
			local pick = kit:button(card, 10, 127, 126, 28, {
				color = C.green,
				text = if chosen then "CHOSEN" else "CHOOSE",
				onTap = function()
					close()
					ctx.act("chooseFlavor", flavor)
				end,
			})
			pick.setEnabled(not chosen)
		end
		kit:text(body, "IT SETS THE COLOR AND THE ELEMENT. YOU CAN CHANGE IT UNTIL THE SEASON ENDS.", 0, 165, 448, 22, { align = "center", color = C.muted, wrap = true, top = true })
	end

	-- Season tab: the dragon on the left ----------------------------------------------------------
	local seasonPage = kit:box(page, 0, 32, 570, 208)
	local left = kit:image(seasonPage, "card", 0, 0, 200, 208)
	kit:text(left, string.upper(passInfo.displayName), 0, 8, 200, 9, { align = "center", color = C.gold, outline = true })
	local stage = kit:image(left, if winter then "scene" else "inset", 7, 20, 186, 104)
	if not winter then
		kit:image(stage, "rays", 37, -4, 112, 112, C.main, { ImageTransparency = 0.5 })
	end
	local dragon, drawDragon = portrait(kit, stage, 4, 3, 178, 98, 136)
	local asleep = kit:text(stage, "Z Z Z", 118, 10, 60, 16, { size = 1, color = C.gem, outline = true })
	local mood = kit:text(left, "", 0, 128, 200, 9, { align = "center", color = C.muted })
	local levelText = kit:text(left, "", 8, 141, 184, 9, { align = "center", outline = true })
	kit:image(left, "cane", 7, 151, 16, 16)
	local bar = kit:bar(left, 26, 152, 166, 14, C.pink, true)
	local later = kit:text(left, `PICK ITS FLAVOR AT LEVEL {Season.LEVELS}`, 20, 170, 160, 34, { align = "center", color = C.muted, wrap = true })
	local main = kit:button(left, 7, 170, 186, 34, {
		onTap = function()
			local season = state.season
			if season and season.ownsPass then
				showFlavors()
			else
				showPass()
			end
		end,
	})

	-- ... and the levels on the right -------------------------------------------------------------
	for i, label in { "FREE", "PASS" } do
		local tag = kit:image(seasonPage, "card", 204, 16 + (i - 1) * (CELL_H + 2), 44, CELL_H)
		kit:image(tag, if i == 1 then "gift" else "crown", 8, 12, 28, 28)
		kit:text(tag, label, 0, 48, 44, 9, { align = "center", color = if i == 1 then C.white else C.gold })
	end
	type Cell = (season: Types.Season) -> ()
	-- "Claim all" may take 60 rewards, but only the ones on screen should sparkle.
	local function inView(frame: Frame): boolean
		local list = frame.Parent :: ScrollingFrame
		local x = frame.Position.X.Offset - list.CanvasPosition.X
		return x > -frame.Size.X.Offset and x < list.Size.X.Offset
	end
	local track = kit:grid(seasonPage, 251, 0, 319, 170, CELL_W, 166, function(frame)
		local header = kit:text(frame, "", 0, 3, CELL_W, 9, { align = "center" })
		local cells: { Cell } = {}
		local level = 0
		local function addCell(track: string, y: number)
			local reward = Season.reward(info, track, level)
			local ready = false
			local root = kit:tap(frame, "slot", 0, y, CELL_W, CELL_H, nil, function()
				local season = state.season
				if ready then
					ctx.act("claimSeason", track, level)
				elseif track == "pass" and season and not season.ownsPass then
					showPass()
				end
			end)
			local items = Parts.seasonRewards(reward)
			local lines = {}
			for i, item in items do
				lines[i] = string.upper(item.text)
			end
			local shown = items[1]
			if shown.dragon then
				local _, draw = kit:dragon(root, 22, 4, 32, "bust")
				draw(if reward.star then lookOf(info, first) else shown.dragon, dragonInfo(shown.dragon).element)
				if reward.star then
					kit:icon(root, "star", 48, 5, 1, C.gold)
				end
			else
				kit:setReward(kit:image(root, "gem", 23, 5, 30, 30), shown)
			end
			kit:text(root, table.concat(lines, " "), 2, 37, CELL_W - 4, 22, { align = "center", wrap = true })
			local claim = kit:image(root, "pill", 9, 59, 58, 13, C.green)
			kit:text(claim, "CLAIM", 0, 0, 58, 13, { align = "center", outline = true })
			local ring = kit:image(root, "select", -1, -1, CELL_W + 2, CELL_H + 2, C.gold)
			local lock = kit:icon(root, "lock", CELL_W - 15, 5)
			local dim = kit:box(root, 3, 3, CELL_W - 6, CELL_H - 6, { BackgroundTransparency = 0.45, BackgroundColor3 = C.ink })
			local check = kit:image(root, "check", 23, 8, 30, 24, C.good)
			local had = true -- until the first look at the season
			table.insert(cells, function(season)
				local reached = level <= season.level
				local taken = season.claimed[track][tostring(level)] == true
				local open = track == "free" or season.ownsPass
				ready = reached and open and not taken
				if winter and taken and not had and inView(frame) then
					Winter.burst(kit, frame, CELL_W / 2, y + 20)
				end
				had = taken
				kit:setSprite(root, "slot", if ready then C.green elseif track == "pass" then C.gold elseif winter then ICE else C.main)
				claim.Visible, ring.Visible = ready, ready
				dim.Visible, check.Visible = taken, taken
				lock.Visible = not open
			end)
		end
		return function(item: number)
			local season = state.season
			if level == 0 then
				level = item
				addCell("free", 16)
				addCell("pass", 16 + CELL_H + 2)
			end
			if season then
				header.Text = if table.find(growth, level) then level .. " GROWS" elseif level == flavorAt then level .. " FLAVOR" else "LEVEL " .. level
				header.TextColor3 = if level <= season.level then C.gold else C.muted
				for _, update in cells do
					update(season)
				end
			end
		end
	end, { ScrollingDirection = Enum.ScrollingDirection.X, ScrollBarImageColor3 = if winter then ICE else C.main })
	local hint = kit:text(seasonPage, "", 206, 174, 210, 33, { color = C.muted, wrap = true })
	local claimAll = kit:button(seasonPage, 420, 174, 150, 34, {
		color = C.green,
		onTap = function()
			ctx.act("claimSeasonAll")
		end,
	})

	-- Candy shop --------------------------------------------------------------------------------
	local shopPage = kit:box(page, 0, 32, 570, 208)
	local shopCards: { (Types.Season) -> () } = {}
	for i, item in info.shop do
		local card = kit:image(shopPage, "card", (i - 1) * 114.5, 0, 112, 170)
		local reward = Parts.seasonRewards(item.reward)[1]
		local form = if reward.dragon then dragonInfo(reward.dragon) else nil
		local plate = kit:image(card, "slot", 13, 7, 86, 76, if form then Theme.Rarity[form.rarity] or C.main else C.main)
		if reward.dragon then
			local _, draw = portrait(kit, plate, 4, 3, 78, 71, 80)
			draw(reward.dragon, (form :: any).element)
			if item.reward.star then
				kit:image(plate, "star", 58, 48, 24, 24, C.gold)
			end
		else
			kit:setReward(kit:image(plate, "gem", 17, 12, 52, 52), reward)
		end
		local name = if form then string.upper(form.displayName) else string.upper(reward.text)
		kit:text(card, if item.reward.star then "STAR FOR" else name, 2, 88, 108, 9, { align = "center", color = C.gold, outline = true })
		local under = if item.reward.star then name elseif form then string.upper(form.rarity) elseif state.summon.balance then "NOT FOR SUMMONS" else ""
		kit:text(card, under, 2, 99, 108, 9, { align = "center", color = if item.reward.star or not form then C.white else Theme.Rarity[form.rarity], fit = true })
		local count = kit:text(card, "", 2, 114, 108, 9, { align = "center", color = C.muted })
		local buy = kit:button(card, 6, 129, 100, 34, {
			color = C.green,
			onTap = function()
				ctx.act("buySeasonItem", item.id)
			end,
		})
		local price = Parts.price(kit, buy, "cane", 100, 7)
		shopCards[i] = function(season)
			local had = season.bought[item.id] or 0
			local gone = had >= item.limit
			local needs = item.needs and (season.bought[item.needs] or 0) == 0
			count.Text = if needs then "NEEDS DRAGON" elseif item.limit == 1 then "ONLY ONE" else `{had}/{item.limit} BOUGHT`
			price(if gone then (if item.limit == 1 then "OWNED" else "ALL BOUGHT") else tostring(item.cost))
			buy.setEnabled(not gone and not needs and season.canes >= item.cost)
		end
	end
	local earn = Season.Earn
	kit:text(shopPage, `EARN {earn.quest} CANES PER DAILY QUEST, {earn.allQuests} MORE FOR ALL OF THEM, AND 1 PER {earn.killsPerCane} KILLS. LEFT OVER AT THE END: FREE CANES BECOME GOLD, PASS CANES GEMS.`, 4, 174, 410, 33, { color = C.muted, wrap = true })
	kit:button(shopPage, 420, 174, 150, 34, {
		color = C.teal,
		text = "DAILY QUESTS",
		onTap = function()
			ctx.open("Quests", "Daily")
		end,
	})

	local levels = {}
	for level = 1, Season.LEVELS do
		levels[level] = level
	end

	local function refreshTimer()
		local season = state.season
		timer.Text = if season then `{string.upper(info.eventName)} ENDS IN {Format.time(season.endsAt - ctx.now())}` else ""
	end

	function refresh()
		local season = state.season or nil
		page.Visible, over.Visible = season ~= nil, season == nil
		if not season then
			return
		end
		local ready = Parts.seasonReady(season)
		local mayChoose = season.ownsPass and season.level >= Season.LEVELS
		for id, def in tabs do
			kit:setSprite(def.root, "tile", if id == tab then C.amber else C.main)
		end
		tabs.Season.dot.Visible = #ready > 0 or mayChoose and not season.flavor
		tabs.Shop.dot.Visible = false
		canes.Text = Format.short(season.canes)
		seasonPage.Visible, shopPage.Visible = tab == "Season", tab == "Shop"

		drawDragon(lookOf(info, season), passInfo.element)
		local sprite = dragon:FindFirstChild("Sprite") :: ImageLabel
		sprite.ImageTransparency = if season.ownsPass then 0 else 0.45
		asleep.Visible = not season.ownsPass
		local nextGrowth: number? = nil
		for _, at in growth do
			if season.level < at and not nextGrowth then
				nextGrowth = at
			end
		end
		mood.Text = if not season.ownsPass
			then "ASLEEP: NEEDS THE PASS"
			elseif nextGrowth then "GROWS AT LEVEL " .. nextGrowth
			elseif season.flavor then string.upper(season.flavor) .. " FLAVOR"
			elseif season.level < flavorAt then "FLAVOR AT LEVEL " .. flavorAt
			else "FULLY GROWN"
		levelText.Text = `LEVEL {season.level} OF {Season.LEVELS}`
		bar.set(season.progress / math.max(1, season.perLevel));
		(bar.label :: TextLabel).Text = if season.level >= Season.LEVELS then "DONE" else season.progress .. "/" .. season.perLevel
		main.root.Visible = not season.ownsPass or mayChoose
		later.Visible = not main.root.Visible
		if season.ownsPass then
			main.setText(if season.flavor then "CHANGE FLAVOR" else "CHOOSE FLAVOR")
			main.setColor(C.amber)
		else
			local item = product()
			main.setText(if item then "GET THE PASS " .. Format.robux(item.price) else "SEE THE PASS")
			main.setColor(C.green)
		end

		track.set(levels)
		hint.Text = if season.ownsPass then "WHAT YOU DON'T CLAIM COMES BY ITSELF WHEN THE SEASON ENDS." else "THE FREE ROW IS FOR EVERYONE. TAP A PASS REWARD TO SEE THE PASS."
		claimAll.setText(if #ready > 0 then `CLAIM ALL ({#ready})` else "NOTHING TO CLAIM")
		claimAll.setEnabled(#ready > 0)
		for _, update in shopCards do
			update(season)
		end
	end
	refresh()
	-- Starts at the first reward to claim, or else at the player's level.
	local ready = Parts.seasonReady(first)
	local start = if ready[1] then ready[1].level else first.level
	local target = Vector2.new(kit:px(math.clamp(start - 2, 0, Season.LEVELS - 4) * (CELL_W + 3)), 0)
	track.root.CanvasPosition = target
	-- Roblox resets the position of a list that has no layout yet, and the list is smaller while the
	-- window opens, so set it until it stays.
	task.spawn(function()
		local stayed, opened = 0, os.clock() + Kit.APPEARED
		for _ = 1, 60 do
			task.wait()
			if not track.root.Parent then
				return
			end
			stayed = if math.abs(track.root.CanvasPosition.X - target.X) < 2 and os.clock() > opened then stayed + 1 else 0
			if stayed == 3 then
				return
			end
			track.root.CanvasPosition = target
		end
	end)
	ctx.onTick(refreshTimer)
	return function(changed: Context.Changed?)
		if not changed or changed.season or changed.shop or changed.summon then
			refresh()
		end
	end
end

local screen: Context.Screen = { title = "WINTER EVENT", icon = "gift", winter = true, build = build }
return screen
