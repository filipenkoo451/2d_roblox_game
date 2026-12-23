--!strict
-- Long sessions: an idle game runs for hours, so nothing may be sent or kept more often
-- than it needs to be. The whole State (gear bag, Codex, quests...) is big; quest bars
-- move with the small "Daily" push instead.

local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, noErrors = Suite.test, Suite.noErrors

return function()
	test("half an hour of play at 3x sends the whole State rarely, quest progress in small pushes", function()
		local world, m = Player.server()
		local player = Player.join(world, "Marathon")
		local data = m.Data.getData(player)
		world.advance(5)
		-- A strong squad in world 2, past the tutorial, so waves go by quickly.
		data.counters.tutorialBossDone, data.counters.starterChosen = true, true
		data.worldsOpened, data.world, data.wave = 2, 2, 5
		data.level = 150
		for _, d in data.dragons do
			d.level = 150
		end
		world.send(player, "CombatEvent", "SetSpeed", 3)
		world.advance(60)
		local states0, daily0 = #world.eventsOf("State", player), #world.eventsOf("Daily", player)
		local minutes = 30
		world.advance(minutes * 60)
		local states = #world.eventsOf("State", player) - states0
		local daily = #world.eventsOf("Daily", player) - daily0
		print(`  ({states} State and {daily} Daily pushes in {minutes} minutes)`)
		assert(daily > 0, "quest progress never went out")
		assert(states <= minutes * 2, `{states} whole-State pushes in {minutes} minutes`)
		noErrors(world)
	end)
end
