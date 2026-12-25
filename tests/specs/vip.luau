--!strict
-- The VIP pass: offline earnings for 10 hours instead of 8, and +10% Gold in fights and
-- offline. Players without it get exactly what they got before.

local FakeRoblox = require("../lib/FakeRoblox")
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, near, noErrors = Suite.test, Suite.equal, Suite.near, Suite.noErrors

local VIP_ID = 424242
local HOUR = 3600

-- A server where the VIP pass exists, and the named players own it.
local function server(cloud: any, jobId: string, startAt: number?, vips: { string })
	local world, m = Player.server(cloud, jobId, startAt)
	local Products = world.module("ReplicatedStorage", "Shared", "Config", "Products")
	Products.Passes.VIP.id = VIP_ID
	world.shop.ownedPasses[VIP_ID] = #vips > 0
	return world, m
end

-- Plays a while, leaves, comes back `away` seconds later; returns the offline payout.
local function offlineAfter(vip: boolean, away: number): any
	local cloud = FakeRoblox.newCloud()
	local world, m = server(cloud, "A", nil, if vip then { "Sleeper" } else {})
	local player = Player.join(world, "Sleeper")
	local data = m.Data.getData(player)
	data.counters.tutorialBossDone = true
	data.worldsOpened, data.world, data.wave = 2, 2, 20
	world.advance(5)
	world.leave(player)
	world.advance(10)
	local later, m2 = server(cloud, "B", world.now + away, if vip then { "Sleeper" } else {})
	local again = Player.join(later, "Sleeper")
	later.advance(12)
	local payout = m2.Data.getData(again).pendingOffline
	noErrors(world)
	noErrors(later)
	return payout
end

return function()
	test("VIP: offline earnings for 10 hours instead of 8, with +10% Gold", function()
		local plain = offlineAfter(false, 12 * HOUR)
		local vip = offlineAfter(true, 12 * HOUR)
		assert(plain and plain.gold > 0, "no offline gold without VIP")
		-- 10 hours instead of 8, and 1.1x the Gold: 1.375 times as much.
		near(vip.gold / plain.gold, 10 / 8 * 1.1, 0.01, "VIP offline Gold against a player without VIP")
		near(vip.xp / plain.xp, 10 / 8, 0.01, "VIP offline XP against a player without VIP")
		-- Under 8 hours away, only the +10% Gold differs.
		local plainShort = offlineAfter(false, 4 * HOUR)
		local vipShort = offlineAfter(true, 4 * HOUR)
		near(vipShort.gold / plainShort.gold, 1.1, 0.01, "4 hours away")
		equal(vipShort.xp, plainShort.xp, "XP for 4 hours away")
	end)

	test("VIP: +10% Gold from waves; without VIP exactly as before", function()
		local function waveBonus(vip: boolean): number
			local world, m = server(FakeRoblox.newCloud(), "A", nil, if vip then { "Fighter" } else {})
			local player = Player.join(world, "Fighter")
			local data = m.Data.getData(player)
			data.counters.tutorialBossDone, data.counters.starterChosen = true, true
			data.level = 300
			for _, d in data.dragons do
				d.level = 300
			end
			data.worldsOpened, data.world, data.wave = 3, 3, 12
			world.advance(5)
			local before = #world.eventsOf("WaveCleared")
			assert(world.advanceUntil(function()
				return #world.eventsOf("WaveCleared") > before + 1
			end, 300), "no wave cleared")
			local cleared = world.eventsOf("WaveCleared")
			noErrors(world)
			return cleared[#cleared].data.gold
		end
		local plain, vip = waveBonus(false), waveBonus(true)
		assert(plain > 1000, `the wave bonus is too small to compare ({plain})`)
		near(vip / plain, 1.1, 0.01, "VIP wave bonus against a player without VIP")
	end)

	test("Nest locks list only what is still missing (BUG-062)", function()
		local function locksFor(pass: boolean, bestWave: number, world: number): string
			local w = FakeRoblox.start(1, {})
			local Products = w.module("ReplicatedStorage", "Shared", "Config", "Products")
			Products.Passes.ExtraNest.id = 434343
			w.shop.ownedPasses[434343] = pass
			local Roster = w.module("ServerScriptService", "Server", "Dragons", "Roster")
			local Data = w.module("ServerScriptService", "Server", "Data", "DataService")
			local player = Player.join(w, "Nester")
			w.advance(5)
			local data = Data.getData(player)
			data.bestWave, data.world, data.worldsOpened = bestWave, world, world
			local text = table.concat(Roster.nestLocks(player), ",") .. " / " .. Roster.nestCount(player)
			noErrors(w)
			return text
		end
		-- The case testing saw: wave 38 in World 1 with the pass, only World 3 missing.
		equal(locksFor(true, 38, 1), "world3 / 3", "wave 38, World 1, with the pass")
		equal(locksFor(false, 38, 1), "world3,pass / 2", "wave 38, World 1, no pass")
		equal(locksFor(true, 5, 1), "wave30,world3 / 2", "new player with the pass")
		equal(locksFor(false, 5, 1), "wave30,world3,pass / 1", "new player")
		equal(locksFor(true, 50, 3), " / 4", "World 3 with the pass")
	end)
end