--!strict
-- Connects the player's dragons, squad, eggs and nests (server: Dragons/Roster) to the
-- HUD screens: turns each "State" push into Hud.patch parts and wires the squad and
-- starter requests into Hud.actions. Shapes: src/client/UI/Types.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Dragons = require(Shared:WaitForChild("Config"):WaitForChild("Dragons"))
local Gear = require(Shared:WaitForChild("Config"):WaitForChild("Gear"))
local Worlds = require(Shared:WaitForChild("Config"):WaitForChild("Worlds"))
local Pets = require(Shared:WaitForChild("Config"):WaitForChild("Pets"))
local SoundPlayer = require(script.Parent.Parent:WaitForChild("SoundPlayer"))
local Background = require(script.Parent.Parent:WaitForChild("Background"))
local volumesApplied = false

-- Atlas icons until the pet sheet is uploaded (Pets.SHEET is empty until then).
local function petIcon(name: string): string
	if name:find("Fairy") or name:find("Queen") then
		return "pet_fairy"
	elseif name:find("Sprite") or name:find("Kitten") or name:find("Phoenix") then
		return "pet_sprite"
	elseif name:find("Cloud") or name:find("Moth") or name:find("Owlet") then
		return "pet_cloud"
	elseif name:find("Beetle") or name:find("Newt") then
		return "pet_beetle"
	end
	return "pet_wyvern"
end
local Client = script.Parent.Parent
local Hud = require(Client:WaitForChild("UI"):WaitForChild("Hud")) :: any
local collectionEvent = ReplicatedStorage:WaitForChild("CollectionEvent") :: RemoteEvent
local request = ReplicatedStorage:WaitForChild("CollectionRequest") :: RemoteFunction
local combatEvent = ReplicatedStorage:WaitForChild("CombatEvent") :: RemoteEvent

-- Boss Rush stage, from the fight (nil outside a run).
local rushStage: number? = nil

-- The text on a locked nest, by what still opens it (the server's state.nestLocks, in order).
local NEST_LOCK_TEXT = { wave30 = "REACH WAVE 30", world3 = "REACH WORLD 3", pass = "EXTRA NEST PASS" }
local NEST_UNLOCKS = { "", "REACH WAVE 30", "REACH WORLD 3", "EXTRA NEST PASS" } -- older servers without nestLocks
local MAX_NESTS = 4

-- The battle view mounts the HUD; wait until it has.
while not pcall(Hud.app) do
	task.wait(0.1)
end

local latest: any = nil

local function ask(action: string, payload: any?): any
	local ok, result = pcall(function()
		return request:InvokeServer(action, payload)
	end)
	if not ok or type(result) ~= "table" then
		return { ok = false, error = "NoAnswer" }
	end
	if not result.ok and result.error == "TooFast" then
		task.wait(0.25)
		return ask(action, payload)
	end
	return result
end

local function toDragon(uid: string, dragon, playerLevel: number, cap: number)
	local level = dragon.level or playerLevel -- its own level (Gold), capped by the player level
	local def = Dragons.List[dragon.id]
	local stats = CombatConfig.dragonStats(dragon.id, level, dragon.stars, dragon.tier)
	local rarityInfo = Dragons.Rarity[dragon.rarity :: any]
	return {
		uid = uid,
		name = if def then def.displayName else dragon.id,
		art = dragon.id,
		rarity = dragon.rarity,
		element = if def then def.element else "Fire",
		role = if def then def.role else "Striker",
		level = level,
		maxLevel = dragon.maxLevel or cap, -- the cap from rarity and stars; the screen also compares with player.level
		stars = dragon.stars,
		tier = dragon.tier, -- merged: 1 Golden, 2 Diamond, 3 Rainbow
		copies = dragon.copies,
		copyLimit = dragon.copyLimit, -- merges past this many copies are hidden
		hp = stats.maxHp,
		power = math.floor(stats.power),
		levelCost = dragon.levelCost or 0, -- Gold for the next level (0 = levels up with you, old servers)
		gearSlots = if rarityInfo then rarityInfo.gearSlots else 1,
		stage = CombatConfig.evolutionOf(level).name, -- Hatchling, Juvenile, Adult, Elder
	}
end

-- Stat names on the gear cards (each line stays under 14 letters).
local STAT_TEXT = {
	Health = "HEALTH",
	Power = "POWER",
	Defense = "DEFENSE",
	AttackSpeed = "ATK SPEED",
	CritChance = "CRIT",
	CritDamage = "CRIT DMG",
	Energy = "ENERGY",
	GoldFind = "GOLD FIND",
	GearFind = "GEAR FIND",
}

local function statText(stat: string, value: number): string
	return string.format("+%d%% %s", math.floor(value * 100 + 0.5), STAT_TEXT[stat] or string.upper(stat))
end

-- Ability name and text for the gear card (about 72 letters together).
local function abilityName(item): string?
	local a = item.active or item.passive
	return a and a.name
end

local function abilityText(item): string?
	local parts = {}
	if item.passive then
		table.insert(parts, item.passive.text)
	end
	if item.active then
		table.insert(parts, string.format("%s EVERY %dS", item.active.text, item.active.cooldown))
	end
	if #parts == 0 then
		return nil
	end
	local text = table.concat(parts, ". ")
	if item.abilityLocked then
		text ..= ". LOCKED: NEEDS A " .. string.upper(item.rarity) .. " DRAGON"
	end
	return text
end

local function toGear(uid: string, item: any)
	local slotInfo = (Gear.Slots :: any)[item.slot]
	local mainLines = {}
	for stat, value in (item.main or {}) :: { [string]: number } do
		table.insert(mainLines, statText(stat, value))
	end
	table.sort(mainLines)
	local bonuses = {}
	for _, bonus in (item.bonuses or {}) :: { any } do
		table.insert(bonuses, statText(bonus.stat, bonus.value))
	end
	return {
		uid = uid,
		-- World-set gear is named after its set ("EMBERFORGED HELM"); the card shows the rarity
		-- too. The save keeps the set's key; players read its name (Worlds.gearSetName).
		name = string.upper((if item.set then Worlds.gearSetName(item.set) else item.rarity) .. " " .. (if slotInfo then slotInfo.name else item.slot)),
		set = if item.set then Worlds.gearSetName(item.set) else nil,
		slot = item.slot,
		rarity = item.rarity,
		level = item.level,
		maxLevel = item.maxLevel or Gear.MAX_LEVEL,
		stat = table.concat(mainLines, " "),
		stats = item.stats, -- the raw numbers, for "Equip best"
		bonuses = bonuses,
		ability = abilityName(item),
		abilityText = abilityText(item),
		upgradeEssence = item.upgradeEssence,
		wornBy = item.wornBy,
		upgradeCost = item.upgradeGold,
		salvage = item.salvage,
	}
end

-- Server times (egg nests, quests, Boss Rush tickets, the world boss) are server os.time()
-- seconds, and the UI counts down with workspace:GetServerTimeNow(), which is the same
-- server clock. They are used as they are. (BUG-061: they used to be shifted by
-- GetServerTimeNow() - state.now when a state arrived, but in the first seconds on a live
-- server GetServerTimeNow() is not synced yet and can even be 0, and that wrong shift then
-- stayed until the next state: "0:00 LEFT" on the World Boss tile.)

-- The Boss Rush part of the state.
-- The server world boss for the HUD timer and button, on the client clock.
local function worldBossPart(state: any): any
	local wb = state.worldBoss
	if not wb then
		return nil
	end
	return {
		here = wb.here,
		endsAt = wb.endsAt, -- "42:31 left" while here
		nextAt = wb.nextAt, -- the next visit while away
		bossId = wb.bossId,
		canFight = wb.canFight,
		fought = wb.fought,
		lastRank = wb.lastRank,
		lastDamage = wb.lastDamage,
		rewardsLeft = wb.rewardsLeft, -- full rewards left today
		rewardsPerDay = wb.rewardsPerDay,
		board = wb.board or {}, -- { { name, damage, rank } }, best first, this server
	}
end

local function rushPart(state: any): any
	local rush = state.rush
	if not rush then
		return nil
	end
	return {
		tickets = rush.tickets,
		nextTicketAt = if rush.nextTicketAt then rush.nextTicketAt else nil,
		lineup = #rush.lineup, -- the screen wants how many bosses are in the run (BUG-029)
		best = rush.best,
		stage = rushStage,
	}
end

-- Daily login and quests.
local function dailyPart(state: any): any
	local daily = state.daily
	if not daily then
		return nil
	end
	local out = table.clone(daily)
	out.resetsAt = daily.resetsAt
	if daily.weekly then
		-- Weekly quests: same shapes as the daily ones, resetting Monday 00:00 UTC.
		out.weekly = table.clone(daily.weekly)
		out.weekly.resetsAt = daily.weekly.resetsAt
	end
	return out
end

-- Common copies hatch without a scene, so say it when a dragon has enough for a merge.
local function announceMerges(old: any, new: any)
	for uid, dragon in new.dragons do
		local before = old.dragons[uid]
		local tier = CombatConfig.MergeTiers[(dragon.tier or 0) + 1]
		if before and tier and before.tier == dragon.tier and before.copies < tier.copies and dragon.copies >= tier.copies then
			local def = Dragons.List[dragon.id]
			Hud.showToast(string.format("%s can become %s! Open DRAGONS", if def then def.displayName else dragon.id, tier.name))
		end
	end
end

-- Quest rewards the server refused because no spare egg was low enough to make room, by
-- request and quest ("ClaimQuest:<id>"). Forgotten as soon as the egg bag changes.
local eggsRefused: { [string]: boolean } = {}
local lastEggs = ""

local function eggRefused(r, key: string)
	if r.error == "EggsFull" then
		eggsRefused = table.clone(eggsRefused)
		eggsRefused[key] = true
		Hud.patch({ eggsRefused = eggsRefused })
	end
end

local function apply(state)
	if latest and latest ~= state then
		announceMerges(latest, state)
	end
	latest = state
	local eggUids = {}
	for uid in state.eggs do
		table.insert(eggUids, uid)
	end
	table.sort(eggUids)
	local eggsNow = table.concat(eggUids, " ")
	if eggsNow ~= lastEggs then
		lastEggs, eggsRefused = eggsNow, {}
	end
	-- The saved volumes, once per session (the sliders change them after that).
	if not volumesApplied and state.volumes then
		volumesApplied = true
		-- Moving worlds: the saved choice; nil means the player never chose (keep the default).
		if state.settings and type(state.settings.ambient) == "boolean" then
			pcall(Background.setAmbient, state.settings.ambient) -- before the backdrop exists it only stores it
		end
		SoundPlayer.setMusicVolume(state.volumes.music)
		SoundPlayer.setEffectsVolume(state.volumes.effects)
	end
	local level = (player:GetAttribute("Level") or 1) :: number
	local cap = CombatConfig.levelCap((player:GetAttribute("WorldsOpened") or 1) :: number)

	local dragons = {}
	for uid, dragon in state.dragons do
		table.insert(dragons, toDragon(uid, dragon, level, cap))
	end
	table.sort(dragons, function(a, b)
		local ra = table.find(Dragons.RarityOrder, a.rarity) or 0
		local rb = table.find(Dragons.RarityOrder, b.rarity) or 0
		if ra ~= rb then
			return ra > rb
		end
		return a.name < b.name
	end)

	local inNest = {}
	local nests: { any } = {}
	local locked = 0
	for i = 1, MAX_NESTS do
		local nest = state.nests[i]
		if nest == nil then
			-- The first locked nest shows the first thing still missing, the next the second...
			locked += 1
			local lock = if type(state.nestLocks) == "table" then state.nestLocks[locked] else nil
			nests[i] = { unlocked = false, unlockText = if lock then NEST_LOCK_TEXT[lock] or "" else if type(state.nestLocks) == "table" then "" else NEST_UNLOCKS[i] }
		elseif nest.empty then
			nests[i] = { unlocked = true }
		else
			inNest[nest.eggUid] = true
			local egg = state.eggs[nest.eggUid]
			local rarity = if egg then egg.rarity else "Common"
			nests[i] = {
				unlocked = true,
				egg = {
					uid = nest.eggUid,
					rarity = rarity,
					name = string.upper(rarity) .. " EGG",
					hatchTime = nest.readyAt - nest.startedAt,
				},
				readyAt = nest.readyAt,
			}
		end
	end

	local eggs = {}
	for uid, egg in state.eggs do
		if not inNest[uid] then
			local info = Dragons.Rarity[egg.rarity :: any]
			table.insert(eggs, {
				uid = uid,
				rarity = egg.rarity,
				name = string.upper(egg.rarity) .. " EGG",
				hatchTime = if info then info.hatchSeconds else 5,
			})
		end
	end

	local gear = {}
	for uid, item in state.gear or {} do
		table.insert(gear, toGear(uid, item))
	end
	table.sort(gear, function(a, b)
		local ra = table.find(Dragons.RarityOrder, a.rarity) or 0
		local rb = table.find(Dragons.RarityOrder, b.rarity) or 0
		if ra ~= rb then
			return ra > rb
		end
		return a.uid < b.uid
	end)

	-- Squad power for the HUD, and Gear Essence (the upgrade currency).
	local power = 0
	for _, uid in state.team do
		for _, d in dragons do
			if d.uid == uid then
				power += d.power
			end
		end
	end
	local function read(name: string, default: number): number
		return (player:GetAttribute(name) or default) :: number
	end

	-- Pets: one card per pet owned (uid = the pet id).
	local petInfo = state.pets or {}
	local pets = {}
	for _, pet in Pets.List do
		local owned = (petInfo.pets or {})[pet.id]
		if owned then
			table.insert(pets, {
				uid = pet.id,
				name = pet.name,
				icon = petIcon(pet.name),
				rarity = pet.rarity,
				buff = Pets.buffText(pet, owned.golden),
				count = owned.count,
				golden = owned.golden,
				equipped = owned.equipped,
			})
		end
	end

	-- The world map.
	local currentWorld = state.world or 1
	local opened = state.worldsOpened or 1
	local worlds = {}
	for i, w in Worlds.List do
		table.insert(worlds, {
			id = i,
			name = w.name,
			element = w.elements[1],
			unlocked = i <= opened,
			best = (state.bestByWorld or {})[tostring(i)] or 0,
			lockText = if i > opened then "BEAT WORLD " .. tostring(i - 1) .. "'S BOSS" else nil,
		})
	end

	Hud.patch({
		eggsFull = state.eggsFull == true, -- the egg bag is full (an egg reward needs a lower spare egg to make room)
		eggsRefused = eggsRefused,
		gearFull = state.gearFull == true, -- the gear bag is full (finds turn spare pieces into Essence)
		levelAll = state.levelAll, -- { levels, gold } for the squad, or nil to hide the button
		dragons = dragons,
		team = state.team,
		teamSize = CombatConfig.SQUAD_SIZE,
		eggs = eggs,
		nests = nests,
		gear = gear,
		worlds = worlds,
		rush = rushPart(state),
		codex = state.codex, -- { worlds = { [w] = { dragons, gear = { have, total, owned }, rewards } } }
		worldBoss = worldBossPart(state),
		secret = state.secret,
		daily = dailyPart(state),
		tutorial = state.tutorial, -- { step, id, hint, done, altarOpen }
		pets = pets,
		petSlots = petInfo.petSlots or 0,
		petEgg = { cost = petInfo.petEggCost or 0 }, -- the screen reads odds from Config/Pets
		petMerge = Pets.MERGE_COUNT,
		wave = {
			world = currentWorld,
			worldName = Worlds.List[currentWorld] and Worlds.List[currentWorld].name or "",
			wave = state.wave or read("Wave", 1),
			best = (state.bestByWorld or {})[tostring(currentWorld)] or read("BestWave", 1),
			boss = CombatConfig.isBossWave(state.wave or 1),
		},
		needsStarter = state.canChooseStarter == true,
		player = {
			level = level,
			xp = read("XP", 0),
			xpNeeded = read("XPNeeded", 1),
			gold = read("Gold", 0),
			gems = read("Gems", 0),
			essence = state.gearEssence or 0,
			starDust = read("StarDust", 0),
			power = power,
		},
	})
end

local function result(r, okText: string?)
	if r.ok then
		if okText then
			Hud.showToast(okText)
		end
		return
	end
	local messages = {
		SlotLocked = if r.needs then "That slot needs a " .. r.needs .. " dragon or rarer" else "This dragon's rarity can't use that slot yet",
		NotEnoughGold = "Not enough gold",
		NotEnoughEssence = "Not enough essence: salvage gear for more",
		MaxLevel = "Already at the top level",
		NeedsStars = "This dragon needs more stars to level further",
		AtPlayerLevel = "Dragons can't pass your level: earn XP to raise it",
		NotEnoughCopies = "Not enough copies of this dragon yet",
		MaxMerge = "Already a Rainbow dragon",
		NotWorn = "Nobody is wearing that",
		Full = "Your gear bag is full",
		Mismatch = "Fuse needs three of the same slot and rarity",
		MaxRarity = "That's already the rarest kind",
		Locked = "Not open yet",
		Busy = "Finish this boss fight first",
		SlotsFull = "All pet slots are in use",
		AlreadyClaimed = "Already claimed today",
		NotDone = "Not finished yet",
		EggsFull = "Your egg storage is full: hatch or place some eggs first",
		NotEnough = "You need " .. tostring(Pets.MERGE_COUNT) .. " of this pet",
		AlreadyGolden = "This pet is already golden",
	}
	SoundPlayer.play("Deny") -- the server said no
	Hud.showToast(messages[r.error] or "That didn't work")
end

-- The moving-worlds switch: applies at once and saves the choice.
(Hud.actions :: any).setAmbient = function(on: boolean)
	pcall(Background.setAmbient, on)
	ask("SetAmbient", { on = on })
end

-- The Codex: claim a world's half or full collection reward.
(Hud.actions :: any).claimCodex = function(world: number, kind: string, tier: string)
	result(ask("ClaimCodex", { world = world, kind = kind, tier = tier }), "Codex reward claimed!")
end

-- Leaderboards: "Wave1" to "Wave8" (best wave per world) and "WorldBoss" (best damage).
-- Asks the server and patches "leaderboard" = { board, entries = { { rank, userId, name, value } }, mine = { value, rank } }.
(Hud.actions :: any).loadLeaderboard = function(board: string)
	task.spawn(function()
		local r = ask("GetLeaderboard", { board = board })
		if r.ok then
			Hud.patch({ leaderboard = r.leaderboard })
		end
	end)
end

-- "Join squad" with a full squad: the new dragon takes the old one's place.
(Hud.actions :: any).swapTeam = function(outUid: string, inUid: string)
	result(ask("SwapSquad", { outUid = outUid, inUid = inUid }))
end

-- "Equip best": the whole squad at once, the toughest dragon first.
(Hud.actions :: any).setTeam = function(team: { string })
	result(ask("SetTeam", { team = team }), "Your best squad fights from the next wave")
end

Hud.actions.equipGear = function(dragonUid: string, gearUid: string)
	result(ask("EquipGear", { dragonUid = dragonUid, gearUid = gearUid }))
end
Hud.actions.unequipGear = function(gearUid: string)
	result(ask("UnequipGear", { gearUid = gearUid }))
end
-- Dragon levels cost Gold, up to the player level (design doc 4.4).
Hud.actions.levelDragon = function(dragonUid: string)
	result(ask("LevelDragon", { dragonUid = dragonUid }))
end
-- Merging: 5 make a Golden dragon, 25 a Diamond, 125 a Rainbow. The scene follows on DragonMerged.
Hud.actions.mergeDragon = function(dragonUid: string)
	result(ask("MergeDragon", { dragonUid = dragonUid }))
end
(Hud.actions :: any).levelAll = function()
	local r = ask("LevelAll", {})
	result(r, if r.ok then "+" .. tostring(r.levels) .. " squad levels" else nil)
end
Hud.actions.upgradeGear = function(gearUid: string)
	result(ask("UpgradeGear", { gearUid = gearUid }))
end
Hud.actions.fuseGear = function(uids: { string })
	result(ask("FuseGear", { gearUids = uids }), "Fused into a rarer piece!")
end

-- The world map: travel to any opened world (the server checks it).
Hud.actions.travel = function(worldId: number)
	result(ask("Travel", { world = worldId }))
end

Hud.actions.buyPetEgg = function()
	local r = ask("BuyPetEgg")
	if not r.ok then
		result(r)
	end -- the UI plays the hatch scene from the PetHatched push
end
Hud.actions.togglePet = function(petId: string)
	result(ask("TogglePet", { petId = petId }))
end
Hud.actions.mergePet = function(petId: string)
	result(ask("MergePet", { petId = petId }), "Your pet turned golden!")
end

-- Bosses: Boss Rush and secret bosses (fights are started on the combat remote).
-- "Try now" on the retry note after a loss (Controls.retry): back to the lost wave at once.
(Hud.actions :: any).retryNow = function()
	combatEvent:FireServer("RetryNow")
end
(Hud.actions :: any).retryWave = (Hud.actions :: any).retryNow -- the GUI's name for it
Hud.actions.startRush = function()
	combatEvent:FireServer("StartBossRush")
end
(Hud.actions :: any).startWorldBoss = function()
	combatEvent:FireServer("StartWorldBoss")
end
Hud.actions.useSecretKey = function(bossId: string)
	combatEvent:FireServer("UseSecretKey", bossId)
end
Hud.actions.hatchFragments = function(bossId: string)
	result(ask("HatchFragments", { dragonId = bossId }), "The Secret egg is in your nest!")
end

-- Daily login calendar and quests.
local function rewardText(given): string
	local parts = {}
	if given.gems then
		table.insert(parts, "+" .. tostring(given.gems) .. " Gems")
	end
	if given.gold then
		table.insert(parts, "+" .. tostring(given.gold) .. " Gold")
	end
	if given.egg then
		table.insert(parts, given.egg .. " egg")
	end
	if given.secretKeys then
		table.insert(parts, "Secret Key")
	end
	return table.concat(parts, ", ")
end
Hud.actions.claimLogin = function()
	local r = ask("ClaimLogin")
	if r.ok then
		local shown = pcall(function()
			Hud.app().showRewards("Day " .. tostring(r.reward.day) .. " gift!", r.reward.given)
		end)
		if not shown then
			Hud.showToast("Day " .. tostring(r.reward.day) .. ": " .. rewardText(r.reward.given))
		end
	else
		result(r)
	end
end
Hud.actions.claimQuest = function(questId: string)
	local r = ask("ClaimQuest", { questId = questId })
	if r.ok then
		Hud.showToast(rewardText(r.given))
	else
		result(r)
		eggRefused(r, "ClaimQuest:" .. questId)
	end
end
(Hud.actions :: any).claimWeeklyQuest = function(questId: string)
	local r = ask("ClaimWeeklyQuest", { questId = questId })
	if r.ok then
		Hud.showToast(rewardText(r.given))
	else
		result(r)
		eggRefused(r, "ClaimWeeklyQuest:" .. questId)
	end
end
(Hud.actions :: any).claimWeeklyBonus = function()
	local r = ask("ClaimWeeklyBonus")
	if r.ok then
		Hud.showToast("All weekly quests done! " .. rewardText(r.given))
	else
		result(r)
		eggRefused(r, "ClaimWeeklyBonus")
	end
end
Hud.actions.claimDailyBonus = function()
	local r = ask("ClaimDailyBonus")
	if r.ok then
		Hud.showToast("All quests done! " .. rewardText(r.given))
	else
		result(r)
		eggRefused(r, "ClaimDailyBonus")
	end
end

-- Settings sliders: music and effects volume, 0 to 1, saved on the server.
Hud.actions.setVolumes = function(music: number, effects: number)
	SoundPlayer.setMusicVolume(music)
	SoundPlayer.setEffectsVolume(effects)
	ask("SetVolumes", { music = music, effects = effects })
end

Hud.actions.salvageGear = function(gearUid: string)
	result(ask("SalvageGear", { gearUid = gearUid }), "Salvaged into essence")
end

-- Requests -------------------------------------------------------------------------

Hud.actions.toggleTeam = function(uid: string)
	if not latest then
		return
	end
	local team = table.clone(latest.team)
	local at = table.find(team, uid)
	if at then
		if #team <= 1 then
			SoundPlayer.play("Deny")
			Hud.showToast("Your squad needs at least one dragon")
			return
		end
		table.remove(team, at)
	elseif #team < CombatConfig.SQUAD_SIZE then
		table.insert(team, uid)
	else
		SoundPlayer.play("Deny")
		Hud.showToast("The squad is full: take a dragon out first")
		return
	end
	local result = ask("SetTeam", { team = team })
	if result.ok then
		Hud.showToast("Squad changes from the next wave")
	end
end

-- Free players tap a waiting egg to put it into a nest (Auto-Hatch does it by itself).
-- With no egg named, the server picks the one that hatches soonest (BUG-046).
Hud.actions.placeEgg = function(eggUid: string?)
	local result = ask("PlaceEgg", { eggUid = eggUid })
	if not result.ok then
		SoundPlayer.play("Deny")
		Hud.showToast(if result.error == "NoFreeNest" then "All nests are busy" else "That egg can't go in a nest")
	end
end

-- The starter-pick screen (GUI) calls this with "Ember", "Frostnip" or "Sproutwing".
Hud.actions.chooseStarter = function(dragonId: string)
	local result = ask("ChooseStarter", { dragonId = dragonId })
	if not result.ok then
		SoundPlayer.play("Deny")
		Hud.showToast("The starter can't be changed any more")
	end
end

-- Pushes ---------------------------------------------------------------------------

collectionEvent.OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "State" then
		apply(data)
	elseif kind == "Daily" then
		-- Quest progress only: patch the quest screens without rebuilding everything.
		if latest then
			latest.daily = data.daily
			latest.now = data.now
			Hud.patch({ daily = dailyPart(latest) })
		end
	elseif kind == "WorldBossBoard" then
		if latest and latest.worldBoss then
			latest.worldBoss.board = data.board
			Hud.patch({ worldBoss = worldBossPart(latest) })
		end
	elseif kind == "WorldBoss" then
		if data.here then
			Hud.showToast("The world boss is here! Fight it for Gems and gear")
		end
	elseif kind == "SquadChanged" then
		Hud.showToast(data.text or "Your squad changed")
	elseif kind == "EggHatched" then
		local def = Dragons.List[data.dragonId]
		Hud.app().showHatch({
			name = if def then def.displayName else data.dragonId,
			art = data.dragonId,
			rarity = data.rarity,
			element = if def then def.element else "Fire",
			isNew = data.outcome == "new",
			stars = if data.outcome == "star" then data.stars else nil,
			copies = data.copies,
			tier = data.tier,
		})
	elseif kind == "DragonMerged" then
		local def = Dragons.List[data.dragonId]
		Hud.app().showMerge({
			name = if def then def.displayName else data.dragonId,
			art = data.dragonId,
			element = if def then def.element else "Fire",
			tier = data.tier,
		})
	-- (PetHatched: the UI plays the pet hatch scene by itself.)
	-- (Gift, Tutorial, EggDropped and GearDropped: the HUD shows its own guide and gift scene.)
	elseif kind == "DragonsGranted" then
		-- Summons show their own reveal; just keep the lists fresh (a State push follows).
	end
end)

-- RushEnd's { gold, drops } as the results screen's list of { icon, text } (BUG-030).
local function rushRewards(rewards: any): { { icon: string, text: string } }
	local list = {}
	if not rewards then
		return list
	end
	if (rewards.gold or 0) > 0 then
		table.insert(list, { icon = "coin", text = "+" .. tostring(rewards.gold) .. " GOLD" })
	end
	for _, drop in (rewards.drops or {}) :: { any } do
		if drop.kind == "egg" then
			table.insert(list, { icon = "egg_" .. string.lower(drop.rarity), text = string.upper(drop.rarity) .. " EGG" })
		elseif drop.kind == "gear" then
			table.insert(list, { icon = "chest", text = string.upper(drop.rarity) .. " GEAR" })
		elseif drop.kind == "fragments" then
			table.insert(list, { icon = "orb", text = "+" .. tostring(drop.count) .. " FRAGMENTS" })
		end
	end
	return list
end

-- The server world boss: refusals, and the result after the fight.
local WORLD_BOSS_REFUSED = {
	NotHere = "The world boss isn't here right now",
	AlreadyFought = "You already fought this world boss: it comes back in 2 hours",
}
local function worldBossRewards(result: any): { { icon: string, text: string } }
	local list = {}
	local rewards: any = result.rewards or {}
	if rewards.gems then
		table.insert(list, { icon = "gem", text = "+" .. tostring(rewards.gems) .. " GEMS" })
	end
	if rewards.gear then
		table.insert(list, { icon = "chest", text = string.upper(rewards.gear) .. " GEAR" })
	end
	if rewards.egg then
		table.insert(list, { icon = "egg_" .. string.lower(rewards.egg), text = string.upper(rewards.egg) .. " EGG" })
	end
	-- A full bag with nothing spare weaker: the reward came as Essence or Gold instead.
	if rewards.gearEssence then
		table.insert(list, { icon = "essence", text = "+" .. tostring(rewards.gearEssence) .. " ESSENCE (GEAR BAG FULL)" })
	end
	if rewards.eggGold then
		table.insert(list, { icon = "coin", text = "+" .. tostring(rewards.eggGold) .. " GOLD (EGG BAG FULL)" })
	end
	return list
end

-- Boss Rush progress and results come with the fight.
combatEvent.OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "WorldBossRefused" then
		SoundPlayer.play("Deny")
		Hud.showToast(WORLD_BOSS_REFUSED[data.error] or "You can't fight the world boss now")
		return
	elseif kind == "WorldBossEnd" then
		local shown = pcall(function()
			-- { rank, damage, share, rewards = { { icon, text } } }
			Hud.app().showWorldBoss({
				rank = data.rank,
				damage = data.damage,
				share = data.share,
				bossId = data.bossId,
				rewards = worldBossRewards(data),
				full = data.full,
				rewardsLeft = data.rewardsLeft,
			})
		end)
		if not shown then
			Hud.showToast(if data.rank then string.upper(data.rank) .. " RANK!" else "No damage this time")
		end
		return
	end
	if kind == "WaveStart" then
		local stage = if data.mode == "rush" then data.rushStage else nil
		if stage ~= rushStage then
			rushStage = stage
			if latest then
				Hud.patch({ rush = rushPart(latest) })
			end
		end
	elseif kind == "RushEnd" then
		rushStage = nil
		pcall(function()
			Hud.app().showRush(data.beaten, data.total, rushRewards(data.rewards))
		end)
	end
end)

-- Friends boost: +10% damage per friend in the server (the server sets FriendBoost).
local function patchFriends()
	local boost = player:GetAttribute("FriendBoost")
	Hud.patch({
		social = {
			online = #game:GetService("Players"):GetPlayers(),
			friendsBoost = if type(boost) == "number" then boost else 0,
		},
	})
end
player:GetAttributeChangedSignal("FriendBoost"):Connect(patchFriends)
task.defer(patchFriends)

-- Saving trouble (two failed saves in a row): the server keeps trying, the player keeps playing.
player:GetAttributeChangedSignal("SaveFailing"):Connect(function()
	if player:GetAttribute("SaveFailing") == true then
		Hud.showToast("Saving is having trouble. Keep playing: we keep trying.")
	else
		Hud.showToast("Saved again!")
	end
end)

-- Levels change dragon stats on the cards.
player:GetAttributeChangedSignal("Level"):Connect(function()
	if latest then
		apply(latest)
	end
end)

-- The first state; the save may still be loading, so ask again until it's there.
task.spawn(function()
	for _ = 1, 60 do
		if latest then
			return -- a State push already arrived
		end
		local first = ask("GetState")
		if first.ok and first.state then
			if not latest then
				apply(first.state)
			end
			return
		end
		task.wait(1)
	end
end)
