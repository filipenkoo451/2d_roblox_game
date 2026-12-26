-- Plays the real server code like a person would: hatches eggs, fields the best squad,
-- equips, fuses and upgrades gear, buys and merges pets. Prints the day each world is cleared.
--
--   lune run docs/design/monetization/player-sim <active hours a day> <days> <gear and pets 1/0> <seed>
--
-- About 2 real seconds per simulated day. Assumes 2x speed while active and one offline payout
-- a day. Pass a fifth argument of 0 to leave out login gifts, quests, Secret Keys and Boss Rush.
-- Worlds without dragons of their own yet borrow world 1's. Codex rewards are claimed as
-- soon as they are ready. SUMMON=1 also spends all earned Gems at the Summon Altar, and
-- MERGE=0 leaves out merging, and
-- SC=0.1 tries another chance (percent) for a secret boss to appear after a wave.
-- Needs dragon levels paid with Gold (Roster.levelAll) and the server world boss.
local process = require("@lune/process")
local FakeRoblox = require("../../../tests/lib/FakeRoblox")
local a = process.args
local perDay, days, useGear, seed, useDaily = tonumber(a[1]), tonumber(a[2]), a[3] ~= "0", tonumber(a[4] or "1"), a[5] ~= "0"
local world = FakeRoblox.start(seed)
local function mod(...) return world.module("ServerScriptService", "Server", ...) end
local Roster, GearS, DataS = mod("Dragons", "Roster"), mod("Gear", "GearService"), mod("Data", "DataService")
local Config = world.module("ReplicatedStorage", "Shared", "CombatConfig")
local Gear = world.module("ReplicatedStorage", "Shared", "Config", "Gear")
local Waves = world.module("ReplicatedStorage", "Shared", "Config", "Waves")
local Dragons = world.module("ReplicatedStorage", "Shared", "Config", "Dragons")
local base, hasDragons = {}, {}
for id, d in Dragons.List do
	hasDragons[d.world] = true
	if d.world == 1 then base[id] = d end
end
for w = 2, 8 do
	if hasDragons[w] then continue end
	for id, d in base do local c = table.clone(d); c.id = id .. "_" .. w; c.world = w; Dragons.List[c.id] = c end
end
Roster.push = function() end
local CodexS = mod("Codex", "CodexService")
GearS.setNotifier(function() end, function() end)
local Pets = world.module("ReplicatedStorage", "Shared", "Config", "Pets")
local PetS = mod("Pets", "PetService")
local DailyS, Bosses = mod("Daily", "DailyService"), world.module("ReplicatedStorage", "Shared", "Config", "Bosses")
local eggsBought, firstPet, dayNow, petBuffs = 0, {}, 0, { Power = 1, AttackSpeed = 1 }
local function buyPets(player, data)
	if not useGear then return end
	local bought = false
	while true do
		local ok, _, r = PetS.buyEgg(player)
		if not ok then break end
		eggsBought += 1; bought = true
		firstPet[r.rarity] = firstPet[r.rarity] or dayNow
	end
	if bought then
		local list = {}
		for id, o in data.pets do
			if not o.golden and o.count >= Pets.MERGE_COUNT then PetS.merge(player, id) end
			local p = Pets.get(id)
			if (p.buff == "Power" or p.buff == "AttackSpeed") and (o.golden or o.count > 0) then table.insert(list, { id = id, v = Pets.buffPercent(p, o.golden) }) end
		end
		table.sort(list, function(x, y) return x.v > y.v end)
		table.clear(data.petTeam)
		for i = 1, math.min(PetS.slots(data), #list) do data.petTeam[i] = list[i].id end
	end
	petBuffs = PetS.buffs(data)
end
local W = { Power = 1, AttackSpeed = 1, CritChance = 1, CritDamage = 0.25, Health = 0.8, Defense = 1, Energy = 0.3, GoldFind = 0.05, GearFind = 0.05 }
local RI = {}; for i, r in Dragons.RarityOrder do RI[r] = i end
local function itemScore(item, rarity)
	local s = 0
	for stat, v in GearS.itemStats(item) do s += (W[stat] or 0) * v end
	return s * (if rarity then GearS.attunement(item.rarity, rarity) else 1)
end
local played = 0
local WBS, WB = mod("WorldBoss", "WorldBossService"), world.module("ReplicatedStorage", "Shared", "Config", "WorldBoss")
local fights, rankCount, gemsWB = 0, {}, 0
local finishWB = WBS.finish
WBS.finish = function(...)
	local r = finishWB(...)
	fights += 1
	if r and r.rank then rankCount[r.rank] = (rankCount[r.rank] or 0) + 1; gemsWB += r.rewards.gems or 0 end
	return r
end
local behind, short, checks = 0, 0, 0
local starCapped, checksIn = {}, {}
local fragWins, secretTries = {}, 0
local firstMerge = {}
local marks, codex, summons, lastSummonError = {}, 0, 0, nil
-- Value of a dragon once it is levelled as far as its stars allow. A rarer dragon wears
-- more gear, so `perSlot`, what one worn piece adds now, counts for each of its slots.
local perSlot = 0
local function dscore(d, level)
	local reach = math.min(level, (Config :: any).dragonMaxLevel(d.stars, d.rarity))
	local merged = Config.MergeTiers[d.tier or 0]
	return Dragons.Rarity[d.rarity].statMultiplier * (if merged then merged.bonus else 1) * (1 + perSlot * #GearS.slotsFor(d.rarity)) * (1 + Config.STAR_BONUS * d.stars) * Config.POWER_GROWTH ^ (reach - level)
end
local function manage(player)
	local data = DataS.getData(player)
	-- eggs
	local waiting = {}
	local inNest = {}
	for _, n in data.nests do if n then inNest[n.eggUid] = true end end
	for uid, e in data.eggs do if not inNest[uid] then table.insert(waiting, { uid = uid, r = RI[e.rarity] }) end end
	table.sort(waiting, function(x, y) return x.r > y.r end)
	for _, e in waiting do if not Roster.placeEgg(player, e.uid) then break end end
	-- merge every dragon with enough copies (the first of each tier is noted)
	for uid, d in data.dragons do
		while Roster.mergeDragon(player, uid) do
			local key = `{Config.MergeTiers[d.tier].name} {d.rarity}`
			if not firstMerge[key] then firstMerge[key] = dayNow end
		end
	end
	-- squad
	local worn, pieces = 0, 0
	for _, uid in data.team do
		for _, gearUid in data.dragons[uid].gear do
			local item = data.gear[gearUid]
			if item then
				worn += itemScore(item)
				pieces += 1
			end
		end
	end
	perSlot = if pieces > 0 then worn / pieces else 0
	local list = {}
	for uid, d in data.dragons do table.insert(list, { uid = uid, d = d, s = dscore(d, data.level), role = Dragons.List[d.id].role }) end
	table.sort(list, function(x, y) return if x.s == y.s then x.uid < y.uid else x.s > y.s end)
	local team = {}
	local mystic, guard = 0, 0
	for _, e in list do
		if #team < 4 then
			if e.role == "Mystic" then if mystic >= 1 then continue end mystic += 1 end
			if e.role == "Guardian" then if guard >= 1 then continue end guard += 1 end
			table.insert(team, e)
		end
	end
	local order = { Guardian = 0, Breath = 1, Striker = 1, Mystic = 2 }
	local strongest = table.clone(team)
	table.sort(team, function(x, y) return if order[x.role] == order[y.role] then x.s > y.s else order[x.role] < order[y.role] end)
	local uids = {}; for i, e in team do uids[i] = e.uid end
	Roster.setTeam(player, uids)
	if not useGear then table.clear(data.gear) return end
	-- equip: best piece per slot, strongest dragon first
	local bySlot = {}
	for uid, item in data.gear do bySlot[item.slot] = bySlot[item.slot] or {}; table.insert(bySlot[item.slot], { uid = uid, item = item }) end
	local taken = {}
	for _, d in data.dragons do d.gear = {} end
	for _, e in strongest do
		for _, slot in GearS.slotsFor(e.d.rarity) do
			local best, bs = nil, 0
			for _, p in bySlot[slot] or {} do
				if not taken[p.uid] then local s = itemScore(p.item, e.d.rarity); if s > bs then best, bs = p.uid, s end end
			end
			if best then taken[best] = true; e.d.gear[slot] = best end
		end
	end
	-- fuse and salvage what nobody wears
	local groups = {}
	for uid, item in data.gear do if not taken[uid] then local k = item.slot .. RI[item.rarity]; groups[k] = groups[k] or {}; table.insert(groups[k], uid) end end
	for _, g in groups do
		if RI[data.gear[g[1]].rarity] >= 6 then continue end
		if RI[data.gear[g[1]].rarity] >= 3 then
			while #g >= 3 do GearS.fuse(player, { table.remove(g), table.remove(g), table.remove(g) }) end
		else
			for _, uid in g do GearS.salvage(player, uid) end
		end
	end
	local n = 0; for _ in data.gear do n += 1 end
	if n > 110 then for uid, item in data.gear do if not taken[uid] and RI[item.rarity] <= 5 then GearS.salvage(player, uid) end end end
	-- dragon levels first, lowest dragon first, then gear, then pets
	Roster.levelAll(player)
	for _, uid in data.team do
		local l = Roster.levelOf(data, uid)
		if l < Roster.levelCapOf(data, uid) then short += 0.25; behind = math.max(behind, data.level - l)
		elseif l < data.level then starCapped[data.worldsOpened] = (starCapped[data.worldsOpened] or 0) + 0.25 end
	end
	checksIn[data.worldsOpened] = (checksIn[data.worldsOpened] or 0) + 1
	checks += 1
	-- upgrade worn gear, cheapest first
	while true do
		local best, bc
		for uid in taken do
			local item = data.gear[uid]
			if item.level < Gear.MAX_LEVEL then
				local g, es = GearS.upgradeCost(data, item)
				if g <= data.gold and es <= (data.counters.gearEssence or 0) and (not bc or es < bc) then best, bc = uid, es end
			end
		end
		if not best then break end
		GearS.upgrade(player, best)
	end
	buyPets(player, data)
	-- the login gift, finished quests, the Secret Key and the daily Boss Rush
	if not useDaily then return end
	DailyS.claimLogin(player)
	for _, quest in data.daily.quests do if not quest.claimed then DailyS.claimQuest(player, quest.id) end end
	DailyS.claimAllDone(player)
	if data.weekly then
		for _, quest in data.weekly.quests do if not quest.claimed then DailyS.claimWeeklyQuest(player, quest.id) end end
		DailyS.claimWeeklyBonus(player)
	end
	for w = 1, data.worldsOpened do
		for _, kind in { "dragons", "gear" } do
			for _, tier in { "half", "full" } do
				if CodexS.claim(player, { world = w, kind = kind, tier = tier }) then codex += 1 end
			end
		end
	end
	-- SUMMON=1: use the free daily summon and spend all earned Gems at the Summon Altar
	if process.env.SUMMON then
		local r = world.invoke(player, "MonetizationRequest", "Summon", { bannerId = "Standard", count = 1, free = true })
		if r and r.ok then summons += 1 else lastSummonError = r and r.error or "no reply" end
		world.advance(1)
		while data.monetization and data.monetization.earnedGems >= 900 do
			r = world.invoke(player, "MonetizationRequest", "Summon", { bannerId = "Standard", count = 10 })
			if not (r and r.ok) then break end
			summons += 10
			world.advance(1)
		end
	end
	for id, n in data.counters.fragments or {} do if n >= Config.FRAGMENTS_TO_HATCH and Dragons.List[id] then Roster.hatchFragments(player, id) end end
	-- a lost Secret Boss gives its key back, so take the newest one the squad can beat: about
	-- nine waves past the boss's own wave (a squad at wave 50 wins about half the time)
	local boss = nil
	for w = data.worldsOpened, 1, -1 do
		local id = Bosses.forWorld(w, "Secret")
		if id and (data.bestWave or 1) >= Waves.secretCurve(id) + 9 then boss = id break end
	end
	if boss and (data.counters.secretKeys or 0) > 0 then
		secretTries += 1; world.send(player, "CombatEvent", "UseSecretKey", boss)
	elseif data.worldsOpened > 1 then
		world.send(player, "CombatEvent", "StartBossRush")
	end
end
local function describe(data)
	local t = {}
	for _, uid in data.team do
		local d = data.dragons[uid]; local gs = {}
		for slot, g in d.gear do local it = data.gear[g]; if it then table.insert(gs, it.rarity:sub(1, 1) .. it.level) end end
		table.insert(t, `{d.rarity:sub(1,3)}*{d.stars}t{d.tier}[{table.concat(gs, " ")}]`)
	end
	return table.concat(t, " ")
end
local env = process.env
if env.MERGE == "0" then for _, t in Config.MergeTiers do t.bonus = 1 end end
if env.SC then Waves.SECRET_CHANCE = tonumber(env.SC) end
local addF = Roster.addFragments
Roster.addFragments = function(pl, id, n) fragWins[id] = (fragWins[id] or 0) + 1; return addF(pl, id, n) end
local lastSeenAt, lastData = nil, nil :: any
for day = 1, days do
	dayNow = day
	local player = world.join("Sim")
	world.advance(1)
	world.send(player, "CombatEvent", "Ready")
	world.advance(1)
	if day == 1 and Roster.canChooseStarter(DataS.getData(player)) then Roster.chooseStarter(player, Dragons.StarterIds[(seed - 1) % #Dragons.StarterIds + 1]) world.advance(1) end
	world.send(player, "CombatEvent", "SetSpeed", 2)
	local data = DataS.getData(player)
	local session = 0
	while session < perDay * 3600 do
		manage(player)
		world.advance(2) -- the server ignores requests sent too quickly
		world.send(player, "CombatEvent", "StartWorldBoss")
		for _ = 1, 4 do world.advance(30, 0.1); Roster.update(player) end
		session += 120; played += 120
		table.clear(world.events)
		for w = 1, data.worldsOpened - 1 do if not marks[w] then marks[w] = day - 1 + session / (perDay * 3600)
			print(string.format("W%d day %.1f (%.1f h) lv %d  %s", w, marks[w], played / 3600, data.level, describe(data))) end end
		if data.worldsOpened == 8 and (data.wave > 50 or (data.counters.worldRewards or {})["8"]) and not marks[8] then marks[8] = day; print(string.format("W8 day %d lv %d %s", day, data.level, describe(data))) end
	end
	manage(player)
	lastData = data
	if day % 7 == 0 or day == days or day == 1 then print(string.format("  day %d: world %d wave %d lv %d gold %.2g ess %d  %s", day, data.world, data.wave, data.level, data.gold, data.counters.gearEssence or 0, describe(data))) end
	world.leave(player)
	world.advance(math.max(0, 24 - perDay) * 3600, 60)
	table.clear(world.events)
	if marks[8] then break end
end
for i = 1, math.min(3, #world.errors) do print("ERR " .. world.errors[i]) end

print(string.format("pets: %d eggs, first Leg %s Myth %s Sec %s, x%.2f", eggsBought, tostring(firstPet.Legendary), tostring(firstPet.Mythic), tostring(firstPet.Secret), petBuffs.Power * petBuffs.AttackSpeed))

print(string.format("dragon levels: short of Gold in %.0f%% of checks, most levels behind %d", 100 * short / checks, behind))
for w = 1, 8 do if starCapped[w] then print(string.format("world %d: %.0f%% of squad dragons held back by the star cap", w, 100 * starCapped[w] / checksIn[w])) end end
local rc = {} for _, r in WB.Ranks do table.insert(rc, r.name .. " " .. (rankCount[r.name] or 0)) end
print(string.format("world boss: %.1f fights and %.0f Gems a day, ranks: %s", fights / dayNow, gemsWB / dayNow, table.concat(rc, ", ")))
print(string.format("codex rewards claimed: %d", codex))
print(string.format("summons: %d (last refusal of the free one: %s)", summons, tostring(lastSummonError)))
local fw = {} for id, n in fragWins do table.insert(fw, id .. " " .. n) end
print(string.format("Secret Bosses: %d tries, won: %s", secretTries, table.concat(fw, ", ")))
-- merging: the day of the first of each kind, and the copies at the end by rarity
local fm = {} for key, day in firstMerge do table.insert(fm, `{key} day {day}`) end
table.sort(fm)
print("first merges: " .. table.concat(fm, ", "))
do
	for _, rarity in Dragons.RarityOrder do
		local counts = {}
		for _, d in lastData.dragons do if d.rarity == rarity then table.insert(counts, d.copies) end end
		table.sort(counts, function(x, y) return x > y end)
		print(string.format("copies %s: %s", rarity, table.concat(counts, " ")))
	end
end
