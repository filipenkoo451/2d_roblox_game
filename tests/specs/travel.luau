--!strict
-- The world map, and gear abilities that depend on the dragon wearing them.

local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors
local ask = Player.ask

return function()
	test("only opened worlds can be travelled to", function()
		local world, m = Player.server()
		local player = Player.join(world, "Traveller")
		local data = m.Data.getData(player)
		for _, target in { 2, 8, 0, -1, 1.5, math.huge, 0 / 0, "1", {} } :: { any } do
			equal(ask(world, player, "Travel", { world = target }).ok, false, `travelling to {target}`)
		end
		equal(ask(world, player, "Travel", 1).ok, false, "a request that isn't a table")
		equal(data.world, 1, "the world after bad requests")

		data.worldsOpened = 3
		equal(ask(world, player, "Travel", { world = 3 }).ok, true, "travelling to world 3")
		world.advance(2)
		local waves = world.eventsOf("WaveStart")
		equal(waves[#waves].data.world, 3, "the world being fought")
		equal(waves[#waves].data.wave, 1, "the wave being fought")
		equal(data.worldsOpened, 3, "worlds opened")
		noErrors(world)
	end)

	test("beating an old world's boss again doesn't close newer worlds", function()
		local world, m = Player.server()
		local player = Player.join(world, "Veteran")
		local data = m.Data.getData(player)
		m.Roster.grantDragons(player, { "Goldenroot", "Frostnip", "Sproutwing" }, "Test")
		data.level = 500
		for _, dragon in data.dragons do
			dragon.level = 500 -- dragon levels cost Gold; the test buys them for free
		end
		assert(world.advanceUntil(function()
			return #world.eventsOf("WaveCleared") > 0
		end, 60), "the first wave never ended")
		data.worldsOpened, data.wave = 4, 50
		world.advance(120)
		equal(data.worldsOpened, 4, "worlds opened")
		equal(data.world, 1, "the squad's world")
		assert(data.wave > 50, `still at wave {data.wave}`)
		noErrors(world)
	end)

	test("travelling after a lost fight carries on normally in the other world", function()
		local world, m = Player.server()
		local player = Player.join(world, "Loser")
		local data = m.Data.getData(player)
		data.level, data.worldsOpened, data.world, data.wave = 30, 2, 2, 30
		assert(world.advanceUntil(function()
			return #world.eventsOf("TeamDown") > 0
		end, 300), "the squad never fainted")
		equal(ask(world, player, "Travel", { world = 1 }).ok, true, "travelling back")
		world.advance(90)
		assert(data.wave > 3, `still at wave {data.wave} of world 1 after 90 seconds`)
		noErrors(world)
	end)

	test("gear attacks need Legendary gear on a dragon at least as rare", function()
		local world, m = Player.server()
		local player = Player.join(world, "Smith")
		local data = m.Data.getData(player)
		m.Roster.grantDragons(player, { "Goldenroot" }, "Test")
		local rare, secret
		for uid, dragon in data.dragons do
			if dragon.rarity == "Secret" then
				secret = uid
			else
				rare = uid
			end
		end
		local slot = m.Gear.slotsFor("Rare")[1]
		local legendary = m.Gear.give(player, "Legendary", "Test", slot)
		local epic = m.Gear.give(player, "Epic", "Test", slot)
		equal(ask(world, player, "EquipGear", { dragonUid = rare, gearUid = legendary }).ok, true, "on a Rare dragon")
		equal(#m.Gear.activesFor(data, rare), 0, "gear attacks of the Rare dragon")
		equal(ask(world, player, "EquipGear", { dragonUid = secret, gearUid = legendary }).ok, true, "on a Secret dragon")
		equal(#m.Gear.activesFor(data, secret), 1, "gear attacks of the Secret dragon")
		equal(ask(world, player, "EquipGear", { dragonUid = secret, gearUid = epic }).ok, true, "swapping for an Epic piece")
		equal(#m.Gear.activesFor(data, secret), 0, "gear attacks with an Epic piece")
		noErrors(world)
	end)

	for _, case in { { from = 1, gems = 100 }, { from = 8, gems = 300 } } do
		test(`the first World {case.from} clear pays {case.gems} Gems once`, function()
			local world, m = Player.server()
			local player = Player.join(world, "Winner")
			local data = m.Data.getData(player)
			world.advance(2)
			local function fightTheBoss()
				data.level = 5000
				for _, dragon in data.dragons do
					dragon.level = 5000
				end
				data.worldsOpened = math.max(data.worldsOpened, case.from)
				data.world, data.wave = case.from, 49 -- the wave under way counts as 49, the boss is next
			end
			local function gems(): number
				return player:GetAttribute("Gems")
			end
			local before = gems()
			fightTheBoss()
			assert(world.advanceUntil(function()
				return #world.eventsOf("WorldCleared") > 0
			end, 300), "the world boss never fell")
			local scene = world.eventsOf("WorldCleared")[1].data
			equal(scene.cleared, case.from, "world cleared")
			equal(scene.rewards.gems, case.gems, "Gems in the scene")
			equal(gems() - before, case.gems, "Gems paid")
			local last = case.from == 8
			equal(scene.finalWorld, if last then true else nil, "final world")
			equal(scene.nextWorld, if last then nil else case.from + 1, "next world")
			equal(data.worldsOpened, math.min(case.from + 1, 8), "worlds opened")
			equal(data.world, math.min(case.from + 1, 8), "world after the win")

			local wavesBefore = #world.eventsOf("WaveCleared")
			fightTheBoss()
			world.advance(120)
			assert(#world.eventsOf("WaveCleared") > wavesBefore, "no wave cleared after the scene")
			equal(#world.eventsOf("WorldCleared"), 1, "scenes after a second win")
			equal(gems() - before, case.gems, "Gems after a second win")
			noErrors(world)
		end)
	end
end
