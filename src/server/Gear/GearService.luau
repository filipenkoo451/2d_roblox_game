--!strict
-- Dragon gear (design doc section 5): drops, slots by dragon rarity, attunement,
-- upgrades, salvage into Gear Essence and fusing. Numbers: Config/Gear.
-- Gear lives in the player's save (data.gear, dragon.gear[slot] = gearUid).
-- Nothing here yields. Client contract: docs/production/handoffs/logic.md ("Gear").

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Gear = require(ConfigFolder:WaitForChild("Gear"))
local Dragons = require(ConfigFolder:WaitForChild("Dragons"))
local Waves = require(ConfigFolder:WaitForChild("Waves"))
local Worlds = require(ConfigFolder:WaitForChild("Worlds"))
local DataService = require(script.Parent.Parent:WaitForChild("Data"):WaitForChild("DataService"))

local GearService = {}

export type Totals = {
	Health: number,
	Power: number,
	Defense: number,
	AttackSpeed: number,
	CritChance: number,
	CritDamage: number,
	Energy: number,
	GoldFind: number,
	GearFind: number,
}

local STATS = { "Health", "Power", "Defense", "AttackSpeed", "CritChance", "CritDamage", "Energy", "GoldFind", "GearFind" }

local function emptyTotals(): Totals
	local t: any = {}
	for _, s in STATS do
		t[s] = 0
	end
	return t
end

local function rarityIndex(rarity: string): number
	return table.find(Dragons.RarityOrder, rarity) or 1
end

local function count(t): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

-- A fresh piece. `slot` nil = random slot. `random` returns 0 up to 1.
function GearService.roll(rarity: string, slot: string?, random: (() -> number)?): any
	local rng = (random or math.random) :: () -> number
	local slotId = slot or Gear.SlotOrder[math.floor(rng() * #Gear.SlotOrder) + 1]
	local info = Gear.Rarity[rarity] or Gear.Rarity.Common
	local item: any = { slot = slotId, rarity = rarity, level = 0, bonuses = {} }
	if slotId == "Charm" then
		local stats = {}
		for stat in Gear.CharmStats do
			table.insert(stats, stat)
		end
		table.sort(stats)
		item.charm = stats[math.floor(rng() * #stats) + 1]
	end
	local pool = {}
	for stat in Gear.Bonuses do
		table.insert(pool, stat)
	end
	table.sort(pool)
	for _ = 1, math.min(info.bonuses, #pool) do
		local stat = table.remove(pool, math.floor(rng() * #pool) + 1) :: string
		local range = (Gear.Bonuses :: any)[stat]
		local value = (range[1] + (range[2] - range[1]) * rng()) * info.main
		table.insert(item.bonuses, { stat = stat, value = math.floor(value * 10000 + 0.5) / 10000 })
	end
	return item
end

-- A piece's main stats and bonuses at its level, before attunement.
function GearService.itemParts(item): ({ [string]: number }, { { stat: string, value: number } })
	local info = Gear.Rarity[item.rarity] or Gear.Rarity.Common
	local level = item.level or 0
	local mainOut = {}
	local main = if item.slot == "Charm" and item.charm
		then { [item.charm] = (Gear.CharmStats :: any)[item.charm] }
		else (Gear.Slots :: any)[item.slot] and (Gear.Slots :: any)[item.slot].main or {}
	for stat, value in main do
		mainOut[stat] = value * info.main * (1 + Gear.MAIN_PER_LEVEL * level)
	end
	local steps = 0
	for _, at in Gear.BONUS_STEP_LEVELS do
		if level >= at then
			steps += 1
		end
	end
	local bonusOut = {}
	for _, bonus in (item.bonuses or {}) :: { any } do
		table.insert(bonusOut, { stat = bonus.stat, value = bonus.value * (1 + Gear.BONUS_STEP * steps) })
	end
	return mainOut, bonusOut
end

-- A piece's own stats at its level, before attunement.
function GearService.itemStats(item): { [string]: number }
	local main, bonuses = GearService.itemParts(item)
	local out = table.clone(main)
	for _, bonus in bonuses do
		out[bonus.stat] = (out[bonus.stat] or 0) + bonus.value
	end
	return out
end

-- How strongly a piece works on a dragon (design doc 5.3).
function GearService.attunement(gearRarity: string, dragonRarity: string): number
	local g, d = rarityIndex(gearRarity), rarityIndex(dragonRarity)
	if g > d then
		return Gear.OVER_RARITY_STRENGTH
	elseif g == d then
		return Gear.MATCHED_BONUS
	end
	return 1
end

-- Slots a dragon of this rarity can use, in order.
function GearService.slotsFor(dragonRarity: string): { string }
	local info = Dragons.Rarity[dragonRarity :: any]
	local n = if info then info.gearSlots else 1
	local list = {}
	for i = 1, math.min(n, #Gear.SlotOrder) do
		list[i] = Gear.SlotOrder[i]
	end
	return list
end

-- The ability a piece has at its rarity, scaled, or nil. `kind` = "passive" or "active".
function GearService.ability(item, kind: string): any
	local from = (Gear.ABILITY_FROM :: any)[kind]
	if rarityIndex(item.rarity) < rarityIndex(from) then
		return nil
	end
	local def = Gear.Abilities[item.slot]
	local base = def and def[kind]
	if not base then
		return nil
	end
	local scale = Gear.AbilityScale[item.rarity] or 1
	local out = table.clone(base)
	if kind == "passive" then
		out.value = base.value * scale
	else
		out.multiplier = base.multiplier * scale
	end
	return out
end

-- Abilities work only when the gear isn't rarer than its dragon (design doc 5.3).
local function abilityUnlocked(item, dragon): boolean
	return rarityIndex(item.rarity) <= rarityIndex(dragon.rarity)
end

-- The lowest dragon rarity that has this slot (for "needs an Epic dragon").
function GearService.rarityForSlot(slot: string): string
	local index = table.find(Gear.SlotOrder, slot :: any) or 1
	for _, rarity in Dragons.RarityOrder do
		local info = Dragons.Rarity[rarity :: any]
		if info and info.gearSlots >= index then
			return rarity
		end
	end
	return "Secret"
end

-- Everything a dragon's equipped gear adds, passives included. BossDamage and
-- BossGuard are extra fields next to the stats.
function GearService.totalsFor(data, dragonUid: string): any
	local totals: any = emptyTotals()
	totals.BossDamage = 0
	totals.BossGuard = 0
	local dragon = data.dragons[dragonUid]
	if not dragon then
		return totals
	end
	for _, gearUid in dragon.gear or {} do
		local item = data.gear[gearUid]
		if item then
			local strength = GearService.attunement(item.rarity, dragon.rarity)
			for stat, value in GearService.itemStats(item) do
				totals[stat] = (totals[stat] or 0) + value * strength
			end
			local passive = abilityUnlocked(item, dragon) and GearService.ability(item, "passive")
			if passive then
				totals[passive.kind] = (totals[passive.kind] or 0) + passive.value
			end
		end
	end
	-- World set bonuses: several pieces of one set on this dragon.
	for _, bonus in GearService.setBonusesFor(data, dragonUid) do
		for stat, value in bonus.stats do
			totals[stat] = (totals[stat] or 0) + value
		end
	end
	return totals
end

-- The set bonuses a dragon has earned: { { set, pieces, stats, text } }.
function GearService.setBonusesFor(data, dragonUid: string): { any }
	local dragon = data.dragons[dragonUid]
	local counts = {}
	for _, gearUid in (dragon and dragon.gear) or {} do
		local item = data.gear[gearUid]
		if item and item.set then
			counts[item.set] = (counts[item.set] or 0) + 1
		end
	end
	local earned = {}
	for set, n in counts do
		for _, bonus in Gear.SetBonuses do
			if n >= bonus.pieces then
				table.insert(earned, { set = set, pieces = bonus.pieces, stats = bonus.stats, text = bonus.text })
			end
		end
	end
	return earned
end

-- Timed attacks from a dragon's gear (Legendary and up, attuned).
function GearService.activesFor(data, dragonUid: string): { any }
	local list = {}
	local dragon = data.dragons[dragonUid]
	if not dragon then
		return list
	end
	for slot, gearUid in dragon.gear or {} do
		local item = data.gear[gearUid]
		local active = item and abilityUnlocked(item, dragon) and GearService.ability(item, "active")
		if active then
			active.slot = slot
			active.rarity = item.rarity
			table.insert(list, active)
		end
	end
	table.sort(list, function(a, b)
		return a.slot < b.slot
	end)
	return list
end

-- Gold find and gear find of the whole squad (they help the team).
function GearService.squadFind(data): (number, number)
	local gold, gear = 0, 0
	for _, uid in data.team do
		local t = GearService.totalsFor(data, uid)
		gold += t.GoldFind
		gear += t.GearFind
	end
	return gold, gear
end

local notify: (Player, string, any) -> () = function() end
local push: (Player) -> () = function() end
-- Roster wires this so gear news goes out on CollectionEvent with the rest.
function GearService.setNotifier(n: (Player, string, any) -> (), p: (Player) -> ())
	notify, push = n, p
end

-- Full bags: the "BagFull" notice goes out once per bag per server visit, so a full bag
-- doesn't toast on every drop. `bag` is "gear" or "eggs". Roster uses this for eggs.
local bagNoticeSent: { [Player]: { [string]: boolean } } = setmetatable({} :: any, { __mode = "k" })
function GearService.bagFullNotice(player: Player, bag: string)
	local sent = bagNoticeSent[player]
	if not sent then
		sent = {}
		bagNoticeSent[player] = sent
	end
	if not sent[bag] then
		sent[bag] = true
		notify(player, "BagFull", { bag = bag })
	end
end

-- Whether the gear bag holds Gear.MAX_STORED pieces (the menus show "FULL").
function GearService.isFull(data): boolean
	return count(data.gear) >= Gear.MAX_STORED
end

-- Higher is stronger: rarity first, then upgrade level.
local function strength(item): number
	return rarityIndex(item.rarity) * 1000 + (item.level or 0)
end

-- The weakest spare piece: not worn, and from a drop (Gear.FullBag.spare). Ties go to
-- the oldest. nil if every piece is worn or protected.
function GearService.weakestSpare(data): string?
	local worn: { [string]: boolean } = {}
	for _, dragon in data.dragons do
		for _, uid in dragon.gear or {} do
			worn[uid] = true
		end
	end
	local best, bestItem = nil, nil
	for uid, item in data.gear do
		if not worn[uid] and Gear.FullBag.spare[item.source or ""] then
			local better = not bestItem
				or strength(item) < strength(bestItem)
				or strength(item) == strength(bestItem)
					and ((item.gotAt or 0) < (bestItem.gotAt or 0) or (item.gotAt or 0) == (bestItem.gotAt or 0) and uid < best)
			if better then
				best, bestItem = uid, item
			end
		end
	end
	return best
end

-- Room for one reward piece of `rarity` (Codex): true if there is room, or if a spare
-- piece no stronger than a fresh piece of that rarity could become Essence to make it.
-- The reward itself is never salvaged; with nothing spare that weak it waits, as before.
function GearService.makeRoom(player: Player, rarity: string): boolean
	local data = DataService.getData(player)
	if not data then
		return false
	end
	if not GearService.isFull(data) then
		return true
	end
	local weakUid = GearService.weakestSpare(data)
	local weak = weakUid and data.gear[weakUid]
	if not weak or strength(weak) > strength({ rarity = rarity, level = 0 }) then
		return false
	end
	data.gear[weakUid :: string] = nil
	data.counters.gearEssence = (data.counters.gearEssence or 0) + GearService.salvageValue(weak)
	GearService.bagFullNotice(player, "gear")
	return true
end

-- A new piece. Returns its uid; a find that made no room for itself became Essence, and
-- the second value is that Essence.
function GearService.give(player: Player, rarity: string, source: string, slot: string?, world: number?, set: string?): (string?, number?)
	local data = DataService.getData(player)
	if not data then
		return nil
	end
	local full = count(data.gear) >= Gear.MAX_STORED
	if full and not Gear.FullBag.makesRoom[source] then
		return nil
	end
	local item = GearService.roll(rarity, slot or (if world then Gear.pickSlot(world, math.random()) else nil))
	item.source = source
	-- The world set this piece belongs to (set bonuses).
	local w = Worlds.List[world or 1]
	item.set = set or (w and w.gearSet) or nil
	item.gotAt = os.time()
	if full then
		-- Make room: the weakest spare piece becomes Essence, or this one if it is no stronger.
		local weakUid = GearService.weakestSpare(data)
		local weak = weakUid and data.gear[weakUid]
		GearService.bagFullNotice(player, "gear")
		if not weak or strength(item) <= strength(weak) then
			local essence = GearService.salvageValue(item)
			data.counters.gearEssence = (data.counters.gearEssence or 0) + essence
			push(player)
			return nil, essence
		end
		data.gear[weakUid :: string] = nil
		data.counters.gearEssence = (data.counters.gearEssence or 0) + GearService.salvageValue(weak)
	end
	local uid = DataService.newUid()
	data.gear[uid] = item
	notify(player, "GearDropped", { uid = uid, slot = item.slot, rarity = rarity, source = source, gift = source == "Tutorial" or nil })
	return uid
end

-- Gear drops of one kill: Waves.gearChance(world) per mob (raised by gear find), or the
-- boss table's guaranteed pieces.
function GearService.rollKillDrops(player: Player, world: number, bossTier: string?): { { kind: string, rarity: string } }
	local data = DataService.getData(player)
	if not data then
		return {}
	end
	local drops = {}
	local changed = false
	if bossTier then
		local t = Waves.BossDrops[bossTier :: any]
		if t then
			for _ = 1, t.gear do
				local rarity = Waves.pickRarity(world, math.random(), t.gearMin)
				if GearService.give(player, rarity, "Boss", nil, world) then
					table.insert(drops, { kind = "gear", rarity = rarity })
					changed = true
				end
			end
			if t.mythicGearChance and math.random() * 100 < t.mythicGearChance then
				if GearService.give(player, "Mythic", "Boss", nil, world) then
					table.insert(drops, { kind = "gear", rarity = "Mythic" })
					changed = true
				end
			end
		end
	else
		local _, gearFind = GearService.squadFind(data)
		local chance = Waves.gearChance(world)
		if math.random() * 100 < chance * (1 + gearFind) then
			local rarity = Waves.pickRarity(world, math.random())
			if GearService.give(player, rarity, "Wave", nil, world) then
				table.insert(drops, { kind = "gear", rarity = rarity })
				changed = true
			end
		end
	end
	if changed then
		push(player)
	end
	return drops
end

-- Requests ---------------------------------------------------------------------------

local function wearer(data, gearUid: string): (string?, string?)
	for dragonUid, dragon in data.dragons do
		for slot, uid in dragon.gear or {} do
			if uid == gearUid then
				return dragonUid, slot
			end
		end
	end
	return nil, nil
end

local equippedListeners: { (Player) -> () } = {}
function GearService.onEquipped(fn: (Player) -> ())
	table.insert(equippedListeners, fn)
end

function GearService.equip(player: Player, dragonUid: any, gearUid: any): (boolean, string?)
	local data = DataService.getData(player)
	if not data or type(dragonUid) ~= "string" or type(gearUid) ~= "string" then
		return false, "BadRequest"
	end
	local dragon, item = data.dragons[dragonUid], data.gear[gearUid]
	if not dragon or not item then
		return false, "NotOwned"
	end
	if not table.find(GearService.slotsFor(dragon.rarity), item.slot) then
		return false, "SlotLocked:" .. GearService.rarityForSlot(item.slot)
	end
	local oldWearer, oldSlot = wearer(data, gearUid)
	if oldWearer and oldSlot then
		data.dragons[oldWearer].gear[oldSlot] = nil
	end
	dragon.gear = dragon.gear or {}
	dragon.gear[item.slot] = gearUid -- whatever was there goes back to the bag
	for _, fn in equippedListeners do
		task.spawn(fn, player)
	end
	push(player)
	return true, nil
end

function GearService.unequip(player: Player, gearUid: any): (boolean, string?)
	local data = DataService.getData(player)
	if not data or type(gearUid) ~= "string" then
		return false, "BadRequest"
	end
	local who, slot = wearer(data, gearUid)
	if not who or not slot then
		return false, "NotWorn"
	end
	data.dragons[who].gear[slot] = nil
	push(player)
	return true, nil
end

function GearService.upgradeCost(data, item): (number, number)
	-- The best wave ever reached, so travelling back to an early world never makes it cheaper (BUG-022).
	local wave = math.max(1, data.bestWave or 1)
	local r = rarityIndex(item.rarity)
	return Gear.upgradeGold(item.level, r, wave), Gear.upgradeEssence(item.level, r)
end

function GearService.upgrade(player: Player, gearUid: any): (boolean, string?)
	local data = DataService.getData(player)
	local item = data and type(gearUid) == "string" and data.gear[gearUid]
	if not item then
		return false, "NotOwned"
	end
	if item.level >= Gear.MAX_LEVEL then
		return false, "MaxLevel"
	end
	local gold, essence = GearService.upgradeCost(data, item)
	local have = data.counters.gearEssence or 0
	if data.gold < gold then
		return false, "NotEnoughGold"
	end
	if have < essence then
		return false, "NotEnoughEssence"
	end
	data.gold -= gold
	data.counters.gearEssence = have - essence
	item.level += 1
	push(player)
	return true, nil
end

function GearService.salvageValue(item): number
	return Gear.salvageEssence(rarityIndex(item.rarity), item.level or 0)
end

function GearService.salvage(player: Player, gearUid: any): (boolean, string?)
	local data = DataService.getData(player)
	local item = data and type(gearUid) == "string" and data.gear[gearUid]
	if not item then
		return false, "NotOwned"
	end
	local who, slot = wearer(data, gearUid)
	if who and slot then
		data.dragons[who].gear[slot] = nil
	end
	data.gear[gearUid] = nil
	data.counters.gearEssence = (data.counters.gearEssence or 0) + GearService.salvageValue(item)
	push(player)
	return true, nil
end

-- Three pieces of one rarity and slot -> one random piece of the next rarity, same slot.
function GearService.fuse(player: Player, uids: any): (boolean, string?)
	local data = DataService.getData(player)
	if not data or type(uids) ~= "table" or #uids ~= Gear.FUSE_COUNT then
		return false, "BadRequest"
	end
	-- Only the list part counts: extra keys in the request are ignored, never fused.
	uids = table.move(uids, 1, Gear.FUSE_COUNT, 1, {})
	local first
	local seen = {}
	-- By index, so a list with a hole ({ a, nil, c } can still have # == 3) is refused
	-- instead of fusing two pieces (security check, 2026-12-25).
	for i = 1, Gear.FUSE_COUNT do
		local uid = uids[i]
		local item = type(uid) == "string" and data.gear[uid]
		if not item or seen[uid] then
			return false, "NotOwned"
		end
		seen[uid] = true
		first = first or item
		if item.rarity ~= first.rarity or item.slot ~= first.slot then
			return false, "Mismatch"
		end
	end
	local nextIndex = rarityIndex(first.rarity) + 1
	local nextRarity = Dragons.RarityOrder[nextIndex]
	if not nextRarity then
		return false, "MaxRarity"
	end
	local slot = first.slot
	local set = first.set
	for i = 1, Gear.FUSE_COUNT do
		local uid = uids[i]
		local who, s = wearer(data, uid)
		if who and s then
			data.dragons[who].gear[s] = nil
		end
		data.gear[uid] = nil
	end
	local newUid = GearService.give(player, nextRarity, "Fuse", slot, nil, set)
	push(player)
	return newUid ~= nil, if newUid then nil else "Full"
end

-- What the client may see.
function GearService.snapshot(data): any
	local list = {}
	for uid, item in data.gear do
		local who = wearer(data, uid)
		local gold, essence = GearService.upgradeCost(data, item)
		local main, bonuses = GearService.itemParts(item)
		list[uid] = {
			slot = item.slot,
			rarity = item.rarity,
			level = item.level,
			maxLevel = Gear.MAX_LEVEL,
			charm = item.charm,
			main = main, -- [stat] = value, 0.12 = +12%
			bonuses = bonuses, -- { { stat, value } }
			stats = GearService.itemStats(item),
			set = item.set, -- world set key, e.g. "Hellforged" (players read Worlds.gearSetName)
			passive = GearService.ability(item, "passive"), -- { name, text, ... } from Epic
			active = GearService.ability(item, "active"), -- { name, text, cooldown, ... } from Legendary
			abilityLocked = who ~= nil and data.dragons[who] ~= nil and not abilityUnlocked(item, data.dragons[who]) or nil,
			wornBy = who,
			upgradeGold = gold,
			upgradeEssence = essence,
			salvage = GearService.salvageValue(item),
		}
	end
	return list
end

return GearService
