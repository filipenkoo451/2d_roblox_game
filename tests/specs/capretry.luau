--!strict
-- BUG-067: at the level cap no level-up can come, so after a loss the squad farms
-- RETRY_AFTER_WAVES cleared waves and then tries the lost wave again by itself.

local FakeRoblox = require("../lib/FakeRoblox")
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors

local function lastRetry(world: any, player: any): any
	local controls = world.eventsOf("Controls", player)
	return controls[#controls] and controls[#controls].data.retry
end

-- A capped player who loses on a wave, farms, and comes back to it.
local function capped(worldsOpened: number)
	local world, m = Player.server(FakeRoblox.newCloud(), "A")
	local Config = world.module("ReplicatedStorage", "Shared", "CombatConfig")
	local player = Player.join(world, "Capped")
	local data = m.Data.getData(player)
	data.counters.tutorialBossDone, data.counters.starterChosen = true, true
	local cap = Config.levelCap(worldsOpened)
	-- Level 1 dragons deep in the world: the squad loses.
	data.level, data.worldsOpened, data.world, data.wave = cap, worldsOpened, worldsOpened, 40
	data.bestWave = (worldsOpened - 1) * 50 + 40
	world.advance(2)
	assert(world.advanceUntil(function()
		return lastRetry(world, player) ~= nil
	end, 600), "the squad never lost")
	local retry = lastRetry(world, player)
	equal(retry.atLevel, nil, `World {worldsOpened}: no level to wait for at the cap`)
	equal(retry.afterWaves, Config.RETRY_AFTER_WAVES, `World {worldsOpened}: waves until the retry`)
	local lost = retry.wave
	equal(data.wave, lost - 1, "farming the wave before")
	-- Make the squad strong enough to clear its waves (dragon levels don't touch the retry
	-- here: they are set in the save, not bought), then count the cleared waves.
	for _, dragon in data.dragons do
		dragon.level = cap
	end
	local before = #world.eventsOf("WaveCleared", player)
	assert(world.advanceUntil(function()
		return data.wave == lost
	end, 1200), `World {worldsOpened}: the lost wave was never tried again`)
	local farmed = #world.eventsOf("WaveCleared", player) - before
	equal(farmed, Config.RETRY_AFTER_WAVES, `World {worldsOpened}: cleared waves before the retry`)
	equal(lastRetry(world, player), nil, "the note is gone once it retries")
	noErrors(world)
end

return function()
	test("Retry at the level cap: World 1 (cap 50) tries the lost wave again (BUG-067)", function()
		capped(1)
	end)
	test("Retry at the level cap: the last world (cap 400) too (BUG-067)", function()
		capped(8)
	end)
end
