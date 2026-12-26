--!strict
-- Made-up data and a pretend server, so every screen can be opened and tapped before the real
-- systems exist. Used by the preview tool and by tests; never by the live game.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local Codex = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Codex"))
local Pets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Pets"))
local Parts = require(script.Parent:WaitForChild("Parts"))
local Store = require(script.Parent:WaitForChild("Store"))
local Types = require(script.Parent:WaitForChild("Types"))

local Sample = {}

local function dragon(uid: string, name: string, rarity: string, element: string, role: string, level: number, stars: number, slots: number): Types.Dragon
	return {
		uid = uid, name = name, art = name, rarity = rarity, element = element, role = role,
		level = level, maxLevel = 50 + stars * 10, stars = stars, tier = 0, copies = 1 + stars,
		hp = math.floor(180 * 1.1 ^ level), power = math.floor(14 * 1.12 ^ level),
		stage = if level >= 20 then "Juvenile" else "Hatchling",
		levelCost = math.floor(25 * 1.15 ^ level), gearSlots = slots,
	}
end

local function gear(uid: string, name: string, slot: string, rarity: string, level: number, stat: string, bonuses: { string }, wornBy: string?, ability: string?, abilityText: string?): Types.Gear
	return {
		uid = uid, name = name, slot = slot, rarity = rarity, level = level, maxLevel = 15, stat = stat, bonuses = bonuses,
		wornBy = wornBy, ability = ability, abilityText = abilityText, upgradeCost = 200 * (level + 1), upgradeEssence = 3 * (level + 1), salvage = 5 * (level + 1),
	}
end

local function odds(name: string, element: string, rarity: string, chance: number, tenth: number): Types.DragonOdds
	return { id = name, name = name, art = name, element = element, rarity = rarity, chance = chance, tenth = tenth }
end

-- A codex with the first few of everything owned.
local function codex(): { Types.CodexWorld }
	local worlds = {}
	for w = 1, 8 do
		local dragons, gear = Codex.dragonsOf(w, "Ember"), Codex.gearOf(w)
		local haveD, haveG = ({ 8, 3 })[w] or 0, ({ 7, 2 })[w] or 0
		local rewards: { Types.CodexReward } = {}
		for _, kind in { "dragons", "gear" } do
			local have, total = if kind == "dragons" then haveD else haveG, if kind == "dragons" then #dragons else #gear
			for _, tier in Codex.TIERS do
				local need = math.ceil(total * Codex.SHARE[tier])
				local claimed = kind == "gear" and tier == "half" and w == 1
				table.insert(rewards, { kind = kind, tier = tier, need = need, reward = Codex.Rewards[kind][tier], ready = need > 0 and have >= need and not claimed, claimed = claimed })
			end
		end
		worlds[w] = {
			dragons = { have = haveD, total = #dragons, owned = table.move(dragons, 1, haveD, 1, {}) },
			gear = { have = haveG, total = #gear, owned = table.move(gear, 1, haveG, 1, {}) },
			rewards = rewards,
		}
	end
	return worlds
end

function Sample.state(now: number): Types.State
	return {
		player = { level = 27, xp = 26461, xpNeeded = 27868, gold = 48230, gems = 2350, essence = 340, starDust = 214 },
		wave = { world = 1, worldName = "Greenvale Meadows", wave = 34, best = 41, boss = false },
		controls = { paused = false, speed = 2, auto = true },
		social = { online = 6, friendsBoost = 0.1 },
		worldBoss = {
			here = true, endsAt = now + 2544, nextAt = now + 7044, bossId = "Grumblemill", canFight = true, rewardsLeft = 1, rewardsPerDay = 2, lastRank = "Gold", lastDamage = 48200,
			board = { { name = "Player_One", damage = 1243000, rank = "Mythic" }, { name = "TwentyLettersLongAB1", damage = 402000, rank = "Diamond" }, { name = "You", damage = 48200, rank = "Gold" } },
		},
		dragons = {
			dragon("d1", "Hearthscale", "Rare", "Fire", "Guardian", 22, 1, 2),
			dragon("d2", "Ember", "Rare", "Fire", "Striker", 24, 2, 2),
			dragon("d3", "Blazehorn", "Legendary", "Fire", "Breath", 18, 0, 5),
			dragon("d4", "Sproutwing", "Rare", "Nature", "Mystic", 21, 1, 2),
			dragon("d5", "Frostnip", "Rare", "Frost", "Guardian", 12, 0, 2),
			dragon("d6", "Sunpetal", "Epic", "Nature", "Mystic", 9, 0, 3),
			dragon("d7", "Bramblefang", "Epic", "Nature", "Striker", 11, 1, 3),
			dragon("d8", "Clovertail", "Uncommon", "Nature", "Mystic", 8, 3, 1),
			dragon("d9", "Cinderpup", "Common", "Fire", "Striker", 14, 5, 1),
			dragon("d10", "Mossling", "Common", "Nature", "Guardian", 6, 2, 1),
			dragon("d11", "Pyrecrest", "Mythic", "Fire", "Mystic", 1, 0, 6),
			dragon("d13", "Goldenroot", "Secret", "Nature", "Breath", 1, 0, 7),
			dragon("d12", "Gloomfin", "Uncommon", "Shadow", "Breath", 3, 0, 1),
		},
		team = { "d1", "d2", "d3", "d4" },
		teamSize = 4,
		fighting = { "d1", "d2", "d3", "d4" },
		autoNest = false,
		gear = {
			gear("g1", "Legendary Claws", "Claws", "Legendary", 6, "+184 POWER", { "+8% CRIT", "+12% FIRE", "+5% SPEED" }, "d3", "Lava Rend", "Three fire slashes every 12 seconds"),
			gear("g2", "Epic Saddle", "Saddle", "Epic", 4, "+620 HEALTH", { "+6% HEALTH", "+4% GOLD" }, "d3"),
			gear("g3", "Rare Armor", "Armor", "Rare", 3, "+210 HEALTH", { "+3% HEALTH" }, "d3"),
			gear("g4", "Rare Saddle", "Saddle", "Rare", 5, "+340 HEALTH", { "+2% GOLD" }, "d2"),
			gear("g5", "Mythic Helm", "Helm", "Mythic", 0, "+24% HEALTH +12% DEFENSE", { "+15% GEAR FIND", "+9% ATK SPEED", "+7% GOLD FIND" }, nil, "Judgement Ray", "A beam of light across the whole screen"),
			gear("g6", "Common Saddle", "Saddle", "Common", 0, "+40 HEALTH", {}),
			gear("g7", "Uncommon Tail", "Tail", "Uncommon", 1, "+6% SPEED", { "+2% POWER" }),
			gear("g8", "Epic Wings", "Wings", "Epic", 0, "+18% ENERGY", { "+5% SPEED", "+4% CRIT" }),
			gear("g9", "Rare Charm", "Charm", "Rare", 2, "+8% GEAR FIND", { "+3% GOLD" }),
			gear("g10", "Uncommon Helm", "Helm", "Uncommon", 0, "+32 POWER", { "+1% CRIT" }),
			gear("g11", "Common Armor", "Armor", "Common", 0, "+55 HEALTH", {}),
			gear("g13", "Common Saddle", "Saddle", "Common", 0, "+6% HEALTH", {}),
			gear("g14", "Common Saddle", "Saddle", "Common", 2, "+7% HEALTH", {}),
			gear("g12", "Rare Claws", "Claws", "Rare", 0, "+66 POWER", { "+3% CRIT" }),
		},
		gearUnlock = { "Common", "Rare", "Epic", "Legendary", "Legendary", "Mythic", "Secret" },
		eggs = {
			{ uid = "e1", rarity = "Epic", name = "Greenvale Egg", hatchTime = 1800 },
			{ uid = "e2", rarity = "Rare", name = "Greenvale Egg", hatchTime = 300 },
			{ uid = "e3", rarity = "Uncommon", name = "Greenvale Egg", hatchTime = 30 },
			{ uid = "e4", rarity = "Uncommon", name = "Greenvale Egg", hatchTime = 30 },
			{ uid = "e5", rarity = "Common", name = "Greenvale Egg", hatchTime = 5 },
			{ uid = "e6", rarity = "Mythic", name = "Boss Egg", hatchTime = 21600 },
		},
		nests = {
			{ unlocked = true, egg = { uid = "n1", rarity = "Legendary", name = "Boss Egg", hatchTime = 7200 }, readyAt = now + 4215 },
			{ unlocked = true, egg = { uid = "n2", rarity = "Rare", name = "Greenvale Egg", hatchTime = 300 }, readyAt = now - 5 },
			{ unlocked = true },
			{ unlocked = false, unlockText = "EXTRA NEST PASS" },
		},
		summon = {
			open = true,
			banner = "Summon Altar",
			costOne = 100,
			costTen = 900,
			tenGuarantee = "Rare",
			odds = {
				{ rarity = "Common", chance = 0.5 },
				{ rarity = "Uncommon", chance = 0.28 },
				{ rarity = "Rare", chance = 0.15 },
				{ rarity = "Epic", chance = 0.055 },
				{ rarity = "Legendary", chance = 0.013 },
				{ rarity = "Mythic", chance = 0.0018 },
				{ rarity = "Secret", chance = 0.0002 },
			},
			tenthOdds = {
				{ rarity = "Common", chance = 0 },
				{ rarity = "Uncommon", chance = 0 },
				{ rarity = "Rare", chance = 0.93 },
				{ rarity = "Epic", chance = 0.055 },
				{ rarity = "Legendary", chance = 0.013 },
				{ rarity = "Mythic", chance = 0.0018 },
				{ rarity = "Secret", chance = 0.0002 },
			},
			dragonOdds = {
				odds("Mossling", "Nature", "Common", 0.25, 0),
				odds("Cinderpup", "Fire", "Common", 0.25, 0),
				odds("Clovertail", "Nature", "Uncommon", 0.28, 0),
				odds("Ember", "Fire", "Rare", 0.05, 0.31),
				odds("Frostnip", "Frost", "Rare", 0.05, 0.31),
				odds("Sproutwing", "Nature", "Rare", 0.05, 0.31),
				odds("Bramblefang", "Nature", "Epic", 0.0275, 0.0275),
				odds("Sunpetal", "Nature", "Epic", 0.0275, 0.0275),
				odds("Blazehorn", "Fire", "Legendary", 0.013, 0.013),
				odds("Voltwhisk", "Storm", "Mythic", 0.0009, 0.0009),
				odds("Dawnmane", "Light", "Mythic", 0.0009, 0.0009),
				odds("Nebulith", "Shadow", "Secret", 0.0002, 0.0002),
			},
			free = 1,
			legendaryIn = 23,
			mythicIn = 243,
			dustNeeded = 600,
		},
		pets = {
			{ uid = "LeafFairy", count = 1, golden = false, equipped = true },
			{ uid = "FireSprite", count = 5, golden = false, equipped = false },
			{ uid = "CloudPuff", count = 2, golden = true, equipped = false },
			{ uid = "StormWyvern", count = 1, golden = false, equipped = false },
			{ uid = "CrystalBeetle", count = 3, golden = false, equipped = true },
			{ uid = "MoonFairyQueen", count = 1, golden = false, equipped = false },
		},
		petSlots = 2,
		codex = { worlds = codex() },
		levelAll = { levels = 12, gold = 7420 },
		tutorial = { step = 7, done = true, altarOpen = true },
		daily = {
			resetsAt = now + 3600 * 5 + 720,
			login = { canClaim = true, day = 3, claimedToday = false, calendar = {
				{ gems = 30 },
				{ goldMinutes = 10 },
				{ gems = 40 },
				{ egg = "Uncommon" },
				{ gems = 50 },
				{ goldMinutes = 20 },
				{ gems = 60, egg = "Epic" },
			} :: { Types.Payout } },
			quests = {
				{ id = "Kills", text = "DEFEAT 180 ENEMIES", goal = 180, progress = 96, done = false, claimed = false, reward = { gems = 30, goldMinutes = 5 } :: Types.Payout },
				{ id = "Hatch", text = "HATCH 2 EGGS", goal = 2, progress = 2, done = true, claimed = true, reward = { gems = 40 } :: Types.Payout },
				{ id = "Bosses", text = "BEAT 3 BOSSES", goal = 3, progress = 3, done = true, claimed = false, reward = { gems = 40, goldMinutes = 10 } },
			},
			allDone = { reward = { gems = 30, secretKeys = 1 }, claimed = false },
			weekly = {
				resetsAt = now + 86400 * 3 + 3600 * 5 + 720,
				quests = {
					{ id = "WeekKills", text = "DEFEAT 7500 ENEMIES THIS WEEK", goal = 7500, progress = 3120, done = false, claimed = false, reward = { gems = 80, goldMinutes = 30 } :: Types.Payout },
					{ id = "WeekHatch", text = "HATCH 15 EGGS THIS WEEK", goal = 15, progress = 15, done = true, claimed = false, reward = { gems = 100, egg = "Rare" } :: Types.Payout },
					{ id = "WeekUltimates", text = "USE 900 ULTIMATES THIS WEEK", goal = 900, progress = 900, done = true, claimed = true, reward = { gems = 80 } :: Types.Payout },
				},
				allDone = { reward = { gems = 150, egg = "Epic", secretKeys = 1 }, claimed = false },
			},
		},
		season = {
			id = "Season1",
			endsAt = now + 86400 * 51 + 3600 * 5,
			canes = 1240,
			level = 11,
			progress = 90,
			perLevel = 150,
			ownsPass = false,
			claimed = { free = { ["1"] = true, ["2"] = true, ["3"] = true, ["4"] = true, ["5"] = true, ["6"] = true, ["7"] = true, ["8"] = true, ["9"] = true }, pass = {} },
			bought = { Gingerscale = 1, GingerscaleStar = 2 },
			look = 2,
		},
		rush = { tickets = 1, nextTicketAt = now + 3600 * 7, lineup = 3, best = 2 },
		secret = { keys = 1, fragments = { Goldenroot = 100, Borealyx = 34 }, needed = 100 },
		petEgg = { cost = 5000 },
		worlds = {
			{ id = 1, name = "Greenvale Meadows", element = "Nature", unlocked = true, best = 41 },
			{ id = 2, name = "Frostfang Peaks", element = "Frost", unlocked = true, best = 12, lockText = "Beat the boss of world 1" },
			{ id = 3, name = "Emberforge", element = "Fire", unlocked = false, best = 0, lockText = "Beat the boss of world 2" },
			{ id = 4, name = "Tidecrown Depths", element = "Frost", unlocked = false, best = 0, lockText = "Beat the boss of world 3" },
			{ id = 5, name = "Crystal Fae Woods", element = "Nature", unlocked = false, best = 0, lockText = "Beat the boss of world 4" },
			{ id = 6, name = "Storm Spires", element = "Storm", unlocked = false, best = 0, lockText = "Beat the boss of world 5" },
			{ id = 7, name = "Skyhaven Heaven", element = "Light", unlocked = false, best = 0, lockText = "Beat the boss of world 6" },
			{ id = 8, name = "The Void Rift", element = "Shadow", unlocked = false, best = 0, lockText = "Beat the boss of world 7" },
		},
		shop = {
			{ key = "LaunchPack", section = "Packs", name = "Launch Pack", text = "Blazehorn, Legendary dragon, 2,500 Gems and 5 Instant Hatches (up to 2 h).", icon = "chest", art = "Blazehorn", price = 399, tag = "ONE TIME", endsAt = now + 7 * 86400 + 5 * 3600, saving = 32 },
			{ key = "HatcheryPack", section = "Packs", name = "Hatchery Pack", text = "3 Instant Hatches (up to 2 h), 2 (up to 6 h), 1 (up to 12 h). You have 6.", icon = "egg_nest", price = 99, saving = 51 },
			{ key = "StarterPack", section = "Packs", name = "Starter Pack", text = "Sunpetal, an Epic dragon, and 500 Gems. One per player.", icon = "chest", art = "Sunpetal", price = 199, tag = "ONE TIME", owned = true },
			{ key = "FrostPack", section = "Packs", name = "Frost Pack", text = "Crystalmane, Epic dragon, and 1,200 Gems. One per player.", icon = "chest", art = "Crystalmane", price = 299, tag = "ONE TIME" },
			{ key = "GlacierPack", section = "Packs", name = "Glacier Pack", text = "Glaciarch, Legendary dragon, and 4,000 Gems. One per player.", icon = "chest", art = "Glaciarch", price = 699, tag = "ONE TIME", saving = 12 },
			{ key = "Gems400", section = "Gems", name = "Pouch of Gems", text = "400 Gems", icon = "gem", price = 99 },
			{ key = "Gems900", section = "Gems", name = "Sack of Gems", text = "900 Gems", icon = "gem", price = 199 },
			{ key = "Gems2000", section = "Gems", name = "Chest of Gems", text = "2,000 Gems", icon = "chest", price = 399 },
			{ key = "Gems5500", section = "Gems", name = "Dragon Hoard", text = "5,500 Gems", icon = "chest", price = 999 },
			{ key = "Gems12000", section = "Gems", name = "Royal Vault", text = "12,000 Gems. These Gems can't be used for summons.", icon = "chest", price = 1999 },
			{ key = "Season1", section = "Season", name = "Season 1 Pass", text = "", icon = "crown", price = 499 },
			{ key = "VIP", section = "Passes", name = "VIP", text = "10 hours of offline earnings instead of 8, +10% Gold, and a VIP chat tag.", icon = "crown", price = 399, owned = true },
			{ key = "ExtraNest", section = "Passes", name = "Extra Nest", text = "One more nest in your Hatchery, so one more egg can hatch at a time.", icon = "nest", price = 249 },
			{ key = "Speed3x", section = "Passes", name = "3x Speed Early", text = "Use 3x speed right away. Everyone unlocks 3x speed for free at world 3.", icon = "storm", price = 99 },
			{ key = "AutoHatch", section = "Passes", name = "Auto-Hatch", text = "Eggs from your bag go into free nests on their own.", icon = "egg_nest", price = 199 },
		},
		needsStarter = false,
		badges = { Eggs = true, Shop = true },
	}
end

-- Answers the UI's requests by changing the sample state the way the real server would.
function Sample.actions(store: Store.Store, now: () -> number, getApp: () -> any): Types.Actions
	local state = store.state
	local function spend(currency: string, amount: number): boolean
		local player = table.clone(state.player) :: any
		if player[currency] < amount then
			getApp().toast("Not enough " .. currency)
			return false
		end
		player[currency] -= amount
		store:patch({ player = player })
		return true
	end
	local function find(list: { any }, uid: string): (any, number)
		for i, item in list do
			if item.uid == uid then
				return item, i
			end
		end
		return nil, 0
	end
	local function prize(source: any, isNew: boolean)
		return { name = source.name, art = source.art, rarity = source.rarity, element = source.element, isNew = isNew }
	end

	return {
		setPaused = function(on)
			store:patch({ controls = { paused = on, speed = state.controls.speed, auto = state.controls.auto } })
		end,
		setSpeed = function()
			store:patch({ controls = { paused = state.controls.paused, speed = state.controls.speed % 3 + 1, auto = state.controls.auto } })
		end,
		setAuto = function(on)
			store:patch({ controls = { paused = state.controls.paused, speed = state.controls.speed, auto = on } })
		end,
		chooseStarter = function()
			store:patch({ needsStarter = false })
		end,
		levelDragon = function(uid)
			local d, i = find(state.dragons, uid)
			if d and d.level < d.maxLevel and spend("gold", d.levelCost) then
				state.dragons[i] = dragon(d.uid, d.name, d.rarity, d.element, d.role, d.level + 1, d.stars, d.gearSlots)
				store:patch({ dragons = state.dragons })
			end
		end,
		mergeDragon = function(uid)
			local d, i = find(state.dragons, uid)
			if d and select(2, Parts.nextMerge(d)) then
				local merged = table.clone(d)
				merged.tier = (d.tier or 0) + 1
				state.dragons[i] = merged
				store:patch({ dragons = state.dragons })
				getApp().showMerge({ name = d.name, art = d.art, element = d.element, tier = merged.tier })
			end
		end,
		claimCodex = function(world, kind, tier)
			for _, reward in (state.codex :: any).worlds[world].rewards do
				if reward.kind == kind and reward.tier == tier then
					reward.ready, reward.claimed = false, true
				end
			end
			store:patch({ codex = state.codex })
		end,
		loadLeaderboard = function(board)
			local entries = {}
			for i = 1, 14 do
				entries[i] = { rank = i, userId = i, name = "Player_" .. i, value = if board == "WorldBoss" then 9100000 // i else 51 - i }
			end
			store:patch({ leaderboard = { board = board, entries = entries, mine = { value = 34, rank = 17 }, enabled = true } })
		end,
		startWorldBoss = function()
			local visit = table.clone(state.worldBoss :: Types.WorldBossVisit)
			visit.canFight, visit.fought = false, true
			store:patch({ worldBoss = visit })
		end,
		levelAll = function()
			for i, d in state.dragons do
				if table.find(state.team, d.uid) and d.level < math.min(d.maxLevel, state.player.level) then
					state.dragons[i] = dragon(d.uid, d.name, d.rarity, d.element, d.role, d.level + 1, d.stars, d.gearSlots)
				end
			end
			store:patch({ dragons = state.dragons })
		end,
		swapTeam = function(outUid, inUid)
			local team = table.clone(state.team)
			team[table.find(team, outUid) or 1] = inUid
			store:patch({ team = team })
		end,
		setTeam = function(team)
			store:patch({ team = team })
		end,
		toggleTeam = function(uid)
			local at = table.find(state.team, uid)
			if at and #state.team > 1 then
				table.remove(state.team, at)
			elseif not at and #state.team < state.teamSize then
				table.insert(state.team, uid)
			end
			store:patch({ team = state.team })
		end,
		equipGear = function(dragonUid, gearUid)
			local piece = find(state.gear, gearUid)
			if piece then
				for _, other in state.gear do
					if other.wornBy == dragonUid and other.slot == piece.slot then
						other.wornBy = nil
					end
				end
				piece.wornBy = dragonUid
				store:patch({ gear = state.gear })
			end
		end,
		unequipGear = function(uid)
			local piece = find(state.gear, uid)
			if piece then
				piece.wornBy = nil
				store:patch({ gear = state.gear })
			end
		end,
		upgradeGear = function(uid)
			local piece = find(state.gear, uid)
			if piece and piece.level < piece.maxLevel and spend("gold", piece.upgradeCost) then
				piece.level += 1
				piece.upgradeCost = 200 * (piece.level + 1)
				store:patch({ gear = state.gear })
			end
		end,
		salvageGear = function(uid)
			local piece, i = find(state.gear, uid)
			if piece and not piece.wornBy then
				table.remove(state.gear, i)
				spend("essence", -piece.salvage)
				store:patch({ gear = state.gear })
			end
		end,
		fuseGear = function(uids)
			local first = find(state.gear, uids[1])
			local nextRarity = first and Theme.RarityOrder[(table.find(Theme.RarityOrder, first.rarity) or 7) + 1]
			if first and nextRarity then
				for _, uid in uids do
					local _, i = find(state.gear, uid)
					table.remove(state.gear, i)
				end
				table.insert(state.gear, gear("fused" .. first.uid, nextRarity .. " " .. first.slot, first.slot, nextRarity, 0, first.stat, {}))
				store:patch({ gear = state.gear })
			end
		end,
		placeEgg = function(uid)
			local egg, i = find(state.eggs, uid)
			for _, nest in state.nests do
				if egg and nest.unlocked and not nest.egg then
					nest.egg = egg
					nest.readyAt = now() + egg.hatchTime
					table.remove(state.eggs, i)
					store:patch({ eggs = state.eggs, nests = state.nests })
					return
				end
			end
		end,
		quoteSkip = function(_, show)
			show({ gems = 60, robux = 19, ownsSkip = false, odds = {
				{ id = "Blazehorn", name = "Blazehorn", art = "Blazehorn", element = "Fire", rarity = "Legendary", chance = 0.5 },
				{ id = "Thornmane", name = "Thornmane", art = "Thornmane", element = "Nature", rarity = "Legendary", chance = 0.5 },
			} })
		end,
		skipNest = function(i, with)
			if with ~= "Gems" or spend("gems", 60) then
				state.nests[i].readyAt = now()
				store:patch({ nests = state.nests })
			end
		end,
		summon = function(count, free)
			if free or spend("gems", if count == 10 then state.summon.costTen else state.summon.costOne) then
				local prizes = {}
				for i = 1, count do
					prizes[i] = prize(state.dragons[(i * 5) % #state.dragons + 1], i % 4 == 0)
				end
				getApp().showSummon(prizes)
			end
		end,
		claimQuest = function(id)
			local daily = state.daily :: Types.Daily
			for _, quest in daily.quests do
				quest.claimed = quest.claimed or quest.id == id
			end
			store:patch({ daily = daily })
		end,
		claimWeeklyQuest = function(id)
			local daily = state.daily :: any
			for _, quest in daily.weekly.quests do
				quest.claimed = quest.claimed or quest.id == id
			end
			store:patch({ daily = daily })
		end,
		claimWeeklyBonus = function()
			local daily = state.daily :: any
			daily.weekly.allDone.claimed = true
			store:patch({ daily = daily })
		end,
		claimDailyBonus = function()
			local daily = state.daily :: Types.Daily
			daily.allDone.claimed = true
			store:patch({ daily = daily })
		end,
		claimLogin = function()
			local daily = state.daily :: Types.Daily
			daily.login.canClaim, daily.login.claimedToday = false, true
			store:patch({ daily = daily })
		end,
		claimSeason = function(track, level)
			local season: any = state.season
			season.claimed[track][tostring(level)] = true
			store:patch({ season = season })
		end,
		claimSeasonAll = function()
			local season: any = state.season
			for _, claim in Parts.seasonReady(season) do
				season.claimed[claim.track][tostring(claim.level)] = true
			end
			store:patch({ season = season })
		end,
		buySeasonItem = function(id)
			local season: any = state.season
			season.bought[id] = (season.bought[id] or 0) + 1
			store:patch({ season = season })
		end,
		chooseFlavor = function(flavor)
			local season: any = state.season
			season.flavor = flavor
			store:patch({ season = season })
		end,
		startRush = function()
			local rush = table.clone(state.rush :: any)
			rush.tickets, rush.stage = 0, 1
			store:patch({ rush = rush })
		end,
		useSecretKey = function()
			local secret: any = table.clone(state.secret :: any)
			secret.keys -= 1
			store:patch({ secret = secret })
		end,
		hatchFragments = function(id)
			local secret: any = table.clone(state.secret :: any)
			secret.fragments = table.clone(secret.fragments)
			secret.fragments[id] -= secret.needed
			store:patch({ secret = secret })
		end,
		buyPetEgg = function()
			if spend("gold", state.petEgg.cost) then
				state.pets[2].count += 1
				store:patch({ pets = state.pets })
			end
		end,
		togglePet = function(uid)
			local pet = find(state.pets, uid)
			pet.equipped = not pet.equipped
			store:patch({ pets = state.pets })
		end,
		mergePet = function(uid)
			local pet = find(state.pets, uid)
			pet.count -= Pets.MERGE_COUNT
			pet.golden = true
			store:patch({ pets = state.pets })
		end,
		menuSeen = function(menu)
			state.badges[menu] = nil
			store:patch({ badges = state.badges })
		end,
	}
end

return Sample
