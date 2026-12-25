--!strict
-- The onboarding funnel: each step once, in order, for new players only.

local FakeRoblox = require("../lib/FakeRoblox")
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors

local function stepsOf(world: any, player: any): string
	local names = {}
	for _, entry in world.funnel do
		if entry.player == player then
			table.insert(names, `{entry.step}:{entry.name}`)
		end
	end
	return table.concat(names, ",")
end

return function()
	test("Funnel: a new player logs each step once, in order, and never again", function()
		local cloud = FakeRoblox.newCloud()
		local world, m = Player.server(cloud, "A")
		local player = Player.join(world, "Newbie")
		world.advance(1)
		equal(stepsOf(world, player), "1:Joined", "just joined")
		Player.ask(world, player, "ChooseStarter", { dragonId = "Ember" })
		world.advance(6)
		equal(stepsOf(world, player), "1:Joined,2:Chose starter", "after choosing a starter")
		local data = m.Data.getData(player)
		-- Progress far ahead: the steps come in order, and stop at the first one not met.
		data.bestWave = 12
		world.advance(6)
		equal(stepsOf(world, player), "1:Joined,2:Chose starter,3:Cleared wave 1", "no egg hatched yet")
		data.counters.funnelHatched = true
		world.advance(6)
		equal(stepsOf(world, player), "1:Joined,2:Chose starter,3:Cleared wave 1,4:Hatched first egg,5:Reached wave 10", "after the first hatch")
		equal(data.counters.funnelStep, 5, "the last step logged, in the save")
		-- Leaving and coming back logs nothing twice.
		world.leave(player)
		world.advance(10)
		local later = Player.server(cloud, "B")
		local again = Player.join(later, "Newbie")
		later.advance(12)
		equal(stepsOf(later, again), "", "nothing again after rejoining")
		noErrors(world)
		noErrors(later)
	end)

	test("Funnel: players from before the funnel are left out", function()
		local cloud = FakeRoblox.newCloud()
		local world, m = Player.server(cloud, "A")
		local player = Player.join(world, "Veteran")
		local data = m.Data.getData(player)
		-- An old save: no funnel record, and already played.
		data.counters.funnelStep = nil
		data.counters.starterChosen = true
		data.bestWave = 80
		world.leave(player)
		world.advance(10)
		local later = Player.server(cloud, "B")
		local again = Player.join(later, "Veteran")
		later.advance(12)
		equal(stepsOf(later, again), "", "an old player logs no steps")
		equal(later.module("ServerScriptService", "Server", "Data", "DataService").getData(again).counters.funnelStep, -1, "marked as old")
		noErrors(world)
		noErrors(later)
	end)
end
