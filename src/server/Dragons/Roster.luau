--!strict
-- The player's dragons, squad, eggs and nests (design doc sections 3, 4 and 6).
--
-- All of it lives in the player's save (DataService), so dragons, eggs and
-- data.monetization share one session-locked key. Nothing here yields, so
-- monetization can call grantDragons/getEgg/skipHatch from inside a purchase.
--
-- Client contract: docs/production/handoffs/logic.md ("Dragons and eggs").

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Dragons = require(ConfigFolder:WaitForChild("Dragons"))
local Season = require(ConfigFolder:WaitForChild("Season"))
local Waves = require(ConfigFolder:WaitForChild("Waves"))
local Bosses = require(ConfigFolder:WaitForChild("Bosses"))
local Worlds = require(ConfigFolder:WaitForChild("Worlds"))
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))

local Roster = {}

Roster.MAX_STARS = 5
Roster.MAX_STORED_EGGS = 40
Roster.STARTER = "Ember" -- given right away so the fight can start; swappable early
Roster.STARTER_SWAP_UNTIL_WAVE = 3
Roster.TUTORIAL_EGG_WAVE = 2 -- the first guaranteed egg (BUG-021)

local DataService = require(script.Parent.Parent:WaitForChild("Data"):WaitForChild("DataService"))
local GearService = require(script.Parent.Parent:WaitForChild("Gear"):WaitForChild("GearService"))
local PetService = require(script.Parent.Parent:WaitForChild("Pets"):WaitForChild("PetService"))
local DailyService = require(script.Parent.Parent:WaitForChild("Daily"):WaitForChild("DailyService"))

-- Server -> client: ("State", snapshot), ("EggDropped", ...), ("EggHatched", ...), ("DragonsGranted", ...)
local collectionEvent = Instance.new("RemoteEvent")
collectionEvent.Name = "CollectionEvent"
collectionEvent.Parent = ReplicatedStorage

local extraNestsFn: (Player) -> number = function(_)
	return 0
end
-- Main wires this to monetization's "extraNests" pass effect.
function Roster.setExtraNests(fn: (Player) -> number)
	extraNestsFn = fn
end

local autoHatchFn: (Player) -> boolean = function(_)
	return false
end
-- Main wires this to monetization's "autoHatch" pass effect.
function Roster.setAutoHatch(fn: (Player) -> boolean)
	autoHatchFn = fn
end

-- Other systems hook in here without requiring each other (Tutorial needs Roster).
local hatchedListeners: { (Player, any) -> () } = {}
function Roster.onHatched(fn: (Player, any) -> ())
	table.insert(hatchedListeners, fn)
end
local snapshotParts: { [string]: (Player, any) -> any } = {}
function Roster.addSnapshotPart(name: string, fn: (Player, any) -> any)
	snapshotParts[name] = fn
end

-- CombatService tells whether a special fight (Secret Boss, Boss Rush) is running.
local fightBusyFn: (Player) -> boolean = function(_)
	return false
end
function Roster.setFightBusy(fn: (Player) -> boolean)
	fightBusyFn = fn
end

-- Called after the starter changes, so the fight can restart with it (CombatService).
local starterListeners: { (Player) -> () } = {}
function Roster.onStarterChosen(fn: (Player) -> ())
	table.insert(starterListeners, fn)
end

local deps = {
	getData = DataService.getData,
	newUid = DataService.newUid,
	now = function(): number
		return os.time()
	end,
	notify = function(player: Player, kind: string, payload: any)
		collectionEvent:FireClient(player, kind, payload)
	end,
	extraNests = function(player: Player): number
		return extraNestsFn(player)
	end,
	autoHatch = function(player: Player): boolean
		return autoHatchFn(player) == true
	end,
}

local function rarityIndex(rarity: string): number
	return table.find(Dragons.RarityOrder, rarity) or 1
end

-- Owned uid of a dragon id, if any.
local function findOwned(data: any, dragonId: string): string?
	for uid, dragon in data.dragons do
		if dragon.id == dragonId then
			return uid
		end
	end
	return nil
end

-- How many of this dragon the player has had. Saves from before merging have no count:
-- there, every star was one copy.
local function copiesOf(dragon: any): number
	return if type(dragon.copies) == "number" then dragon.copies else 1 + (dragon.stars or 0)
end

-- Adds one dragon. Every duplicate counts as a copy for merging, and the first five also
-- add a star. Returns uid and what happened ("new", "star", "copy").
local function addDragon(data: any, dragonId: string): (string, string)
	local uid: any = findOwned(data, dragonId)
	if uid then
		local dragon = data.dragons[uid]
		dragon.copies = copiesOf(dragon) + 1
		if dragon.stars < Roster.MAX_STARS then
			dragon.stars += 1
			return uid, "star"
		end
		return uid, "copy"
	end
	uid = deps.newUid()
	data.dragons[uid] = { id = dragonId, rarity = Dragons.List[dragonId].rarity, stars = 0, copies = 1, tier = 0, level = 1, gear = {}, gotAt = deps.now() }
	if #data.team < CombatConfig.SQUAD_SIZE then
		table.insert(data.team, uid)
	end
	return uid, "new"
end

-- Before merging, a copy of a 5 star dragon only raised one shared Essence number that
-- nothing used. Those copies go back to the 5 star dragons, shared out evenly.
local function returnEssenceCopies(data: any)
	local essence = data.counters.essence
	if type(essence) ~= "number" or essence < 1 then
		return
	end
	local full = {}
	for uid, dragon in data.dragons do
		if dragon.stars >= Roster.MAX_STARS then
			table.insert(full, uid)
		end
	end
	if #full == 0 then
		return
	end
	table.sort(full)
	for i, uid in full do
		local share = essence // #full + (if i <= essence % #full then 1 else 0)
		data.dragons[uid].copies = copiesOf(data.dragons[uid]) + share
	end
	data.counters.essence = nil
end

-- Gives new players their starter. Safe to call on every load.
function Roster.ensureStarter(data: any)
	if next(data.dragons) == nil then
		local uid = addDragon(data, Roster.STARTER)
		data.counters.starterUid = uid
	end
	-- Saves from before Gold levels: every dragon starts at the player level.
	for _, dragon in data.dragons do
		if type(dragon.level) ~= "number" then
			dragon.level = math.max(1, data.level or 1)
		end
	end
	for _, dragon in data.dragons do
		dragon.copies = copiesOf(dragon)
		dragon.tier = CombatConfig.mergeTier(dragon.tier)
	end
	returnEssenceCopies(data)
	-- Drop squad entries that no longer exist (bad data never breaks the fight).
	local clean: { string } = {}
	for _, uid in data.team do
		if data.dragons[uid] and not table.find(clean, uid) and #clean < CombatConfig.SQUAD_SIZE then
			table.insert(clean, uid)
		end
	end
	if #clean == 0 then
		local uid = next(data.dragons)
		if uid then
			table.insert(clean, uid)
		end
	end
	data.team = clean
end

-- A dragon's own level (design doc 4.4). The player level caps it.
function Roster.levelOf(data, uid: string): number
	local dragon = data.dragons[uid]
	local own = if dragon and type(dragon.level) == "number" then dragon.level else (data.level or 1)
	return math.clamp(own, 1, math.max(1, data.level or 1))
end

-- How far a dragon may level now: its star cap and the player level, whichever is lower.
function Roster.levelCapOf(data, uid: string): number
	local dragon = data.dragons[uid]
	local starCap = CombatConfig.dragonMaxLevel(if dragon then dragon.stars else 0, if dragon then dragon.rarity else nil)
	return math.min(starCap, math.max(1, data.level or 1))
end

-- Gold for this dragon's next level from `level`. Every price goes through here, so the
-- buttons always show what is really paid (season pass dragons cost less).
local function levelCost(data, uid: string, level: number): number
	return math.ceil(CombatConfig.dragonLevelCost(level) * Season.levelCostFactor(data.dragons[uid].id))
end

-- The squad, front to back: { uid, id, stars, tier, level }.
function Roster.squad(data): { { uid: string, id: string, stars: number, tier: number, level: number } }
	local list = {}
	for _, uid in data.team do
		local dragon = data.dragons[uid]
		if dragon then
			table.insert(list, { uid = uid, id = dragon.id, stars = dragon.stars, tier = CombatConfig.mergeTier(dragon.tier), level = Roster.levelOf(data, uid) })
		end
	end
	return list
end

-- CombatService refreshes the fight when a dragon levels: fn(player, { { uid, from, to } }).
local levelledListeners: { (Player, any) -> () } = {}
function Roster.onLevelled(fn: (Player, any) -> ())
	table.insert(levelledListeners, fn)
end

local function levelledNow(player: Player, changes)
	for _, fn in levelledListeners do
		task.spawn(fn, player, changes)
	end
	Roster.push(player)
end

-- One level for one dragon, paid in Gold. Never past its star cap or the player level.
function Roster.levelDragon(player: Player, uid: any): (boolean, string?)
	local data = deps.getData(player)
	if not data or type(uid) ~= "string" or not data.dragons[uid] then
		return false, "NotOwned"
	end
	local level = Roster.levelOf(data, uid)
	if level >= CombatConfig.dragonMaxLevel(data.dragons[uid].stars, data.dragons[uid].rarity) then
		return false, "NeedsStars"
	end
	if level >= (data.level or 1) then
		return false, "AtPlayerLevel"
	end
	local cost = levelCost(data, uid, level)
	if (data.gold or 0) < cost then
		return false, "NotEnoughGold"
	end
	data.gold -= cost
	data.dragons[uid].level = level + 1
	levelledNow(player, { { uid = uid, from = level, to = level + 1 } })
	return true, nil
end

-- The next merge tier of a dragon the player has enough copies for, or nil.
local function nextMerge(dragon: any): any
	local tier = CombatConfig.MergeTiers[CombatConfig.mergeTier(dragon.tier) + 1]
	return if tier and copiesOf(dragon) >= tier.copies then tier else nil
end

-- Dragons a player can always get more of: the altar's pool (which holds every egg pool) and
-- the Secret dragons of the secret bosses, whose fragments hatch them again and again.
local endless: { [string]: boolean }? = nil
local function isEndless(dragonId: string): boolean
	if not endless then
		local found: { [string]: boolean } = {}
		for _, ids in (Roster :: any).getPool("Standard") do
			for _, id in ids do
				found[id] = true
			end
		end
		for id, boss in Bosses.List do
			if boss.tier == "Secret" then
				found[id] = true
			end
		end
		endless = found
	end
	return (endless :: any)[dragonId] == true
end

-- The most copies of this dragon the player can reach right now, or nil without a limit. The
-- client hides merges past it, so nobody chases a Golden starter that can't be had. It reads
-- the real sources: a dragon that gets a new one shows its merge button by itself.
local function copyLimit(dragon: any): number?
	if isEndless(dragon.id) then
		return nil
	end
	return math.max(copiesOf(dragon), Season.copiesOf(dragon.id, deps.now()))
end

-- Merges one dragon a tier up (normal, Golden, Diamond, Rainbow). It keeps its level,
-- stars, gear and squad place.
function Roster.mergeDragon(player: Player, uid: any): (boolean, string?)
	local data = deps.getData(player)
	if not data or type(uid) ~= "string" or not data.dragons[uid] then
		return false, "NotOwned"
	end
	local dragon = data.dragons[uid]
	local tier = CombatConfig.mergeTier(dragon.tier)
	if tier >= #CombatConfig.MergeTiers then
		return false, "MaxMerge"
	end
	if not nextMerge(dragon) then
		return false, "NotEnoughCopies"
	end
	dragon.copies = copiesOf(dragon)
	dragon.tier = tier + 1
	deps.notify(player, "DragonMerged", { uid = uid, dragonId = dragon.id, tier = dragon.tier })
	levelledNow(player, {}) -- a squad dragon gets stronger in the middle of the fight
	return true, nil
end

-- "Level up all" for the squad only: the cheapest level next (the lowest dragon), until
-- the Gold runs out or every squad dragon is at its cap. Pure: returns the new levels
-- by uid, how many levels and how much Gold, and why it stopped.
local function planLevelAll(data): ({ [string]: number }, number, number, string)
	local levels, caps = {}, {}
	for _, uid in data.team do
		if data.dragons[uid] then
			levels[uid] = Roster.levelOf(data, uid)
			caps[uid] = Roster.levelCapOf(data, uid)
		end
	end
	local gold = data.gold or 0
	local count, spent = 0, 0
	local reason = "AtPlayerLevel"
	while count < 10000 do
		local pick, pickLevel = nil, math.huge
		for _, uid in data.team do
			local level = levels[uid]
			if level and level < caps[uid] and level < pickLevel then
				pick, pickLevel = uid, level
			end
		end
		if not pick then
			break
		end
		local cost = levelCost(data, pick, pickLevel)
		if spent + cost > gold then
			reason = "NotEnoughGold"
			break
		end
		spent += cost
		levels[pick] = pickLevel + 1
		count += 1
	end
	return levels, count, spent, reason
end

-- For the button: { levels, gold } one tap would buy now; { 0, 0 } = nothing to buy.
-- Never nil, so the client always replaces the old numbers (BUG-039).
function Roster.levelAllPreview(data): any
	local _, count, spent = planLevelAll(data)
	return { levels = count, gold = spent }
end

-- Returns how many levels were bought, or 0 and why not.
function Roster.levelAll(player: Player): (number, string?)
	local data = deps.getData(player)
	if not data then
		return 0, "NotLoaded"
	end
	local levels, count, spent, reason = planLevelAll(data)
	if count == 0 then
		return 0, reason
	end
	data.gold -= spent
	local changes = {}
	for uid, to in levels do
		local from = Roster.levelOf(data, uid)
		if to ~= from then
			data.dragons[uid].level = to
			table.insert(changes, { uid = uid, from = from, to = to })
		end
	end
	levelledNow(player, changes)
	return count, nil
end

-- What the client may see. Egg contents stay secret until they hatch.
function Roster.snapshot(player: Player): any
	local data = deps.getData(player)
	if not data then
		return nil
	end
	local now = deps.now()
	local eggs = {}
	for uid, egg in data.eggs do
		eggs[uid] = { rarity = egg.rarity, source = egg.source, gotAt = egg.gotAt }
	end
	local nests = {}
	for i = 1, (Roster :: any).nestCount(player) do
		local nest = data.nests[i]
		if nest then
			nests[i] = { eggUid = nest.eggUid, startedAt = nest.startedAt, readyAt = nest.readyAt }
		else
			nests[i] = { empty = true }
		end
	end
	local dragons = {}
	for uid, dragon in data.dragons do
		dragons[uid] = {
			id = dragon.id,
			rarity = dragon.rarity,
			stars = dragon.stars,
			tier = CombatConfig.mergeTier(dragon.tier), -- 0 normal, 1 Golden, 2 Diamond, 3 Rainbow
			copies = copiesOf(dragon), -- how many the player has had, for merging
			copyLimit = copyLimit(dragon), -- the most it can reach now; nil = no limit
			level = Roster.levelOf(data, uid), -- its own level, capped by the player level
			levelCost = levelCost(data, uid, Roster.levelOf(data, uid)), -- Gold for the next level
			maxLevel = CombatConfig.dragonMaxLevel(dragon.stars, dragon.rarity), -- the cap from rarity and stars (the player level caps it too)
			stage = CombatConfig.evolutionOf(Roster.levelOf(data, uid)).name,
			gear = table.clone(dragon.gear),
			setBonuses = GearService.setBonusesFor(data, uid), -- { { set, pieces, stats, text } }
		}
	end
	return {
		now = now,
		nestLocks = (Roster :: any).nestLocks(player), -- what still opens the locked nests, in order
		dragons = dragons,
		team = table.clone(data.team),
		levelCap = data.level or 1, -- dragons level up to the player level
		levelAll = Roster.levelAllPreview(data), -- { levels, gold } one tap buys for the squad; 0 = nothing to buy
		eggs = eggs,
		eggsFull = not (Roster :: any).hasEggRoom(player), -- the egg bag is full: egg rewards wait, finds make room
		gearFull = GearService.isFull(data), -- the gear bag is full: finds turn the weakest spare piece into Essence
		nests = nests,
		gear = GearService.snapshot(data),
		gearEssence = data.counters.gearEssence or 0,
		pets = PetService.snapshot(data),
		daily = DailyService.snapshot(player, data),
		tutorial = if snapshotParts.tutorial then snapshotParts.tutorial(player, data) else nil,
		codex = if snapshotParts.codex then snapshotParts.codex(player, data) else nil,
		worldBoss = if snapshotParts.worldBoss then snapshotParts.worldBoss(player, data) else nil,
		season = if snapshotParts.season then snapshotParts.season(player, data) else nil, -- nil while no season runs
		rush = (Roster :: any).rushInfo(data),
		secret = {
			keys = data.counters.secretKeys or 0,
			fragments = table.clone(data.counters.fragments or {}),
			needed = CombatConfig.FRAGMENTS_TO_HATCH,
		},
		canChooseStarter = (Roster :: any).canChooseStarter(data),
		volumes = {
			music = data.settings.musicVolume or 0.5,
			effects = data.settings.effectsVolume or 0.6,
		},
		settings = {
			ambient = data.settings.ambient, -- moving worlds; nil = never chose (the client picks)
		},
		world = data.world or 1,
		worldsOpened = data.worldsOpened or 1,
		wave = data.wave,
		bestByWorld = table.clone(data.bestByWorld or {}),
	}
end

function Roster.notify(player: Player, kind: string, payload: any)
	deps.notify(player, kind, payload)
end

function Roster.push(player: Player)
	local snapshot = Roster.snapshot(player)
	if snapshot then
		deps.notify(player, "State", snapshot)
	end
end

GearService.setNotifier(deps.notify, Roster.push)
PetService.setNotifier(deps.notify, Roster.push)

-- Starter choice (design doc 3.1): Ember is given at once; it can be swapped for
-- another starter until wave 3.
function Roster.canChooseStarter(data): boolean
	local uid = data.counters.starterUid
	return uid ~= nil and data.dragons[uid] ~= nil and not data.counters.starterChosen
		and data.bestWave <= Roster.STARTER_SWAP_UNTIL_WAVE and (data.world or 1) == 1
end

function Roster.chooseStarter(player: Player, dragonId: any): boolean
	local data = deps.getData(player)
	if not data or type(dragonId) ~= "string" or not table.find(Dragons.StarterIds, dragonId) then
		return false
	end
	if not Roster.canChooseStarter(data) then
		return false
	end
	local dragon = data.dragons[data.counters.starterUid]
	dragon.id = dragonId
	dragon.rarity = Dragons.List[dragonId].rarity
	data.counters.starterChosen = true
	Roster.push(player)
	for _, fn in starterListeners do
		task.spawn(fn, player)
	end
	return true
end

-- Travel to an opened world (the world map). Starts it from wave 1, and the current
-- fight restarts there at once.
function Roster.travel(player: Player, world: any): (boolean, string?)
	local data = deps.getData(player)
	if not data or type(world) ~= "number" or world ~= math.floor(world) then
		return false, "BadRequest"
	end
	if world < 1 or world > (data.worldsOpened or 1) then
		return false, "Locked"
	end
	if fightBusyFn(player) then
		return false, "Busy"
	end
	if world == (data.world or 1) then
		return true, nil
	end
	data.world = world
	data.wave = 1
	data.bestByWorld[tostring(world)] = math.max(data.bestByWorld[tostring(world)] or 0, 1)
	Roster.push(player)
	for _, fn in starterListeners do
		task.spawn(fn, player)
	end
	return true, nil
end

-- Squad order, front to back. 1 to 4 owned, different dragons.
function Roster.setTeam(player: Player, uids: any): boolean
	local data = deps.getData(player)
	if not data or type(uids) ~= "table" then
		return false
	end
	local team = {}
	for i = 1, CombatConfig.SQUAD_SIZE + 1 do
		local uid = uids[i]
		if uid == nil then
			break
		end
		if i > CombatConfig.SQUAD_SIZE or type(uid) ~= "string" or not data.dragons[uid] or table.find(team, uid) then
			return false
		end
		table.insert(team, uid)
	end
	if #team == 0 then
		return false
	end
	data.team = team
	Roster.push(player)
	return true
end

-- Puts `uid` in the squad: in a free spot, or in place of the weakest member (lowest
-- power at its level and stars). The only Guardian (tank) or Mystic (healer) is never
-- replaced. Returns { uid, dragonId } of the one it replaced, or nil.
function Roster.joinInPlaceOfWeakest(data, uid: string): any
	if table.find(data.team, uid) then
		return nil
	end
	if #data.team < CombatConfig.SQUAD_SIZE then
		table.insert(data.team, uid)
		return nil
	end
	local roles = {}
	for _, member in data.team do
		local d = data.dragons[member]
		local role = d and Dragons.List[d.id] and Dragons.List[d.id].role
		if role then
			roles[role] = (roles[role] or 0) + 1
		end
	end
	local pick, pickPower = nil, math.huge
	for i, member in data.team do
		local d = data.dragons[member]
		local def = d and Dragons.List[d.id]
		if def then
			local only = (def.role == "Guardian" or def.role == "Mystic") and roles[def.role] == 1
			if not only then
				local power = CombatConfig.dragonStats(d.id, Roster.levelOf(data, member), d.stars, d.tier).power
				if power < pickPower then
					pick, pickPower = i, power
				end
			end
		end
	end
	if not pick then
		return nil -- (four dragons that are each the only tank or healer can't happen)
	end
	local out = data.team[pick]
	data.team[pick] = uid
	return { uid = out, dragonId = data.dragons[out].id }
end

-- One tap from "Join squad" with a full squad: `inUid` takes `outUid`'s place. If both
-- are in the squad they swap places. Returns ok, or an error.
function Roster.swapSquad(player: Player, outUid: any, inUid: any): (boolean, string?)
	local data = deps.getData(player)
	if not data or type(outUid) ~= "string" or type(inUid) ~= "string" then
		return false, "BadRequest"
	end
	if not data.dragons[outUid] or not data.dragons[inUid] then
		return false, "NotOwned"
	end
	local at = table.find(data.team, outUid)
	if not at or outUid == inUid then
		return false, "BadTeam"
	end
	local other = table.find(data.team, inUid)
	if other then
		data.team[other] = outUid
	end
	data.team[at] = inUid
	Roster.push(player)
	return true, nil
end

-- Gives dragons (summons, products, quests). All or nothing; never yields.
function Roster.grantDragons(player: Player, ids: any, source: string): boolean
	local data = deps.getData(player)
	if not data or type(ids) ~= "table" or #ids == 0 then
		return false
	end
	for _, id in ids do
		if type(id) ~= "string" or not Dragons.List[id] then
			return false
		end
	end
	local results = {}
	for _, id in ids do
		local uid, outcome = addDragon(data, id)
		table.insert(results, { uid = uid, dragonId = id, outcome = outcome })
	end
	deps.notify(player, "DragonsGranted", { source = source, results = results })
	Roster.push(player)
	return true
end

-- One star for a dragon the player owns; false if they don't own it.
function Roster.giveStar(player: Player, dragonId: string, source: string): boolean
	local data = deps.getData(player)
	return data ~= nil and findOwned(data, dragonId) ~= nil and Roster.grantDragons(player, { dragonId }, source)
end

function Roster.hasDragon(player: Player, dragonId: string): boolean
	local data = deps.getData(player)
	return data ~= nil and findOwned(data, dragonId) ~= nil
end

-- Turns an owned dragon into another one, keeping its level, stars, gear and squad place.
function Roster.changeDragon(player: Player, fromId: string, toId: string): boolean
	local data = deps.getData(player)
	local uid = data and findOwned(data, fromId)
	if not uid or not Dragons.List[toId] or findOwned(data, toId) then
		return false
	end
	data.dragons[uid].id = toId
	data.dragons[uid].rarity = Dragons.List[toId].rarity
	return true
end

-- Every dragon an egg of this rarity from this world could hold. Falls back to the
-- nearest lower rarity with dragons, so an egg is never empty.
function Roster.eggPool(world: number, rarity: string): ({ string }, string)
	for i = rarityIndex(rarity), 1, -1 do
		local r = Dragons.RarityOrder[i]
		local pool = Dragons.pool(world, r :: any)
		if #pool > 0 then
			return pool, r
		end
	end
	return { Roster.STARTER }, "Rare"
end

-- Rarity -> dragon ids for a summon banner: every world's egg pool joined, so the altar's
-- Mythics are all eight worlds' and not only Pyrecrest, which wave 15 gives everyone.
-- Season and event dragons (world 0) are in no egg pool, so they stay out. Secret
-- dragons come from secret bosses and their fragments, never from eggs, so only
-- World 1's (Goldenroot) stays in, as before; the banner rolls Secret, so it needs one.
-- The shown odds and the roll both read this same pool, so they always match.
function Roster.getPool(_bannerId: string): { [string]: { string } }
	local pools = {}
	for _, rarity in Dragons.RarityOrder do
		local ids = {}
		local last = if rarity == "Secret" then 1 else #Worlds.List
		for world = 1, last do
			for _, id in Dragons.pool(world, rarity :: any) do
				table.insert(ids, id)
			end
		end
		pools[rarity] = ids
	end
	return pools
end

-- What still opens a nest, in order, leaving out what the player already has: "wave30",
-- "world3", "pass". The client shows these on the locked nests (BUG-062: the pass opens
-- whichever nest is next, so a fixed text per nest number was wrong for pass owners).
function Roster.nestLocks(player: Player): { string }
	local data = deps.getData(player)
	if not data then
		return { "wave30", "world3", "pass" }
	end
	local locks = {}
	if not (data.bestWave >= 30 or (data.worldsOpened or 1) >= 2) then
		table.insert(locks, "wave30")
	end
	if not ((data.worldsOpened or 1) >= 3) then
		table.insert(locks, "world3")
	end
	if deps.extraNests(player) < 1 then
		table.insert(locks, "pass")
	end
	return locks
end

function Roster.nestCount(player: Player): number
	local data = deps.getData(player)
	if not data then
		return 1
	end
	-- Earned nests stay earned: bestWave and worldsOpened only ever go up, so travelling
	-- back to an earlier world keeps them (it used to read the current world). A nest that
	-- was hidden that way kept its egg in the save and hatched on time; it shows again now.
	local count = 1
	if data.bestWave >= 30 or (data.worldsOpened or 1) >= 2 then
		count += 1
	end
	if (data.worldsOpened or 1) >= 3 then
		count += 1
	end
	return math.min(4, count + deps.extraNests(player))
end

local function hatchSeconds(rarity: string): number
	local info = Dragons.Rarity[rarity :: any]
	return if info then info.hatchSeconds else 5
end

local function eggsInNests(data): { [string]: boolean }
	local inNest = {}
	for _, nest in data.nests do
		if nest then
			inNest[nest.eggUid] = true
		end
	end
	return inNest
end

local function placeInNest(data, index: number, eggUid: string)
	local egg = data.eggs[eggUid]
	local now = deps.now()
	local seconds = if egg.instant then 0 else hatchSeconds(egg.rarity)
	data.nests[index] = { eggUid = eggUid, startedAt = now, readyAt = now + seconds }
end

-- Keeps the nest list dense (DataStores dislike holes in arrays), and fills empty
-- nests. Free players place each egg with one tap (Roster.placeEgg); with the
-- Auto-Hatch pass, waiting eggs go in by themselves, oldest first. Tutorial eggs always
-- go in by themselves, so a new player sees their first hatch.
local function fillNests(player: Player, data: any)
	for i = #data.nests + 1, Roster.nestCount(player) do
		data.nests[i] = data.nests[i] or false
	end
	local auto = deps.autoHatch(player)
	local inNest = eggsInNests(data)
	for i = 1, Roster.nestCount(player) do
		if not data.nests[i] then
			-- The shortest hatch first, then the oldest (BUG-046).
			local pick, pickSeconds, pickAt = nil, math.huge, math.huge
			for uid, egg in data.eggs do
				if not inNest[uid] and (auto or egg.instant or egg.source == "Tutorial") then
					local seconds = if egg.instant then 0 else hatchSeconds(egg.rarity)
					if seconds < pickSeconds or (seconds == pickSeconds and egg.gotAt < pickAt) then
						pick, pickSeconds, pickAt = uid, seconds, egg.gotAt
					end
				end
			end
			if not pick then
				break
			end
			placeInNest(data, i, pick)
			inNest[pick] = true
		end
	end
end

-- One tap: puts a waiting egg into the first free nest.
function Roster.placeEgg(player: Player, eggUid: any): (boolean, string?)
	local data = deps.getData(player)
	if data and eggUid == nil then
		-- No egg named (the nest's own button): the one that hatches soonest (BUG-046).
		local inNest = eggsInNests(data)
		local best, bestSeconds, bestAt = nil, math.huge, math.huge
		for uid, egg in data.eggs do
			if not inNest[uid] then
				local seconds = hatchSeconds(egg.rarity)
				if seconds < bestSeconds or (seconds == bestSeconds and egg.gotAt < bestAt) then
					best, bestSeconds, bestAt = uid, seconds, egg.gotAt
				end
			end
		end
		eggUid = best
	end
	if not data or type(eggUid) ~= "string" or not data.eggs[eggUid] then
		return false, "NotOwned"
	end
	if eggsInNests(data)[eggUid] then
		return false, "AlreadyInNest"
	end
	fillNests(player, data)
	for i = 1, Roster.nestCount(player) do
		if not data.nests[i] then
			placeInNest(data, i, eggUid)
			Roster.push(player)
			return true, nil
		end
	end
	return false, "NoFreeNest"
end

-- Whether one more egg fits in storage.
function Roster.hasEggRoom(player: Player): boolean
	local data = deps.getData(player)
	if not data then
		return false
	end
	local count = 0
	for _ in data.eggs do
		count += 1
	end
	return count < Roster.MAX_STORED_EGGS
end

-- The lowest-rarity spare egg: waiting (in no nest), from a drop (Waves.FullEggBag.spare),
-- not fixed and not instant. Ties go to the oldest. nil if none.
function Roster.lowestSpareEgg(data: any): string?
	local nested: { [string]: boolean } = {}
	for _, nest in data.nests do
		if nest and nest.eggUid then
			nested[nest.eggUid] = true
		end
	end
	local best, bestEgg = nil, nil
	for uid, egg in data.eggs do
		if not nested[uid] and not egg.fixed and not egg.instant and Waves.FullEggBag.spare[egg.source or ""] then
			local a, b = rarityIndex(egg.rarity), bestEgg and rarityIndex(bestEgg.rarity) or math.huge
			if a < b or a == b and ((egg.gotAt or 0) < (bestEgg.gotAt or 0) or (egg.gotAt or 0) == (bestEgg.gotAt or 0) and uid < best) then
				best, bestEgg = uid, egg
			end
		end
	end
	return best
end

-- An egg that found no room, paid out as a little Gold (Waves.FullEggBag.goldSeconds).
local function payOutEgg(player: Player, data: any, rarity: string): number
	local seconds = Waves.FullEggBag.goldSeconds[rarity] or 0
	return DailyService.giveGoldMinutes(player, data, seconds / 60)
end

-- Room for one reward egg of `rarity` (quests, Codex, season): true if there is room, or
-- if a spare egg no rarer than the reward could be paid out to make it. The reward itself
-- is never paid out; with nothing spare that low it waits, as before.
function Roster.makeEggRoom(player: Player, rarity: string?): boolean
	local data = deps.getData(player)
	if not data then
		return false
	end
	if Roster.hasEggRoom(player) then
		return true
	end
	local weakUid = Roster.lowestSpareEgg(data)
	local weak = weakUid and data.eggs[weakUid]
	if not weak or rarityIndex(weak.rarity) > rarityIndex(rarity or "Common") then
		return false
	end
	data.eggs[weakUid :: string] = nil
	payOutEgg(player, data, weak.rarity)
	GearService.bagFullNotice(player, "eggs")
	return true
end

-- A dropped egg. Its dragon is rolled now and saved (monetization rule).
-- `fixedDragon` is for story rewards. Returns the egg uid, or nil if storage is full.
-- A find that made no room for itself was paid out: the second value is that Gold.
function Roster.giveEgg(player: Player, rarity: string, world: number, source: string, fixedDragon: string?, instant: boolean?): (string?, number?)
	local data = deps.getData(player)
	if not data then
		return nil
	end
	local count = 0
	for _ in data.eggs do
		count += 1
	end
	local full = count >= Roster.MAX_STORED_EGGS
	if full and (fixedDragon or not Waves.FullEggBag.makesRoom[source]) then
		return nil
	end
	local pool, poolRarity = Roster.eggPool(world, rarity)
	local dragonId = fixedDragon or pool[math.random(1, #pool)]
	if full then
		-- Make room: the lowest spare egg is paid out in Gold, or this one if it is no rarer.
		local weakUid = Roster.lowestSpareEgg(data)
		local weak = weakUid and data.eggs[weakUid]
		GearService.bagFullNotice(player, "eggs")
		if not weak or rarityIndex(poolRarity) <= rarityIndex(weak.rarity) then
			local gold = payOutEgg(player, data, poolRarity)
			Roster.push(player)
			return nil, gold
		end
		data.eggs[weakUid :: string] = nil
		payOutEgg(player, data, weak.rarity)
		count -= 1
	end
	local uid = deps.newUid()
	data.eggs[uid] = {
		rarity = if fixedDragon then Dragons.List[fixedDragon].rarity else poolRarity,
		dragonId = dragonId,
		world = world,
		source = source,
		gotAt = deps.now() + count * 1e-3, -- keeps arrival order stable
		instant = instant or nil,
		fixed = if fixedDragon then true else nil, -- its dragon was chosen, not rolled
	}
	fillNests(player, data)
	-- Free eggs with a fixed result are shown as gifts, never as luck.
	local isGift = source == "Tutorial" or source == "Fragments" or source == "DailyLogin" or source == "DailyQuest"
	deps.notify(player, "EggDropped", { uid = uid, rarity = data.eggs[uid].rarity, source = source, gift = isGift or nil })
	Roster.push(player)
	return uid
end

local function hatch(player: Player, data: any, eggUid: string)
	local egg = data.eggs[eggUid]
	if not egg then
		return
	end
	data.eggs[eggUid] = nil
	for i, nest in data.nests do
		if nest and nest.eggUid == eggUid then
			data.nests[i] = false
		end
	end
	local uid, outcome = addDragon(data, egg.dragonId)
	local replaced = nil
	if egg.instant and outcome == "new" then
		-- The tutorial Mythic is a gift to fight with: it starts at the player's level
		-- and joins the squad, in place of the weakest dragon if the squad is full.
		data.dragons[uid].level = math.max(1, data.level or 1)
		replaced = Roster.joinInPlaceOfWeakest(data, uid)
	end
	DailyService.progress(player, "hatch", 1)
	for _, fn in hatchedListeners do
		task.spawn(fn, player, egg)
	end
	deps.notify(player, "EggHatched", {
		eggUid = eggUid,
		dragonUid = uid,
		dragonId = egg.dragonId,
		rarity = egg.rarity,
		outcome = outcome,
		stars = data.dragons[uid].stars,
		copies = copiesOf(data.dragons[uid]),
		tier = CombatConfig.mergeTier(data.dragons[uid].tier),
		replaced = replaced, -- { uid, dragonId } it took the place of, or nil
	})
	if replaced then
		local def, old = Dragons.List[egg.dragonId], Dragons.List[replaced.dragonId]
		deps.notify(player, "SquadChanged", {
			added = uid,
			replaced = replaced.uid,
			text = string.format("%s took %s's place in your squad",
				if def then def.displayName else egg.dragonId, if old then old.displayName else replaced.dragonId),
		})
	end
end

-- Hatches every egg whose timer is done (also eggs that finished while offline).
function Roster.update(player: Player)
	local data = deps.getData(player)
	if not data then
		return
	end
	local now = deps.now()
	local changed = false
	for _, nest in table.clone(data.nests) :: { any } do
		if nest and nest.readyAt <= now then
			hatch(player, data, nest.eggUid)
			changed = true
		end
	end
	-- Instant eggs (the tutorial Mythic) never queue for a nest (BUG-034).
	local inNest = eggsInNests(data)
	for uid, egg in table.clone(data.eggs) :: { [string]: any } do
		if egg.instant and not inNest[uid] then
			hatch(player, data, uid)
			changed = true
		end
	end
	local before = #data.nests
	fillNests(player, data)
	if changed or #data.nests ~= before then
		Roster.push(player)
	end
end

-- For monetization: { secondsLeft, dragonId, pool }, or nil. Never yields.
function Roster.getEgg(player: Player, eggUid: any): any
	local data = deps.getData(player)
	local egg = data and type(eggUid) == "string" and data.eggs[eggUid]
	if not egg then
		return nil
	end
	local secondsLeft = hatchSeconds(egg.rarity)
	for _, nest in data.nests do
		if nest and nest.eggUid == eggUid then
			secondsLeft = math.max(0, nest.readyAt - deps.now())
		end
	end
	-- The odds shown before a paid skip must be real: an egg whose dragon was chosen (story
	-- rewards, fragments, gifts) holds that dragon for sure, so its "pool" is just that one.
	-- Older saves have no `fixed` flag: a dragon outside the roll pool was chosen too.
	local pool = Roster.eggPool(egg.world or 1, egg.rarity)
	if egg.fixed or not table.find(pool, egg.dragonId) then
		pool = { egg.dragonId }
	end
	return { secondsLeft = secondsLeft, dragonId = egg.dragonId, pool = pool }
end

-- For monetization: finish an egg now. Never yields.
function Roster.skipHatch(player: Player, eggUid: any): boolean
	local data = deps.getData(player)
	if not data or type(eggUid) ~= "string" or not data.eggs[eggUid] then
		return false
	end
	hatch(player, data, eggUid)
	fillNests(player, data)
	Roster.push(player)
	return true
end

-- The rarity actually stored for an egg (a pool can fall back to a lower one).
function Roster.eggRarity(player: Player, uid: string): string?
	local data = deps.getData(player)
	local egg = data and data.eggs[uid]
	return egg and egg.rarity
end

-- Secret dragon fragments (design doc 8.2): collected from secret bosses, and 100 of
-- them hatch that Secret dragon when the player chooses (HatchFragments).
function Roster.addFragments(player: Player, dragonId: string, count: number)
	local data = deps.getData(player)
	if not data then
		return
	end
	data.counters.fragments = data.counters.fragments or {}
	local have = (data.counters.fragments[dragonId] or 0) + count
	data.counters.fragments[dragonId] = have
	deps.notify(player, "Fragments", { dragonId = dragonId, have = have, need = CombatConfig.FRAGMENTS_TO_HATCH })
	Roster.push(player)
end

function Roster.hatchFragments(player: Player, dragonId: any): (boolean, string?)
	local data = deps.getData(player)
	local fragments = data and data.counters.fragments
	if not fragments or type(dragonId) ~= "string" or not Dragons.List[dragonId] then
		return false, "BadRequest"
	end
	if (fragments[dragonId] or 0) < CombatConfig.FRAGMENTS_TO_HATCH then
		return false, "NotEnough"
	end
	fragments[dragonId] -= CombatConfig.FRAGMENTS_TO_HATCH
	local egg = Roster.giveEgg(player, Dragons.List[dragonId].rarity, 1, "Fragments", dragonId, true)
	if not egg then
		fragments[dragonId] += CombatConfig.FRAGMENTS_TO_HATCH
		return false, "Full"
	end
	return true, nil
end

-- Boss Rush info for the screen: tickets left today, the lineup and the best run.
function Roster.rushInfo(data): any
	local lineup = {}
	for _, id in Bosses.RushOrder do
		local boss = Bosses.List[id]
		if boss and boss.world < (data.worldsOpened or 1) then
			table.insert(lineup, id)
		end
	end
	local today = os.date("!%Y-%m-%d")
	local used = if data.counters.rushDay == today then data.counters.rushUsed or 0 else 0
	local tickets = math.max(0, CombatConfig.BossRush.ticketsPerDay - used)
	local now = os.time()
	return {
		tickets = tickets,
		nextTicketAt = if tickets == 0 then now - now % 86400 + 86400 else nil,
		lineup = lineup,
		best = data.counters.rushBest or 0,
	}
end

-- Rolls the egg drops of one kill. Bosses use Waves.BossDrops.
function Roster.rollKillDrops(player: Player, world: number, bossTier: string?): { { kind: string, rarity: string } }
	local drops = {}
	if bossTier then
		local table_ = Waves.BossDrops[bossTier :: any]
		if table_ then
			for _ = 1, table_.eggs do
				local rarity = Waves.pickRarity(world, math.random(), table_.eggMin)
				local uid = Roster.giveEgg(player, rarity, world, "Boss")
				if uid then
					table.insert(drops, { kind = "egg", rarity = Roster.eggRarity(player, uid) or rarity })
				end
			end
		end
	elseif not (deps.getData(player).counters.tutorialEgg5 or world > 1) then
		-- No wave eggs before the "Your first egg" gift, so that gift really is the first.
	elseif math.random() * 100 < Waves.eggChance(world) * PetService.buffs(deps.getData(player)).EggFind then
		local rarity = Waves.pickRarity(world, math.random())
		local uid = Roster.giveEgg(player, rarity, world, "Wave")
		if uid then
			table.insert(drops, { kind = "egg", rarity = Roster.eggRarity(player, uid) or rarity })
		end
	end
	return drops
end

-- (The first-ten-minutes gifts live in Tutorial/TutorialService.)

-- A fresh save gets its starter the moment it loads, so the first GetState and
-- State push already hold it (BUG-020).
DataService.onLoaded(function(player: Player, data)
	Roster.ensureStarter(data)
	Roster.push(player)
end)

return Roster
