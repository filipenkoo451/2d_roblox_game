--!strict
-- Pet eggs, slots, merging and squad buffs, including requests a cheater could make up.

local FakeRoblox = require("../lib/FakeRoblox")
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, near, noErrors = Suite.test, Suite.equal, Suite.near, Suite.noErrors
local ask = Player.ask

return function()
	test("pet eggs need the nest open and enough Gold", function()
		local world, m = Player.server()
		local player = Player.join(world, "Buyer")
		local data = m.Data.getData(player)
		world.send(player, "CombatEvent", "SetPaused", true) -- so fights don't earn Gold meanwhile
		data.gold, data.bestWave = 1e9, 19
		equal(ask(world, player, "BuyPetEgg").error, "Locked", "buying at wave 19")
		data.bestWave = 20
		local cost = m.Pets.eggCost(data)
		data.gold = cost - 1
		equal(ask(world, player, "BuyPetEgg").error, "NotEnoughGold", "buying one Gold short")
		equal(data.gold, cost - 1, "Gold after a refused purchase")
		equal(next(data.pets), nil, "pets after a refused purchase")
		data.gold = cost
		equal(ask(world, player, "BuyPetEgg").ok, true, "buying with exactly enough")
		equal(data.gold, 0, "Gold left")
		equal(#data.petTeam, 1, "a first pet equips itself")
		noErrors(world)
	end)

	test("slots open at waves 20, 51 and 151 and can't be overfilled", function()
		local world, m = Player.server()
		local player = Player.join(world, "Keeper")
		local data = m.Data.getData(player)
		for wave, slots in { [19] = 0, [20] = 1, [50] = 1, [51] = 2, [150] = 2, [151] = 3 } do
			data.bestWave = wave
			equal(m.Pets.slots(data), slots, `slots at wave {wave}`)
		end
		data.bestWave = 51
		for _, id in { "CloudPuff", "CinderKitten", "BarnOwlet" } do
			data.pets[id] = { count = 1, golden = false }
		end
		equal(ask(world, player, "TogglePet", { petId = "CloudPuff" }).ok, true, "the first pet")
		equal(ask(world, player, "TogglePet", { petId = "CinderKitten" }).ok, true, "the second pet")
		equal(ask(world, player, "TogglePet", { petId = "BarnOwlet" }).error, "SlotsFull", "a third pet")
		equal(ask(world, player, "TogglePet", { petId = "CloudPuff" }).ok, true, "taking one off")
		equal(#data.petTeam, 1, "pets equipped")
		for _, payload in { false, 5, "x", { petId = "FireSprite" }, { petId = {} }, { petId = 0 / 0 } } :: { any } do
			equal(ask(world, player, "TogglePet", payload).ok, false, "equipping something not owned")
			equal(ask(world, player, "MergePet", payload).ok, false, "merging something not owned")
		end
		noErrors(world)
	end)

	test("five copies merge into one golden pet that keeps its place", function()
		local world, m = Player.server()
		local player = Player.join(world, "Merger")
		local data = m.Data.getData(player)
		data.bestWave = 20
		data.pets.CinderKitten = { count = 4, golden = false }
		equal(ask(world, player, "MergePet", { petId = "CinderKitten" }).error, "NotEnough", "merging four")
		data.pets.CinderKitten.count = 5
		ask(world, player, "TogglePet", { petId = "CinderKitten" })
		near(m.Pets.buffs(data).Power, 1.02, 1e-9, "power before")
		equal(ask(world, player, "MergePet", { petId = "CinderKitten" }).ok, true, "merging five")
		equal(data.pets.CinderKitten.count, 0, "copies left")
		equal(table.concat(data.petTeam, ","), "CinderKitten", "the equipped pet")
		near(m.Pets.buffs(data).Power, 1.03, 1e-9, "power after")
		data.pets.CinderKitten.count = 5
		equal(ask(world, player, "MergePet", { petId = "CinderKitten" }).error, "AlreadyGolden", "merging again")
		noErrors(world)
	end)

	test("pets strengthen the squad and survive a rejoin", function()
		local cloud = FakeRoblox.newCloud()
		local world, m = Player.server(cloud, "A")
		local player = Player.join(world, "Owner")
		local data = m.Data.getData(player)
		data.bestWave = 20
		data.pets.FireSprite = { count = 1, golden = true }
		equal(ask(world, player, "TogglePet", { petId = "FireSprite" }).ok, true, "equipping")
		near(m.Pets.buffs(data).Power, 1.06, 1e-9, "the buff")
		world.leave(player)
		world.advance(10)

		local world2, m2 = Player.server(cloud, "B", world.now + 60)
		local again = Player.join(world2, "Owner")
		local back = ask(world2, again, "GetState").state.pets
		equal(back.pets.FireSprite.golden, true, "still golden")
		equal(back.pets.FireSprite.equipped, true, "still equipped")
		near(m2.Pets.buffs(m2.Data.getData(again)).Power, 1.06, 1e-9, "the buff after coming back")
		noErrors(world)
		noErrors(world2)
	end)
end
