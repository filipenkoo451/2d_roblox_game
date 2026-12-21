--!strict
-- Made-up data and a pretend server, so every screen can be opened and tapped before the real
-- systems exist. Used by the preview tool and by tests; never by the live game.

local Store = require(script.Parent:WaitForChild("Store"))
local Types = require(script.Parent:WaitForChild("Types"))

local Sample = {}

local function dragon(uid: string, name: string, rarity: string, element: string, role: string, level: number, stars: number, slots: number): Types.Dragon
	return {
		uid = uid, name = name, art = name, rarity = rarity, element = element, role = role,
		level = level, maxLevel = 50 + stars * 10, stars = stars,
		hp = math.floor(180 * 1.1 ^ level), power = math.floor(14 * 1.12 ^ level),
		levelCost = math.floor(25 * 1.15 ^ level), gearSlots = slots,
	}
end

local function gear(uid: string, name: string, slot: string, rarity: string, level: number, stat: string, bonuses: { string }, wornBy: string?, ability: string?, abilityText: string?): Types.Gear
	return {
		uid = uid, name = name, slot = slot, rarity = rarity, level = level, maxLevel = 15, stat = stat, bonuses = bonuses,
		wornBy = wornBy, ability = ability, abilityText = abilityText, upgradeCost = 200 * (level + 1), salvage = 5 * (level + 1),
	}
end

local function odds(name: string, element: string, rarity: string, chance: number, tenth: number): Types.DragonOdds
	return { id = name, name = name, art = name, element = element, rarity = rarity, chance = chance, tenth = tenth }
end

function Sample.state(now: number): Types.State
	return {
		player = { level = 27, xp = 26461, xpNeeded = 27868, gold = 48230, gems = 2350, essence = 340, starDust = 214, power = 18400 },
		wave = { world = 1, worldName = "Greenvale Meadows", wave = 34, best = 41, boss = false },
		controls = { paused = false, speed = 2, auto = true },
		social = { online = 6, friendsBoost = 0.1 },
		worldBoss = { endsAt = now + 2544 },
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
			dragon("d11", "Voltwhisk", "Mythic", "Storm", "Breath", 1, 0, 6),
			dragon("d12", "Gloomfin", "Uncommon", "Shadow", "Breath", 3, 0, 1),
		},
		team = { "d1", "d2", "d3", "d4" },
		teamSize = 4,
		gear = {
			gear("g1", "Magma Claws", "Claws", "Legendary", 6, "+184 POWER", { "+8% CRIT", "+12% FIRE", "+5% SPEED" }, "d3", "Lava Rend", "Three fire slashes every 12 seconds"),
			gear("g2", "Wildgrowth Saddle", "Saddle", "Epic", 4, "+620 HEALTH", { "+6% HEALTH", "+4% GOLD" }, "d3"),
			gear("g3", "Bronze Plate", "Armor", "Rare", 3, "+210 HEALTH", { "+3% HEALTH" }, "d3"),
			gear("g4", "Trail Saddle", "Saddle", "Rare", 5, "+340 HEALTH", { "+2% GOLD" }, "d2"),
			gear("g5", "Halo Crown", "Helm", "Mythic", 0, "+240 POWER", { "+15% HEALING", "+9% CRIT", "+7% POWER" }, nil, "Judgement Ray", "A beam of light across the whole screen"),
			gear("g6", "Old Saddle", "Saddle", "Common", 0, "+40 HEALTH", {}),
			gear("g7", "Thorn Tail", "Tail", "Uncommon", 1, "+6% SPEED", { "+2% POWER" }),
			gear("g8", "Gale Guards", "Wings", "Epic", 0, "+18% ENERGY", { "+5% SPEED", "+4% CRIT" }),
			gear("g9", "Lucky Clover", "Charm", "Rare", 2, "+8% GEAR FIND", { "+3% GOLD" }),
			gear("g10", "Iron Helm", "Helm", "Uncommon", 0, "+32 POWER", { "+1% CRIT" }),
			gear("g11", "Moss Mail", "Armor", "Common", 0, "+55 HEALTH", {}),
			gear("g12", "Bone Claws", "Claws", "Rare", 0, "+66 POWER", { "+3% CRIT" }),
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
			{ uid = "p1", name = "Leaf Fairy", icon = "pet_fairy", rarity = "Epic", buff = "+12% GOLD", count = 1, golden = false, equipped = true },
			{ uid = "p2", name = "Fire Sprite", icon = "pet_sprite", rarity = "Rare", buff = "+8% POWER", count = 5, golden = false, equipped = false },
			{ uid = "p3", name = "Cloud Puff", icon = "pet_cloud", rarity = "Common", buff = "+3% SPEED", count = 2, golden = true, equipped = false },
			{ uid = "p4", name = "Baby Wyvern", icon = "pet_wyvern", rarity = "Legendary", buff = "+20% POWER", count = 1, golden = false, equipped = false },
			{ uid = "p5", name = "Crystal Beetle", icon = "pet_beetle", rarity = "Uncommon", buff = "+5% EGG FIND", count = 3, golden = false, equipped = false },
		},
		petSlots = 2,
		petEgg = {
			cost = 5000,
			odds = {
				{ rarity = "Common", chance = 0.6 },
				{ rarity = "Uncommon", chance = 0.25 },
				{ rarity = "Rare", chance = 0.1 },
				{ rarity = "Epic", chance = 0.04 },
				{ rarity = "Legendary", chance = 0.01 },
			},
		},
		petMerge = 5,
		worlds = {
			{ id = 1, name = "Greenvale Meadows", element = "Nature", unlocked = true, best = 41 },
			{ id = 2, name = "Frostfang Peaks", element = "Frost", unlocked = false, best = 0, lockText = "Beat the boss of world 1" },
			{ id = 3, name = "Emberforge Hell", element = "Fire", unlocked = false, best = 0, lockText = "Beat the boss of world 2" },
			{ id = 4, name = "Tidecrown Depths", element = "Frost", unlocked = false, best = 0, lockText = "Beat the boss of world 3" },
			{ id = 5, name = "Crystal Fae Woods", element = "Nature", unlocked = false, best = 0, lockText = "Beat the boss of world 4" },
			{ id = 6, name = "Storm Spires", element = "Storm", unlocked = false, best = 0, lockText = "Beat the boss of world 5" },
			{ id = 7, name = "Skyhaven Heaven", element = "Light", unlocked = false, best = 0, lockText = "Beat the boss of world 6" },
			{ id = 8, name = "The Void Rift", element = "Shadow", unlocked = false, best = 0, lockText = "Beat the boss of world 7" },
		},
		shop = {
			{ key = "StarterPack", section = "Packs", name = "Starter Pack", text = "Sunpetal, an Epic dragon, and 500 Gems. One per player.", icon = "chest", art = "Sunpetal", price = 199, tag = "ONE TIME" },
			{ key = "Gems400", section = "Gems", name = "Pouch of Gems", text = "400 Gems", icon = "gem", price = 99 },
			{ key = "Gems900", section = "Gems", name = "Sack of Gems", text = "900 Gems", icon = "gem", price = 199 },
			{ key = "Gems2000", section = "Gems", name = "Chest of Gems", text = "2,000 Gems", icon = "chest", price = 399 },
			{ key = "Gems5500", section = "Gems", name = "Dragon Hoard", text = "5,500 Gems", icon = "chest", price = 999 },
			{ key = "Gems12000", section = "Gems", name = "Royal Vault", text = "12,000 Gems. These Gems can't be used for summons.", icon = "chest", price = 1999 },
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
		pickStarter = function(id)
			store:patch({ needsStarter = false })
			getApp().showHatch({ name = id, art = id, rarity = "Rare", element = "Fire", isNew = true })
		end,
		levelDragon = function(uid)
			local d, i = find(state.dragons, uid)
			if d and d.level < d.maxLevel and spend("gold", d.levelCost) then
				state.dragons[i] = dragon(d.uid, d.name, d.rarity, d.element, d.role, d.level + 1, d.stars, d.gearSlots)
				store:patch({ dragons = state.dragons })
			end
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
		hatchNest = function(i)
			local egg = state.nests[i].egg
			if egg then
				state.nests[i].egg = nil
				store:patch({ nests = state.nests })
				local result = prize(state.dragons[5], true)
				result.rarity = egg.rarity
				getApp().showHatch(result)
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
			pet.count -= state.petMerge - 1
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
