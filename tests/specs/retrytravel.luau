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

	Suite.knownBug("BUG-067", "at the level cap, a squad that lost to the world boss tries again by itself", function()
		local world, m = Player.server()
		local player = Player.join(world, "Capped")
		local data = m.Data.getData(player)
		world.advance(3)
		local Config = world.module("ReplicatedStorage", "Shared", "CombatConfig")
		data.level, data.xp = Config.levelCap(1), 0 -- no level 51 before World 2 opens
		for _, dragon in data.dragons do
			dragon.level = 45 -- beats wave 49, loses to boss 50
		end
		data.wave = 50
		world.advance(1800)
		local tries = 0
		for _, event in world.eventsOf("WaveStart", player) do
			if event.data.wave == 50 then
				tries += 1
			end
		end
		assert(#world.eventsOf("TeamDown", player) >= 1, "the squad never lost")
		assert(tries >= 2, `boss 50 was tried {tries} time in 30 minutes`)
	end)
end
