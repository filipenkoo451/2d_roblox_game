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
end
