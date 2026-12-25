--!strict
-- Earned nests stay earned when a player travels back to an earlier world, and an egg in
-- a nest is never lost, also in saves where the nest was hidden by the old count.

local FakeRoblox = require("../lib/FakeRoblox")
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors

local function setup(): (any, any, any, any)
	local world = FakeRoblox.start(1, {})
	local Roster = world.module("ServerScriptService", "Server", "Dragons", "Roster")
	local Data = world.module("ServerScriptService", "Server", "Data", "DataService")
	local player = Player.join(world, "Traveller")
	world.advance(5)
	return world, Roster, player, Data.getData(player)
end

return function()
	test("Nests: travelling back to World 1 keeps the wave 30 and World 3 nests", function()
		local world, Roster, player, data = setup()
		data.counters.tutorialBossDone = true
		data.bestWave, data.worldsOpened, data.world, data.wave = 120, 3, 3, 20
		equal(Roster.nestCount(player), 3, "in World 3")
		equal(Roster.travel(player, 1), true, "travel to World 1")
		equal(data.world, 1, "now in World 1")
		equal(Roster.nestCount(player), 3, "back in World 1")
		equal(Roster.travel(player, 2), true, "travel to World 2")
		equal(Roster.nestCount(player), 3, "in World 2")
		noErrors(world)
	end)

	test("Nests: an egg in a nest the old count hid shows again and hatches", function()
		local world, Roster, player, data = setup()
		data.counters.tutorialBossDone = true
		-- A save from the old count: World 3 opened, back in World 1, eggs in nests 1-3.
		data.bestWave, data.worldsOpened, data.world, data.wave = 120, 3, 1, 10
		local eggs = {}
		for i = 1, 3 do
			eggs[i] = Roster.giveEgg(player, "Rare", 1, "Test")
			assert(eggs[i], "no egg given")
		end
		for i = 1, 3 do
			data.nests[i] = { eggUid = eggs[i], startedAt = 0, readyAt = 1e12 } -- far from ready
		end
		local snap = Roster.snapshot(player)
		equal(snap.nests[3] ~= nil and snap.nests[3].eggUid, eggs[3], "nest 3 is shown with its egg")
		equal(snap.eggs[eggs[3]] ~= nil, true, "the egg is still in the save")
		-- It hatches when ready, like the others.
		data.nests[3].readyAt = 0
		world.advance(3)
		equal(data.eggs[eggs[3]], nil, "the egg in nest 3 hatched")
		equal(data.nests[3] and data.nests[3].eggUid == eggs[3], false, "nest 3 no longer holds the hatched egg")
		equal(data.eggs[eggs[1]] ~= nil, true, "the other eggs keep hatching")
		noErrors(world)
	end)
end
