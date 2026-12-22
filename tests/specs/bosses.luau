--!strict
-- Boss Rush, secret bosses and Secret dragon fragments.

local FakeRoblox = require("../lib/FakeRoblox")
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors
local ask = Player.ask

local function specialWaves(world, mode: string): { any }
	local list = {}
	for _, event in world.eventsOf("WaveStart") do
		if event.data.mode == mode then
			table.insert(list, event.data)
		end
	end
	return list
end

local function count(list): number
	local n = 0
	for _ in list do
		n += 1
	end
	return n
end

return function()
	test("Boss Rush needs a beaten world boss, and runs once a day even after a rejoin", function()
		local cloud = FakeRoblox.newCloud()
		local world, m = Player.server(cloud, "A")
		local player = Player.join(world, "Rusher")
		local data = m.Data.getData(player)
		world.send(player, "CombatEvent", "StartBossRush")
		world.advance(3)
		equal(#specialWaves(world, "rush"), 0, "runs before any world boss is beaten")
		equal(ask(world, player, "GetState").state.rush.tickets, 1, "tickets after a refused start")

		data.level, data.worldsOpened = 200, 3
		for _, dragon in data.dragons do
			dragon.level = 200 -- dragon levels cost Gold; the test buys them for free
		end
		world.send(player, "CombatEvent", "StartBossRush")
		world.advance(1)
		world.send(player, "CombatEvent", "StartBossRush") -- a double tap
		assert(world.advanceUntil(function()
			return #world.eventsOf("RushEnd") > 0
		end, 300), "the run never ended")
		local rush = world.eventsOf("RushEnd")[1].data
		equal(rush.total, 2, "bosses in the run")
		equal(rush.beaten, 2, "bosses beaten")
		equal(ask(world, player, "GetState").state.rush.tickets, 0, "tickets after a run")
		world.send(player, "CombatEvent", "StartBossRush")
		world.advance(10)
		equal(#specialWaves(world, "rush"), 2, "boss fights after trying again")
		world.leave(player)
		world.advance(10)

		local world2 = Player.server(cloud, "B", world.now + 60)
		local again = Player.join(world2, "Rusher")
		equal(ask(world2, again, "GetState").state.rush.tickets, 0, "tickets after a rejoin")
		world2.send(again, "CombatEvent", "StartBossRush")
		world2.advance(5)
		equal(#specialWaves(world2, "rush"), 0, "runs after a rejoin")
		noErrors(world)
		noErrors(world2)
	end)

	test("a Secret Key is spent only on a real fight", function()
		local world, m = Player.server()
		local player = Player.join(world, "Hunter")
		local data = m.Data.getData(player)
		local Bosses = world.module("ReplicatedStorage", "Shared", "Config", "Bosses")
		local first, second = Bosses.forWorld(1, "Secret"), Bosses.forWorld(2, "Secret")
		world.send(player, "CombatEvent", "UseSecretKey", first)
		world.advance(3)
		equal(#specialWaves(world, "secret"), 0, "fights without a key")
		data.counters.secretKeys = 2
		for _, id in { second or "none", Bosses.forWorld(1, "World"), "Dewblob", 5, {}, false } :: { any } do
			world.send(player, "CombatEvent", "UseSecretKey", id)
			world.advance(1)
		end
		equal(data.counters.secretKeys, 2, "keys after bad requests")
		world.send(player, "CombatEvent", "UseSecretKey", first)
		world.advance(0.3)
		world.send(player, "CombatEvent", "UseSecretKey", first) -- a double tap
		world.advance(1)
		equal(data.counters.secretKeys, 1, "keys after one fight started")
		equal(#specialWaves(world, "secret"), 1, "fights started")
		noErrors(world)
	end)

	test("100 fragments hatch exactly one Secret dragon", function()
		local world, m = Player.server()
		local player = Player.join(world, "Collector")
		local data = m.Data.getData(player)
		data.counters.fragments = { Goldenroot = 99 }
		equal(ask(world, player, "HatchFragments", { dragonId = "Goldenroot" }).error, "NotEnough", "with 99")
		data.counters.fragments.Goldenroot = 100
		equal(ask(world, player, "HatchFragments", { dragonId = "Goldenroot" }).ok, true, "with 100")
		equal(ask(world, player, "HatchFragments", { dragonId = "Goldenroot" }).ok, false, "a second time")
		equal(data.counters.fragments.Goldenroot, 0, "fragments left")
		for _, payload in { false, 5, {}, { dragonId = {} }, { dragonId = "Nope" }, { dragonId = "Ember" } } :: { any } do
			equal(ask(world, player, "HatchFragments", payload).ok, false, "a bad request")
		end
		world.advance(10)
		local found = 0
		for _, dragon in data.dragons do
			if dragon.id == "Goldenroot" then
				found += 1
			end
		end
		equal(found, 1, "Goldenroots")
		equal(count(data.eggs), 0, "eggs left")
		noErrors(world)
	end)

	test("a secret boss is just as strong from an easy wave", function()
		local world, m = Player.server()
		local player = Player.join(world, "Sneaky")
		local data = m.Data.getData(player)
		local Bosses = world.module("ReplicatedStorage", "Shared", "Config", "Bosses")
		local Config = world.module("ReplicatedStorage", "Shared", "CombatConfig")
		local Waves = world.module("ReplicatedStorage", "Shared", "Config", "Waves")
		local id = Bosses.forWorld(1, "Secret")
		data.counters.secretKeys = 1
		world.send(player, "CombatEvent", "UseSecretKey", id)
		world.advance(1)
		local fight = specialWaves(world, "secret")[1]
		local least = Config.enemyHp(Waves.SECRET_FROM_WAVE, id)
		assert(fight.enemies[1].maxHp >= least, `{id} has {fight.enemies[1].maxHp} HP from wave 1, but {least} where it normally appears`)
	end)

	test("travelling can't restart a Boss Rush fight", function()
		local world, m = Player.server()
		local player = Player.join(world, "Dodger")
		local data = m.Data.getData(player)
		data.worldsOpened = 3
		world.send(player, "CombatEvent", "StartBossRush")
		world.advance(1)
		ask(world, player, "Travel", { world = 2 })
		world.advance(1)
		equal(#specialWaves(world, "rush"), 1, "times the first boss started")
	end)

	test("a Secret Key boss hits as hard as its own wave, not the player's (BUG-052)", function()
		local world, m = Player.server()
		local Config = world.module("ReplicatedStorage", "Shared", "CombatConfig")
		local Bosses = world.module("ReplicatedStorage", "Shared", "Config", "Bosses")
		local player = Player.join(world, "Weakling")
		local data = m.Data.getData(player)
		world.advance(3)
		local bossId
		for id, boss in Bosses.List do
			if boss.tier == "Secret" and boss.world == 1 then
				bossId = id
			end
		end
		data.counters.secretKeys = 1
		local before = #world.eventsOf("DragonHit")
		world.send(player, "CombatEvent", "UseSecretKey", bossId)
		world.advance(25)
		local biggest = 0
		local hits = world.eventsOf("DragonHit")
		for i = before + 1, #hits do
			if not hits[i].data.burn then
				biggest = math.max(biggest, hits[i].data.damage + (hits[i].data.blocked or 0))
			end
		end
		local atWaveOne = Config.enemyDamage(Config.curveWave(1, 1), bossId)
		assert(biggest > atWaveOne * 20, `the boss hit for {biggest}, about wave 1 strength ({atWaveOne})`)
		noErrors(world)
	end)

	test("a lost Secret Key fight gives the key back, a won one spends it (BUG-053)", function()
		local world, m = Player.server()
		local player = Player.join(world, "Keyholder")
		local data = m.Data.getData(player)
		world.advance(3)
		data.counters.secretKeys = 1
		world.send(player, "CombatEvent", "UseSecretKey", "Goldenroot")
		world.advance(1)
		equal(data.counters.secretKeys, 0, "keys during the fight")
		world.advance(30)
		equal(#world.eventsOf("SecretBossEscaped"), 1, "fights lost")
		equal(data.counters.secretKeys, 1, "keys after losing")

		data.level = 200
		for _, dragon in data.dragons do
			dragon.level = 200
		end
		world.advance(10)
		world.send(player, "CombatEvent", "UseSecretKey", "Goldenroot")
		world.advance(60)
		equal(#world.eventsOf("SecretBossBeaten"), 1, "fights won")
		equal(data.counters.secretKeys, 0, "keys after winning")
		noErrors(world)
	end)

	test("Boss Rush follows the player's best wave, never below a boss's own world (BUG-054)", function()
		local world = Player.server()
		local Waves = world.module("ReplicatedStorage", "Shared", "Config", "Waves")
		local Bosses = world.module("ReplicatedStorage", "Shared", "Config", "Bosses")
		local first, second = Bosses.RushOrder[1], Bosses.RushOrder[2]
		equal(Waves.rushCurve(first, 1, 2, 101), 89, "first boss at World 3 wave 1")
		equal(Waves.rushCurve(second, 2, 2, 101), 100, "second boss keeps its own world's strength")
		equal(Waves.rushCurve(second, 2, 2, 145), 135, "last boss 10 waves below the best")
	end)
end
