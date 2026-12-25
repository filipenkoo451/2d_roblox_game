--!strict
-- What a cheater can try: every request the server knows, sent with faked values, in floods
-- and twice at once. Nothing may be given, no save may hold a broken number, and the server
-- may not throw. New actions are picked up from the source, so they are attacked too.

local fs = require("@lune/fs")
local FakeRoblox = require("../lib/FakeRoblox")
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors
local ask = Player.ask

local FIELDS = {
	"petId", "dragonId", "questId", "world", "music", "effects", "track", "level", "itemId", "flavor", "board", "kind", "tier",
	"outUid", "inUid", "eggUid", "team", "dragonUid", "gearUid", "gearUids", "bannerId", "count", "free", "with", "key",
}

local BAD: { { name: string, value: any } } = {
	{ name = "NaN", value = 0 / 0 },
	{ name = "infinity", value = math.huge },
	{ name = "minus infinity", value = -math.huge },
	{ name = "-1", value = -1 },
	{ name = "0", value = 0 },
	{ name = "half", value = 1.5 },
	{ name = "huge", value = 1e308 },
	{ name = "true", value = true },
	{ name = "empty text", value = "" },
	{ name = "text", value = "__index" },
	{ name = "long text", value = string.rep("x", 100000) },
	{ name = "empty table", value = {} },
	{ name = "table of NaN", value = { 0 / 0, 0 / 0, 0 / 0 } },
	{ name = "nested table", value = { { {} }, { {} }, { {} } } },
	{ name = "table with a hole", value = { "a", nil, "c" } },
	{ name = "keyed table", value = { id = "t1", [2] = 1 } },
}

local function actionsIn(path: string, pattern: string): { string }
	local found = {}
	for name in fs.readFile(path):gmatch(pattern) do
		table.insert(found, name)
	end
	return found
end

-- Everything worth stealing, as numbers.
local function wealth(player, data): { [string]: number }
	local function size(t: any): number
		local n = 0
		for _ in t or {} do
			n += 1
		end
		return n
	end
	local pets, stars, levels = 0, 0, 0
	for _, pet in data.pets or {} do
		pets += pet.count + (if pet.golden then 100 else 0)
	end
	for _, dragon in data.dragons do
		stars += dragon.stars or 0
		levels += dragon.level or 1
	end
	local season = (data.seasons or {}).Season1 or {}
	local wallet = data.monetization or {}
	return {
		gold = data.gold, level = data.level, bestWave = data.bestWave, worldsOpened = data.worldsOpened or 1,
		dragons = size(data.dragons), eggs = size(data.eggs), gear = size(data.gear), pets = pets, stars = stars, dragonLevels = levels,
		essence = data.counters.gearEssence or 0, secretKeys = data.counters.secretKeys or 0,
		earnedGems = wallet.earnedGems or 0, boughtGems = wallet.boughtGems or 0, starDust = wallet.starDust or 0,
		canes = season.canes or 0, seasonProgress = season.earned or 0,
	}
end

local function noGain(before, after, what: string)
	for key, value in after do
		if value > before[key] then
			error(`{what} gave {key}: {before[key]} -> {value}`, 2)
		end
	end
end

-- DataStores refuse NaN, and an endless number in a save never goes away again.
local function cleanSave(value: any, path: string)
	if type(value) == "table" then
		for key, inner in value do
			cleanSave(inner, `{path}.{key}`)
		end
	elseif type(value) == "number" and (value ~= value or math.abs(value) == math.huge) then
		error(`the save holds {value} at {path}`, 0)
	elseif type(value) == "string" and #value > 1000 then
		error(`the save holds a {#value} letter text at {path}`, 0)
	end
end

-- A player with something to lose, standing still so the fight gives nothing.
local function victim(): (any, any, any)
	local world, s = Player.server()
	local player = Player.join(world, "Cheater")
	local data = s.Data.getData(player)
	data.gold, data.level, data.worldsOpened, data.bestWave = 1e9, 40, 3, 150
	s.Roster.giveEgg(player, "Rare", 1, "Test")
	ask(world, player, "ClaimLogin") -- today's real gifts are out of the way
	ask(world, player, "ClaimAllSeason")
	world.advance(0.2)
	world.send(player, "CombatEvent", "SetPaused", true)
	world.advance(1)
	return world, player, data
end

return function()
	local collection = actionsIn("src/server/Main.server.luau", "\n\t(%u%w+) = function%(player")
	local shop = actionsIn("src/server/Monetization/MonetizationService.luau", "\nfunction actions%.(%w+)")

	test("the cheat tests know every action", function()
		assert(#collection >= 30 and table.find(collection, "ClaimSeason"), `only {#collection} collection actions found`)
		assert(#shop >= 7 and table.find(shop, "Summon"), `only {#shop} shop actions found`)
	end)

	for _, group in {
		{ remote = "CollectionRequest", actions = collection, gap = 0.21 },
		{ remote = "MonetizationRequest", actions = shop, gap = 0.6 },
	} do
		test(`faked values in every {group.remote} give nothing`, function()
			local world, player, data = victim()
			for _, action in group.actions do
				if action == "BuyPetEgg" or action == "LevelAll" then
					continue -- fair trades for Gold that take no values
				end
				for _, bad in BAD do
					local payload: any = {}
					for _, field in FIELDS do
						payload[field] = bad.value
					end
					local before = wealth(player, data)
					for _, sent in { payload, bad.value } do
						world.advance(group.gap)
						local reply = world.invoke(player, group.remote, action, sent)
						assert(type(reply) == "table", `{action} with {bad.name}: no answer`)
						assert(reply.error ~= "ServerError", `{action} with {bad.name}: the server broke`)
						assert(reply.error ~= "TooFast", `{action} with {bad.name}: the test is too fast to mean anything`)
					end
					noGain(before, wealth(player, data), `{action} with {bad.name}`)
				end
			end
			cleanSave(data, "data")
			noErrors(world)
		end)
	end

	test("nonsense in place of an action is refused", function()
		local world, player = victim()
		for _, remote in { "CollectionRequest", "MonetizationRequest" } do
			for _, bad in BAD do
				world.advance(0.6)
				equal(world.invoke(player, remote, bad.value, bad.value).ok, false, `{remote} with {bad.name}`)
			end
		end
		noErrors(world)
	end)

	test("faked values and floods of fight messages change nothing", function()
		local world, player, data = victim()
		local before = wealth(player, data)
		for _, kind in { "Ready", "SetSpeed", "RetryNow", "SetAuto", "StartBossRush", "UseSecretKey", "StartWorldBoss", "Ultimate", "Nonsense" } do
			for _, bad in BAD do
				world.advance(0.15)
				world.send(player, "CombatEvent", kind, bad.value)
			end
		end
		for _ = 1, 2000 do
			world.send(player, "CombatEvent", "Ultimate", 1)
			world.send(player, "CombatEvent", "SetSpeed", 3)
			world.send(player, "CombatEvent", "UseSecretKey", "x")
		end
		for _, bad in BAD do
			world.advance(0.15)
			world.send(player, "CombatEvent", bad.value, bad.value)
		end
		world.advance(1)
		noGain(before, wealth(player, data), "the flood")
		cleanSave(data, "data")
		noErrors(world)
	end)

	test("3x speed has to be earned or bought, whatever the client says", function()
		local world, player, data = victim()
		data.worldsOpened = 1
		for _ = 1, 20 do
			world.advance(0.15)
			world.send(player, "CombatEvent", "SetSpeed", 3)
		end
		assert(data.settings.speed ~= 3, "3x speed for a new player without the pass")
	end)

	test("Boss Rush: hammering start costs one ticket and starts one rush", function()
		local world, player, data = victim()
		world.send(player, "CombatEvent", "SetPaused", false)
		for _ = 1, 30 do
			world.advance(0.11)
			world.send(player, "CombatEvent", "StartBossRush")
		end
		assert((data.counters.rushUsed or 0) <= 1, `{data.counters.rushUsed} tickets used`)
		noErrors(world)
	end)

	test("claims sent many times in the same moment pay once", function()
		local world, s = Player.server()
		local player = Player.join(world, "Doubler")
		local data = s.Data.getData(player)
		world.send(player, "CombatEvent", "SetPaused", true)
		world.advance(1)
		for _, quest in data.daily.quests do
			quest.progress = quest.goal
		end
		for _, quest in data.weekly.quests do
			quest.progress = quest.goal
		end
		local calls: { { action: string, payload: any } } = { { action = "ClaimLogin", payload = nil } }
		for _, quest in data.daily.quests do
			table.insert(calls, { action = "ClaimQuest", payload = { questId = quest.id } })
		end
		for _, quest in data.weekly.quests do
			table.insert(calls, { action = "ClaimWeeklyQuest", payload = { questId = quest.id } })
		end
		table.insert(calls, { action = "ClaimDailyBonus", payload = nil })
		table.insert(calls, { action = "ClaimWeeklyBonus", payload = nil })
		for _, call in calls do
			local paid = 0
			for _, gap in { 0.21, 0, 0, 0, 0.21, 0.21 } do
				world.advance(gap)
				if world.invoke(player, "CollectionRequest", call.action, call.payload).ok then
					paid += 1
				end
			end
			equal(paid, 1, `times {call.action} paid`)
		end
		noErrors(world)
	end)

	test("season rewards can't be claimed early, twice, or without the pass", function()
		local world, s = Player.server()
		local Season = world.module("ReplicatedStorage", "Shared", "Config", "Season")
		local player = Player.join(world, "Doubler")
		local data = s.Data.getData(player)
		world.send(player, "CombatEvent", "SetPaused", true)
		world.advance(1)
		ask(world, player, "GetState")
		local record = data.seasons.Season1
		record.earned = Season.CANES_PER_LEVEL * 3
		local reached = Season.levelFor(record.earned)
		for level = 1, Season.LEVELS do
			local first = ask(world, player, "ClaimSeason", { track = "free", level = level })
			equal(first.ok, level <= reached, `level {level}`)
			equal(ask(world, player, "ClaimSeason", { track = "free", level = level }).ok, false, `level {level} again`)
			equal(ask(world, player, "ClaimSeason", { track = "pass", level = level }).ok, false, `level {level} without the pass`)
		end
		equal(ask(world, player, "ClaimAllSeason").ok, false, "claim all after everything was claimed")
		noErrors(world)
	end)

	test("fusing needs three different pieces you own, wherever the list is broken", function()
		local world, s = Player.server()
		local player, other = Player.join(world, "Fuser"), Player.join(world, "Victim")
		local data = s.Data.getData(player)
		local a, b, c = s.Gear.give(player, "Common", "Test", "Helm"), s.Gear.give(player, "Common", "Test", "Helm"), s.Gear.give(player, "Common", "Test", "Helm")
		local foreign = s.Gear.give(other, "Common", "Test", "Helm")
		assert(a and b and c and foreign, "no gear given")
		world.send(player, "CombatEvent", "SetPaused", true)
		world.advance(1)
		local before = wealth(player, data)
		local lists: { any } = {
			{ a, nil, c }, { nil, b, c }, { nil, nil, c }, { a, b }, { a, b, nil, c }, { a, b, c, a },
			{ a, a, a }, { a, b, a }, { a, b, foreign }, { a, b, false }, { a, b, { c } },
			{ [1] = a, [3] = c }, { [2] = b, [3] = c }, { [0] = a, [1] = b, [2] = c }, { ["1"] = a, ["2"] = b, ["3"] = c },
		}
		for i, list in lists do
			world.advance(0.21)
			equal(ask(world, player, "FuseGear", { gearUids = list }).ok, false, `list {i}`)
			local after = wealth(player, data)
			equal(after.gear, before.gear, `pieces after list {i}`)
			noGain(before, after, `list {i}`)
		end
		world.advance(0.21)
		equal(ask(world, player, "FuseGear", { gearUids = { a, b, c } }).ok, true, "an honest fuse")
		equal(wealth(player, data).gear, before.gear - 2, "three pieces became one")
		world.advance(0.21)
		equal(ask(world, player, "FuseGear", { gearUids = { a, b, c } }).ok, false, "the same three again")
		noErrors(world)
	end)

	test("a squad list with holes, doubles or strangers never makes a broken squad", function()
		local world, player, data = victim()
		local own = data.team[1]
		for i, list in { { nil, own }, { own, nil, own }, { own, own, own, own }, { own, "nobody" }, { [4] = own }, { [99] = own } } :: { any } do
			world.advance(0.21)
			ask(world, player, "SetTeam", { team = list })
			local seen, n = {}, 0
			for slot, uid in data.team do
				assert(type(slot) == "number" and slot >= 1 and slot <= 4, `list {i}: slot {slot}`)
				assert(data.dragons[uid] and not seen[uid], `list {i}: {uid} is not one of your dragons, or twice`)
				seen[uid] = true
				n += 1
			end
			equal(n, #data.team, `list {i}: a hole in the squad`)
			assert(n > 0, `list {i}: an empty squad`)
		end
		noErrors(world)
	end)

	test("asking for a leaderboard over and over reads the store once, also while it is down", function()
		for _, down in { false, true } do
			local cloud = FakeRoblox.newCloud()
			local world = Player.server(cloud)
			local players = {}
			for i = 1, 5 do
				players[i] = Player.join(world, `Spammer{i}`)
				world.send(players[i], "CombatEvent", "SetPaused", true)
			end
			world.advance(70) -- the first scores are written
			cloud.failing = down
			local before = cloud.orderedCalls
			for _ = 1, 100 do
				world.advance(0.21)
				for _, player in players do
					world.invoke(player, "CollectionRequest", "GetLeaderboard", { board = "Wave2" })
				end
			end
			local reads = cloud.orderedCalls - before
			assert(reads <= 1, `{reads} store calls for 500 requests, store down: {down}`)
			noErrors(world)
		end
	end)

	-- Leaves at the worst moment of a Secret Key fight and joins another server. Whatever the
	-- moment, the player ends with the key or with the boss's reward, never with both.
	local function leaveKeyFight(what: string, level: number?, leaveNow: (any, any, any) -> boolean): (boolean, number)
		local cloud = FakeRoblox.newCloud()
		local world, s = Player.server(cloud, "A")
		local player = Player.join(world, "Leaver")
		local data = s.Data.getData(player)
		world.send(player, "CombatEvent", "SetAuto", false)
		if level then
			data.level = level
			for _, dragon in data.dragons do
				dragon.level = level
			end
		end
		world.advance(60) -- the ultimates fill up
		data.counters.secretKeys = 1
		world.send(player, "CombatEvent", "UseSecretKey", "Goldenroot")
		local function beaten(): boolean
			for _, event in world.eventsOf("EnemyDied", player) do
				for _, drop in event.data.drops do
					if drop.kind == "fragments" then
						return true
					end
				end
			end
			return false
		end
		local left = false
		for _ = 1, 1200 do
			if leaveNow(world, player, beaten) then
				left = true
				break
			end
			world.advance(0.05)
		end
		assert(left, `{what}: the moment never came`)
		local won = beaten()
		world.leave(player)
		world.advance(10)
		local keys = 0
		for _, job in { "B", "C" } do -- twice: the key may not come back again
			local later, s2 = Player.server(cloud, job)
			local again = Player.join(later, "Leaver")
			later.advance(3)
			keys = s2.Data.getData(again).counters.secretKeys or 0
			equal(keys, if won then 0 else 1, `{what}: keys on server {job}`)
			later.leave(again)
			later.advance(10)
			noErrors(later)
		end
		noErrors(world)
		return won, keys
	end

	test("Secret Key: leaving at the start or in the middle gives the key back once", function()
		equal(leaveKeyFight("at once", nil, function()
			return true
		end), false, "won")
		local waited = 0
		equal(leaveKeyFight("in the middle", nil, function()
			waited += 1
			return waited > 60
		end), false, "won")
	end)

	test("Secret Key: leaving right as the boss dies never gives reward and key", function()
		equal(leaveKeyFight("boss just died", 200, function(_, _, beaten)
			return beaten()
		end), true, "won")
	end)

	test("Secret Key: an ultimate that kills the boss, then pause and leave, gives no key back", function()
		-- The ultimate is held back until the boss is nearly down, so its hit is the last one.
		equal(leaveKeyFight("ultimate, pause, leave", 50, function(world, player, beaten)
			local waves, hits = world.eventsOf("WaveStart", player), world.eventsOf("Hit", player)
			local last = hits[#hits].data
			local nearlyDown = waves[#waves].data.mode == "secret" and last.hp > 0 and last.hp / last.maxHp < 0.15
			if nearlyDown and not beaten() then
				for i = 1, 4 do
					world.send(player, "CombatEvent", "Ultimate", i)
				end
				if beaten() then
					world.send(player, "CombatEvent", "SetPaused", true)
					return true
				end
			end
			return false
		end), true, "won")
	end)
end
