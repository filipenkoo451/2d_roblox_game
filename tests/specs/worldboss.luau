--!strict
-- The server world boss: one fight per visit, ranked by damage, paid once.

local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors
local ask = Player.ask

local HERE = 0 -- the test clock starts on a visit's first second

-- A player with a squad of `level`, somewhere past wave 15.
local function fighter(startAt: number?, level: number?): (any, any, any, any)
	local world, m = Player.server(nil, nil, startAt or HERE)
	local player = world.join("Fighter")
	world.advance(1)
	local data = m.Data.getData(player)
	data.wave = 20
	data.bestByWorld = { ["1"] = 20 }
	data.bestWave = 20
	data.level = level or 20
	world.send(player, "CombatEvent", "Ready")
	world.advance(1)
	ask(world, player, "ChooseStarter", { dragonId = "Ember" })
	m.Roster.grantDragons(player, { "Goldenroot", "Frostnip", "Sproutwing" }, "Test")
	for _, dragon in data.dragons do
		dragon.level = level or 20
	end
	world.advance(2)
	return world, m, player, data
end

local function fight(world: any, player: any): any
	world.send(player, "CombatEvent", "StartWorldBoss")
	assert(world.advanceUntil(function()
		return #world.eventsOf("WorldBossEnd", player) > 0
	end, 90), "the fight never ended")
	return world.eventsOf("WorldBossEnd", player)[1].data
end

local function size(list: any): number
	local n = 0
	for _ in list do
		n += 1
	end
	return n
end

return function()
	test("a world boss fight pays its rank once and gives one try per visit", function()
		local world, _, player, data = fighter()
		local gear = size(data.gear)
		local result = fight(world, player)
		assert(result.rank and result.damage > 0, "no rank for a real fight")
		equal(size(data.gear), gear + 1, "gear after the fight")
		for _ = 1, 3 do
			world.send(player, "CombatEvent", "StartWorldBoss")
			world.advance(1)
		end
		equal(#world.eventsOf("WorldBossEnd", player), 1, "fights paid")
		equal(world.eventsOf("WorldBossRefused", player)[1].data.error, "AlreadyFought", "the refusal")
		local waves = #world.eventsOf("WaveStart", player)
		world.advance(60)
		assert(#world.eventsOf("WaveStart", player) > waves, "the normal waves carry on")
		noErrors(world)
	end)

	test("two fights a day pay the full reward, later ones only a small piece", function()
		local world, m, player, data = fighter()
		local config = world.module("ReplicatedStorage", "Shared", "Config", "WorldBoss")
		local function again(n: number): any
			data.counters.wbWindow = nil -- as if the next visit began
			world.send(player, "CombatEvent", "StartWorldBoss")
			assert(world.advanceUntil(function()
				return #world.eventsOf("WorldBossEnd", player) >= n
			end, 90), "the fight never ended")
			return world.eventsOf("WorldBossEnd", player)[n].data
		end
		for n = 1, config.FULL_REWARDS_PER_DAY do
			local gems = player:GetAttribute("Gems")
			local result = again(n)
			assert(result.full and result.rewards.gems > 0, `fight {n} should pay in full`)
			equal(player:GetAttribute("Gems") - gems, result.rewards.gems, `gems for fight {n}`)
			equal(result.rewardsLeft, config.FULL_REWARDS_PER_DAY - n, "full rewards left")
		end
		local gems, eggs = player:GetAttribute("Gems"), size(data.eggs)
		local late = again(config.FULL_REWARDS_PER_DAY + 1)
		equal(late.full, false, "a later fight pays in full")
		equal(late.rewards.gear, config.LATE_REWARD.gear, "its gear")
		equal(player:GetAttribute("Gems"), gems, "gems after it")
		equal(size(data.eggs), eggs, "eggs after it")
		data.counters.wbDay = "2027-01-14" -- the day before the test clock's
		assert(again(config.FULL_REWARDS_PER_DAY + 2).full, "the next day pays in full again")
		noErrors(world)
	end)

	test("tapping fight twice starts one fight", function()
		local world, _, player = fighter()
		world.send(player, "CombatEvent", "StartWorldBoss")
		world.send(player, "CombatEvent", "StartWorldBoss")
		world.advance(90)
		equal(#world.eventsOf("WorldBossEnd", player), 1, "fights ended")
		noErrors(world)
	end)

	test("leaving in the middle of the fight never gives a second try", function()
		local world, m, player = fighter()
		world.send(player, "CombatEvent", "StartWorldBoss")
		world.advance(3)
		world.leave(player)
		world.advance(10)
		local again = Player.join(world, "Fighter")
		assert(m.Data.getData(again), "the save didn't load")
		world.send(again, "CombatEvent", "StartWorldBoss")
		world.advance(1)
		local refused = world.eventsOf("WorldBossRefused", again)
		equal(#refused, 1, "refusals")
		equal(refused[1].data.error, "AlreadyFought", "the refusal")
		noErrors(world)
	end)

	test("the world boss can't be fought between visits", function()
		local world, _, player = fighter(HERE + 50 * 60)
		world.send(player, "CombatEvent", "StartWorldBoss")
		world.advance(1)
		equal(world.eventsOf("WorldBossRefused", player)[1].data.error, "NotHere", "the refusal")
		noErrors(world)
	end)

	test("full bags don't block the fight: rewards with nothing spare come as Essence and Gold", function()
		local world, m, player, data = fighter()
		while size(data.gear) < 150 do
			assert(m.Gear.give(player, "Common", "Test", nil, 1), "couldn't fill the gear bag")
		end
		local Roster = world.module("ServerScriptService", "Server", "Dragons", "Roster")
		while size(data.eggs) < Roster.MAX_STORED_EGGS do
			assert(Roster.giveEgg(player, "Common", 1, "Test"), "couldn't fill the egg bag")
		end
		local essence = data.counters.gearEssence or 0
		local result = fight(world, player)
		equal(#world.eventsOf("WorldBossRefused", player), 0, "refusals")
		local rewards = result.rewards
		assert(rewards.gearEssence and rewards.gear == nil, "the reward gear became Essence")
		equal(data.counters.gearEssence, essence + rewards.gearEssence, "Essence paid")
		equal(size(data.gear), 150, "the gear bag")
		if rewards.eggGold then
			assert(rewards.egg == nil and rewards.eggGold > 0, "the reward egg became Gold")
		end
		equal(size(data.eggs), Roster.MAX_STORED_EGGS, "the egg bag")
		noErrors(world)
	end)
	test("a squad at the pace of its waves lasts long enough for more than Bronze", function()
		local world, _, player = fighter(nil, 25)
		local began = world.now
		local result = fight(world, player)
		assert(world.now - began > 25, `the squad fell after {world.now - began} seconds`)
		assert(result.rank ~= "Bronze", `only {result.rank} for {result.share}`)
		noErrors(world)
	end)
	test("between visits the boss that comes next is shown, not the one that left (BUG-065)", function()
		local WorldBoss = nil :: any
		local function shown(startAt: number): any
			local world, m = Player.server(nil, nil, startAt)
			WorldBoss = world.module("ReplicatedStorage", "Shared", "Config", "WorldBoss")
			local player = world.join("Watcher")
			world.advance(2)
			local Service = world.module("ServerScriptService", "Server", "WorldBoss", "WorldBossService")
			local snap = Service.snapshot(m.Data.getData(player))
			noErrors(world)
			return snap
		end
		local during = shown(HERE + 60)
		local gap = shown(HERE + WorldBoss.LASTS + 60)
		local next = shown(HERE + WorldBoss.EVERY + 60)
		equal(during.here, true, "the boss is here at first")
		equal(gap.here, false, "then it has left")
		equal(gap.bossId, next.bossId, "between visits: the boss that comes next")
		assert(gap.bossId ~= during.bossId, "the boss that just left is not shown as coming")
		equal(next.here, true, "and it comes")
	end)
end