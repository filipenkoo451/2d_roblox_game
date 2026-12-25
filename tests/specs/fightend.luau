--!strict
-- Three findings from the pre-launch cheat check: a Secret Key lost by leaving mid-fight,
-- a key refunded after a won fight, and hatch-skip odds for eggs whose dragon was chosen.

local FakeRoblox = require("../lib/FakeRoblox")
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors

return function()
	test("Secret Key: leaving mid-fight gives the key back on the next join", function()
		local cloud = FakeRoblox.newCloud()
		local world, m = Player.server(cloud, "A")
		local player = Player.join(world, "Leaver")
		local data = m.Data.getData(player)
		world.advance(3)
		data.counters.secretKeys = 1
		world.send(player, "CombatEvent", "UseSecretKey", "Goldenroot")
		world.advance(1)
		equal(data.counters.secretKeys, 0, "keys during the fight")
		world.leave(player)
		world.advance(10)
		local later, m2 = Player.server(cloud, "B")
		local again = Player.join(later, "Leaver")
		later.advance(3)
		local saved = m2.Data.getData(again)
		equal(saved.counters.secretKeys, 1, "keys after coming back")
		equal(saved.counters.secretKeyInFight, nil, "no fight left open")
		noErrors(world)
		noErrors(later)
	end)

	test("Fight end: a boss that dies with the last dragon is beaten, never also refunded", function()
		local world = Player.server()
		local FightEnd = world.module("ServerScriptService", "Server", "Combat", "FightEnd")
		-- enemiesLeft, squadUp, special, worldBossTimeUp
		equal(FightEnd.outcome(false, false, "secret", false), "cleared", "Secret Key fight, both down in one step")
		equal(FightEnd.outcome(false, false, nil, false), "cleared", "normal wave, both down in one step")
		equal(FightEnd.outcome(true, false, "secret", false), "specialLost", "Secret Key fight lost")
		equal(FightEnd.outcome(true, false, "rush", false), "specialLost", "Boss Rush lost")
		equal(FightEnd.outcome(true, false, nil, false), "teamDown", "normal wave lost")
		equal(FightEnd.outcome(true, true, nil, false), nil, "the fight goes on")
		equal(FightEnd.outcome(false, true, nil, false), "cleared", "wave won")
		equal(FightEnd.outcome(true, false, "worldBoss", false), "worldBossEnd", "world boss, squad down")
		equal(FightEnd.outcome(true, true, "worldBoss", true), "worldBossEnd", "world boss, time up")
		equal(FightEnd.outcome(false, true, "worldBoss", false), "cleared", "world boss beaten")
	end)

	test("Hatch skip: an egg whose dragon was chosen shows that dragon at 100%", function()
		local world, m = Player.server()
		local player = Player.join(world, "Skipper")
		world.advance(2)
		local data = m.Data.getData(player)
		local rolled = m.Roster.giveEgg(player, "Common", 1, "Test")
		local chosen = m.Roster.giveEgg(player, "Common", 1, "Test", "Goldenroot")
		assert(rolled and chosen, "no eggs given")
		local rolledInfo = m.Roster.getEgg(player, rolled)
		local chosenInfo = m.Roster.getEgg(player, chosen)
		assert(#rolledInfo.pool > 1, "a rolled egg shows its whole pool")
		equal(#chosenInfo.pool, 1, "a chosen egg shows one dragon")
		equal(chosenInfo.pool[1], "Goldenroot", "the dragon it holds")
		-- An older save without the `fixed` flag, holding a dragon outside the roll pool.
		data.eggs[chosen].fixed = nil
		data.eggs[chosen].dragonId = "Ember"
		local old = m.Roster.getEgg(player, chosen)
		equal(#old.pool == 1 and old.pool[1], "Ember", "an old gift egg shows its dragon")
		noErrors(world)
	end)
end
