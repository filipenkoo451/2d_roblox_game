--!strict
-- BUG-064: after a loss, the retry note ("BOSS 20 AGAIN AT LV341") and its button must go
-- away when the player travels to another world.

local FakeRoblox = require("../lib/FakeRoblox")
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors

return function()
	test("Retry note: travelling to another world clears it on the client (BUG-064)", function()
		local world, m = Player.server(FakeRoblox.newCloud(), "A")
		local player = Player.join(world, "Loser")
		local data = m.Data.getData(player)
		data.counters.tutorialBossDone, data.counters.starterChosen = true, true
		-- Level 1 dragons deep in World 3: the squad loses.
		data.worldsOpened, data.world, data.wave, data.bestWave = 3, 3, 40, 140
		world.advance(2)
		local function lastRetry(): any
			local controls = world.eventsOf("Controls", player)
			return controls[#controls] and controls[#controls].data.retry
		end
		assert(world.advanceUntil(function()
			return lastRetry() ~= nil
		end, 600), "the squad never lost, so there is no retry note")
		equal(m.Roster.travel(player, 1), true, "travel to World 1")
		world.advance(2)
		equal(lastRetry(), nil, "the retry note after travelling")
		noErrors(world)
	end)
end
