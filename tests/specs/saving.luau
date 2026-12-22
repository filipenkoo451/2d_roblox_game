--!strict
-- Saves, session locks and offline gold, with two fake servers sharing one fake cloud.

local FakeRoblox = require("../lib/FakeRoblox")
local Suite = require("../lib/Suite")
local test, knownBug, equal, noErrors = Suite.test, Suite.knownBug, Suite.equal, Suite.noErrors

local HOUR = 3600

local function play(world, name: string): any
	local player = world.join(name)
	world.send(player, "CombatEvent", "Ready")
	return player
end

local function playing(world, player, limit: number): boolean
	return world.advanceUntil(function()
		return player:GetAttribute("Level") ~= nil
	end, limit)
end

-- Plays for a while on one server and leaves cleanly. Returns the gold at the end.
local function firstSession(cloud, seconds: number): (number, number)
	local world = FakeRoblox.start(1, { cloud = cloud, jobId = "A" })
	local player = play(world, "Tester")
	world.advance(seconds)
	local gold = player:GetAttribute("Gold")
	world.leave(player)
	world.advance(5)
	noErrors(world)
	return gold, world.now
end

return function()
	test("progress survives leaving and rejoining another server", function()
		local cloud = FakeRoblox.newCloud()
		local gold, now = firstSession(cloud, 120)
		assert(gold > 0, "earned nothing")
		local world = FakeRoblox.start(2, { cloud = cloud, jobId = "B", startAt = now })
		local player = play(world, "Tester")
		assert(playing(world, player, 5), "the second server did not let the player in within 5 seconds")
		equal(player:GetAttribute("Gold"), gold, "gold after rejoining")
	end)

	test("a shutdown saves everyone and frees their saves", function()
		local cloud = FakeRoblox.newCloud()
		local world = FakeRoblox.start(1, { cloud = cloud, jobId = "A" })
		local list = {}
		for i = 1, 8 do
			list[i] = play(world, `Player{i}`)
		end
		world.advance(90)
		world.shutdown()
		for _, player in list do
			local save = world.saved(player)
			assert(save and save.data.gold > 0, `{player.Name} was not saved`)
			equal(save.lock, nil, `{player.Name}'s lock after shutdown`)
		end
	end)

	test("two servers never play the same save at once", function()
		local cloud = FakeRoblox.newCloud()
		local first = FakeRoblox.start(1, { cloud = cloud, jobId = "A" })
		local here = play(first, "Tester")
		first.advance(65)
		local second = FakeRoblox.start(2, { cloud = cloud, jobId = "B", startAt = 65 })
		local there = play(second, "Tester")
		assert(not playing(second, there, 20), "the second server started while the first was still playing")
		equal(first.saved(here).lock.jobId, "A", "who holds the save")
	end)

	test("offline gold is paid once, and only up to the cap", function()
		local cloud = FakeRoblox.newCloud()
		local gold, now = firstSession(cloud, 120)
		local function rejoin(jobId: string, startAt: number): number
			local world = FakeRoblox.start(2, { cloud = cloud, jobId = jobId, startAt = startAt })
			local player = play(world, "Tester")
			assert(playing(world, player, 5), "could not rejoin")
			local paid = player:GetAttribute("Gold")
			world.leave(player)
			world.advance(5)
			return paid
		end
		local atCap = rejoin("B", now + 8 * HOUR) - gold
		assert(atCap > 0, "8 hours away paid nothing")
		equal(rejoin("C", now + 8 * HOUR + 30) - gold - atCap, 0, "gold from rejoining straight away")
		local week = rejoin("D", now + 200 * HOUR) - gold - atCap
		assert(week <= atCap * 1.01, `a week away paid {week}, more than the 8-hour cap of {atCap}`)
	end)

	test("a player who leaves while loading can join again right away", function()
		local cloud = FakeRoblox.newCloud()
		local world = FakeRoblox.start(1, { cloud = cloud, jobId = "A" })
		local player = play(world, "Tester")
		world.advance(0.1)
		world.leave(player)
		world.advance(10)
		local second = FakeRoblox.start(2, { cloud = cloud, jobId = "B", startAt = 10 })
		local again = play(second, "Tester")
		assert(playing(second, again, 60), `locked out: "{again.kicked}"`)
	end)

	test("a failed save on leaving is retried", function()
		local cloud = FakeRoblox.newCloud()
		local world = FakeRoblox.start(1, { cloud = cloud, jobId = "A" })
		local player = play(world, "Tester")
		world.advance(90)
		local gold = player:GetAttribute("Gold")
		cloud.failing = true
		world.leave(player)
		world.advance(3)
		cloud.failing = false
		world.advance(30)
		equal(world.saved(player).data.gold, gold, "gold saved after a 3-second outage")
	end)

	test("a crashed server doesn't lock its players out for long", function()
		local cloud = FakeRoblox.newCloud()
		local world = FakeRoblox.start(1, { cloud = cloud, jobId = "A" })
		play(world, "Tester")
		world.advance(90) -- and then the server is gone, without saving
		local second = FakeRoblox.start(2, { cloud = cloud, jobId = "B", startAt = 90 + 6 * 60 })
		local again = play(second, "Tester")
		assert(playing(second, again, 60), `still locked out 6 minutes later: "{again.kicked}"`)
	end)

	test("a live server without DataStores never pretends that a save worked", function()
		local world = FakeRoblox.start(1, { noDataStores = true })
		local player = play(world, "Tester")
		world.advance(5)
		local DataService = world.module("ServerScriptService", "Server", "Data", "DataService")
		assert(player.kicked or not DataService.saveNow(player), "saveNow said the save worked, so a purchase would be lost")
	end)

	test("gold another system adds or spends isn't overwritten by combat", function()
		local world = FakeRoblox.start(1)
		local player = play(world, "Tester")
		world.advance(10)
		local DataService = world.module("ServerScriptService", "Server", "Data", "DataService")
		DataService.getData(player).gold += 1_000_000
		world.advance(60)
		assert(DataService.getData(player).gold >= 1_000_000, "the 1,000,000 gold is gone")
	end)

	test("being away never earns more than playing", function()
		local world = FakeRoblox.start(1)
		local player = play(world, "Tester")
		local Config = world.module("ReplicatedStorage", "Shared", "CombatConfig")
		world.advance(3 * HOUR)
		local before = player:GetAttribute("Gold")
		world.advance(HOUR)
		local online = player:GetAttribute("Gold") - before
		local offline = Config.offlineGoldPerSecond(player:GetAttribute("BestWave")) * HOUR
		assert(offline <= online, string.format("an hour away pays %d gold, an hour of play %d", offline, online))
	end)

	test("a load that fails never replaces a good save", function()
		local cloud = FakeRoblox.newCloud()
		local gold, now = firstSession(cloud, 120)
		cloud.failing = true
		local world = FakeRoblox.start(2, { cloud = cloud, jobId = "B", startAt = now })
		local player = play(world, "Tester")
		assert(not playing(world, player, 60), "the player was let in without their save")
		assert(player.kicked, "the player was left waiting with no message")
		cloud.failing = false
		world.advance(120)
		equal(world.saved(player).data.gold, gold, "the save after a failed load")
	end)

	test("junk in a save can't break it", function()
		local cloud = FakeRoblox.newCloud()
		local world = FakeRoblox.start(1, { cloud = cloud, jobId = "A" })
		local player = play(world, "Tester")
		world.advance(5)
		local DataService = world.module("ServerScriptService", "Server", "Data", "DataService")
		local data = DataService.getData(player)
		data.counters.nan, data.counters.huge, data.counters.fn = 0 / 0, math.huge, print
		world.leave(player)
		world.advance(5)
		local saved = world.saved(player).data
		equal(saved.counters.nan, 0, "NaN")
		equal(saved.counters.huge, 0, "infinity")
		assert(saved.gold >= 0 and saved.lastSeen > 0, "the rest of the save is missing")
	end)

	test("leaving at the moment of an autosave still frees the save", function()
		for offset = 0, 20 do
			local cloud = FakeRoblox.newCloud()
			local world = FakeRoblox.start(1, { cloud = cloud, jobId = "A" })
			local player = play(world, "Tester")
			world.advance(59.8 + offset * 0.02)
			world.leave(player)
			world.advance(10)
			local lock = world.saved(player).lock
			assert(lock == nil, string.format("left at %.2f s, and the save is still locked", 59.8 + offset * 0.02))
		end
	end)

	test("a server that lost a save stops playing it", function()
		local cloud = FakeRoblox.newCloud()
		local first = FakeRoblox.start(1, { cloud = cloud, jobId = "A" })
		local here = play(first, "Tester")
		first.advance(90)
		first.saved(here).lock = { jobId = "B", time = 1_800_000_000 } -- another server took over after a long outage
		first.advance(120)
		assert(here.kicked, "the player keeps playing, and nothing they do is saved")
	end)
	test("the player hears when saving fails twice, plays on, and hears when it works again", function()
		local cloud = FakeRoblox.newCloud()
		local world = FakeRoblox.start(1, { cloud = cloud, jobId = "A" })
		local player = play(world, "Tester")
		world.advance(70)
		cloud.failing = true
		world.advance(60)
		assert(not player:GetAttribute("SaveFailing"), "one failed save is no reason to worry the player")
		world.advance(60)
		equal(player:GetAttribute("SaveFailing"), true, "after two failed saves")
		equal(player.kicked, false, "kicked during the outage")
		local gold = player:GetAttribute("Gold")
		cloud.failing = false
		world.advance(65)
		equal(player:GetAttribute("SaveFailing"), false, "after saving works again")
		assert(world.saved(player).data.gold >= gold, "the gold earned during the outage was not saved")
	end)

	test("a player who can't be let in reads the real reason", function()
		local cloud = FakeRoblox.newCloud()
		cloud.failing = true
		local world = FakeRoblox.start(1, { cloud = cloud, jobId = "A" })
		local player = play(world, "Tester")
		world.advance(60)
		assert(string.find(tostring(player.kicked), "saving isn't working"), `during an outage: "{player.kicked}"`)
		cloud.failing = false
		play(world, "Other")
		world.advance(5)
		local second = FakeRoblox.start(2, { cloud = cloud, jobId = "B", startAt = 65 })
		local there = play(second, "Other")
		second.advance(60)
		assert(string.find(tostring(there.kicked), "another server"), `while playing elsewhere: "{there.kicked}"`)
	end)

	test("a shutdown gets everyone's save through a short outage or a slow store", function()
		for _, case in { { outage = 0, latency = 3 }, { outage = 2, latency = 0.2 }, { outage = 5, latency = 0.2 }, { outage = 4, latency = 2 } } do
			local cloud = FakeRoblox.newCloud()
			local world = FakeRoblox.start(1, { cloud = cloud, jobId = "A" })
			local list, gold = {}, {}
			for i = 1, 8 do
				list[i] = play(world, `Player{i}`)
			end
			-- Just before an autosave, so it is on its way while the server closes.
			world.advance(58)
			cloud.latency = case.latency
			world.advance(2.1)
			for i, player in list do
				gold[i] = player:GetAttribute("Gold")
			end
			cloud.failing = case.outage > 0
			local ended = world.now + case.outage
			local real = cloud.failing
			setmetatable(cloud, {
				__index = function(_, key)
					return if key == "failing" then real and world.now < ended else nil
				end,
			})
			cloud.failing = nil :: any
			world.shutdown()
			for i, player in list do
				local save = world.saved(player)
				local label = `{player.Name}, outage {case.outage} s, store {case.latency} s`
				assert(save, `{label}: not saved`)
				assert(save.data.gold >= gold[i], `{label}: saved {save.data.gold} of {gold[i]} gold`)
				equal(save.lock, nil, `{label}: lock`)
			end
		end
	end)

	test("a shutdown in a long outage keeps the last good save, and the player gets in later", function()
		local cloud = FakeRoblox.newCloud()
		local world = FakeRoblox.start(1, { cloud = cloud, jobId = "A" })
		local player = play(world, "Tester")
		world.advance(125)
		local before = world.saved(player).data.gold
		assert(before > 0, "nothing saved yet")
		cloud.failing = true
		world.shutdown()
		cloud.failing = false
		equal(world.saved(player).data.gold, before, "the last good save")
		local second = FakeRoblox.start(2, { cloud = cloud, jobId = "B", startAt = world.now + 6 * 60 })
		local again = play(second, "Tester")
		assert(playing(second, again, 10), `not let in: "{again.kicked}"`)
		assert(again:GetAttribute("Gold") >= before, "gold after coming back")
	end)

	test("a late save from the old server never overwrites the new one", function()
		local cloud = FakeRoblox.newCloud()
		local first = FakeRoblox.start(1, { cloud = cloud, jobId = "A" })
		local here = play(first, "Tester")
		first.advance(90)
		cloud.failing = true
		first.leave(here)
		first.advance(2) -- the old server is still trying
		local record = first.saved(here)
		record.lock = { jobId = "B", time = 1_800_000_000 }
		record.data.gold = 777_777
		cloud.failing = false
		first.advance(30)
		equal(first.saved(here).data.gold, 777_777, "gold of the newer session")
		equal(first.saved(here).lock.jobId, "B", "who holds the save")
	end)
end
