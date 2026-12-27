--!strict
-- Merging: 5 of a dragon make a Golden one, 25 a Diamond, 125 a Rainbow.

local FakeRoblox = require("../lib/FakeRoblox")
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, near, noErrors = Suite.test, Suite.equal, Suite.near, Suite.noErrors

local function setup(name: string, cloud: any?, jobId: string?, startAt: number?): (any, any, any, any, any)
	local world, m = Player.server(cloud, jobId, startAt)
	local config = world.module("ReplicatedStorage", "Shared", "CombatConfig")
	local player = Player.join(world, name)
	return world, m, config, player, m.Data.getData(player)
end

local function give(m, player, id: string, count: number)
	for _ = 1, count do
		equal(m.Roster.grantDragons(player, { id }, "Test"), true, "a copy")
	end
end

local function uidOf(data, id: string): string
	for uid, dragon in data.dragons do
		if dragon.id == id then
			return uid
		end
	end
	error("no " .. id)
end

return function()
	test("5, 25 and 125 copies merge into Golden, Diamond and Rainbow, and never earlier", function()
		local world, m, _, player, data = setup("Merger")
		give(m, player, "Mossling", 4)
		local uid = uidOf(data, "Mossling")
		equal(Player.ask(world, player, "MergeDragon", { dragonUid = uid }).error, "NotEnoughCopies", "with 4")
		local had = 4
		for tier, need in { 5, 25, 125 } do
			give(m, player, "Mossling", need - 1 - had)
			equal(Player.ask(world, player, "MergeDragon", { dragonUid = uid }).error, "NotEnoughCopies", `one short of tier {tier}`)
			give(m, player, "Mossling", 1)
			had = need
			equal(Player.ask(world, player, "MergeDragon", { dragonUid = uid }).ok, true, `tier {tier}`)
			equal(data.dragons[uid].tier, tier, "tier")
		end
		equal(Player.ask(world, player, "MergeDragon", { dragonUid = uid }).error, "MaxMerge", "past Rainbow")
		local seen = Player.ask(world, player, "GetState").state.dragons[uid]
		equal(seen.tier, 3, "the tier the client sees")
		equal(seen.copies, 125, "the copies the client sees")
		equal(seen.stars, 5, "stars")
		noErrors(world)
	end)

	test("a merge keeps level, stars, gear and squad place, and makes the fighter stronger at once", function()
		local world, m, config, player, data = setup("Keeper")
		local uid = data.team[1]
		local id = data.dragons[uid].id
		data.level, data.dragons[uid].level = 30, 27
		give(m, player, id, 4)
		data.dragons[uid].gear = { Saddle = "x" }
		local before = table.clone(data.dragons[uid])
		local place = table.find(data.team, uid)
		equal(Player.ask(world, player, "MergeDragon", { dragonUid = uid }).ok, true, "merge")
		for _, key in { "id", "rarity", "level", "stars", "copies", "gear" } do
			equal(data.dragons[uid][key], before[key], key)
		end
		equal(table.find(data.team, uid), place, "squad place")
		data.dragons[uid].gear = {}
		local plain, golden = config.dragonStats(id, 27, 4), config.dragonStats(id, 27, 4, 1)
		near(golden.power / plain.power, config.MergeTiers[1].bonus, 0.001, "power")
		near(golden.maxHp / plain.maxHp, config.MergeTiers[1].bonus, 0.01, "health")
		local told = nil
		for _, event in world.eventsOf("DragonLevel", player) do
			told = event.data.team[place :: number]
		end
		equal(told and told.tier, 1, "the battle view hears the new tier")
		equal(told.maxHp >= golden.maxHp, true, "the fighter has the golden health already")
		equal(data.counters.levelledDragon, nil, "a merge doesn't count as levelling up in the tutorial")
		noErrors(world)
	end)

	test("made-up merge requests change nothing", function()
		local world, m, _, player, data = setup("Cheater")
		local other = Player.join(world, "Owner")
		give(m, other, "Mossling", 30)
		local theirs = uidOf(m.Data.getData(other), "Mossling")
		for _, payload in { { dragonUid = theirs }, { dragonUid = 5 }, { dragonUid = {} }, {}, { dragonUid = "nope", tier = 3 }, "text", 7 } :: { any } do
			equal(Player.ask(world, player, "MergeDragon", payload).error, "NotOwned", "a made-up request")
		end
		equal(Player.ask(world, player, "MergeDragon").error, "NotOwned", "no payload")
		equal(Player.ask(world, player, "MergeDragon", { dragonUid = data.team[1] }).error, "NotEnoughCopies", "own dragon without copies")
		equal(m.Data.getData(other).dragons[theirs].tier, 0, "the other player's dragon")
		noErrors(world)
	end)

	test("old saves: stars count as copies, unused Essence turns back into copies, junk is repaired", function()
		local world, m, config, player, data = setup("Veteran")
		give(m, player, "Mossling", 6)
		give(m, player, "Cinderpup", 6)
		give(m, player, "Clovertail", 3)
		for _, dragon in data.dragons do
			dragon.copies, dragon.tier = nil, nil
		end
		data.counters.essence = 7
		m.Roster.ensureStarter(data)
		local moss, cinder = data.dragons[uidOf(data, "Mossling")], data.dragons[uidOf(data, "Cinderpup")]
		equal(moss.copies + cinder.copies, 6 + 6 + 7, "copies of the two 5 star dragons")
		equal(math.abs(moss.copies - cinder.copies), 1, "shared out evenly")
		equal(data.dragons[uidOf(data, "Clovertail")].copies, 3, "2 stars are 3 copies")
		equal(data.counters.essence, nil, "Essence left")
		m.Roster.ensureStarter(data)
		equal(moss.copies + cinder.copies, 19, "loading again gives nothing more")
		moss.tier = 99
		m.Roster.ensureStarter(data)
		equal(moss.tier, #config.MergeTiers, "a broken tier")
		noErrors(world)
	end)

	test("the tier and copies survive leaving and joining another server", function()
		local cloud = FakeRoblox.newCloud()
		local world, m, _, player, data = setup("Saver", cloud, "one")
		give(m, player, "Mossling", 8)
		local uid = uidOf(data, "Mossling")
		equal(Player.ask(world, player, "MergeDragon", { dragonUid = uid }).ok, true, "merge")
		world.leave(player)
		world.advance(5)
		local _, _, _, _, again = setup("Saver", cloud, "two", 60)
		equal(again.dragons[uid] and again.dragons[uid].tier, 1, "tier")
		equal(again.dragons[uid].copies, 8, "copies")
	end)

	test("a dragon shows a merge only when enough copies exist for it", function()
		local world, m, _, player, data = setup("Collector", nil, nil, 0) -- Season 1 runs on the test clock
		local dragons = world.module("ReplicatedStorage", "Shared", "Config", "Dragons")
		for _, id in { "Frostnip", "Sproutwing", "Mossling", "Pyrecrest", "Voltharion", "Gingerscale", "Hollyhorn", "SugarmawMint" } do
			give(m, player, id, 1)
		end
		local function limits(): { [string]: any }
			local found = {}
			for _, dragon in Player.ask(world, player, "GetState").state.dragons do
				found[dragon.id] = dragon.copyLimit or "none"
			end
			return found
		end
		local now = limits()
		for _, id in dragons.StarterIds do
			equal(now[id], 1, id)
		end
		for _, id in { "Mossling", "Pyrecrest", "Voltharion" } do
			equal(now[id], "none", id)
		end
		equal(now.Gingerscale, 6, "the event shop's dragon and 5 stars")
		equal(now.Hollyhorn, 4, "the event shop's dragon and 3 stars")
		equal(now.SugarmawMint, 2, "the pass dragon and its star, in any form")
		give(m, player, "Frostnip", 6)
		equal(limits().Frostnip, 7, "copies someone already has always count")
		noErrors(world)
	end)

	test("event dragons can't get more copies once the season is over", function()
		local world, m, _, player = setup("Late", nil, nil, 1802649600 - 1800000000 + 86400) -- the day after it ends
		give(m, player, "Gingerscale", 3)
		for _, dragon in Player.ask(world, player, "GetState").state.dragons do
			if dragon.id == "Gingerscale" then
				equal(dragon.copyLimit, 3, "limit")
			end
		end
	end)

	test("every evolution the server sends has a banner, also two stages at once", function()
		local world, _, config, player, data = setup("Grower")
		local uid = data.team[1]
		data.level, data.gold, data.dragons[uid].stars = 120, 1e15, 5
		for _, start in { 19, 49, 99 } do
			data.dragons[uid].level = start
			equal(Player.ask(world, player, "LevelDragon", { dragonUid = uid }).ok, true, `level {start + 1}`)
			world.advance(1)
		end
		data.dragons[uid].level = 19
		equal(Player.ask(world, player, "LevelAll", {}).ok, true, "level up all")
		local gains = {}
		for _, event in world.eventsOf("Evolved", player) do
			local step = config.evolutionStep(event.data.from, event.data.stage)
			table.insert(gains, if step then `{step.from}-{step.stage} {step.gain}` else "nothing")
		end
		equal(table.concat(gains, ", "), "Hatchling-Juvenile 10, Juvenile-Adult 14, Adult-Elder 16, Hatchling-Elder 45", "banners")
		noErrors(world)
	end)

	test("a hatched copy names the merge that is waiting before the one after it", function()
		local world, _, config, player, data = setup("Hatcher")
		equal(config.copyNote(3, 0), "copy 3 of 5 for Golden", "too few")
		equal(config.copyNote(5, 0), "copy 5, Golden is ready!", "just enough")
		equal(config.copyNote(9, 0), "copy 9, Golden is ready!", "more than enough, not merged yet")
		equal(config.copyNote(9, 1), "copy 9 of 25 for Diamond", "Golden already")
		equal(config.copyNote(130, 3), nil, "a Rainbow")
		data.dragons.moss = { id = "Mossling", rarity = "Common", stars = 5, copies = 8, tier = 1, level = 1, gear = {}, gotAt = 0 }
		data.eggs.last = { rarity = "Common", dragonId = "Mossling", world = 1, source = "Wave", gotAt = 0, instant = true }
		world.advance(5)
		local told = nil
		for _, event in world.eventsOf("EggHatched", player) do
			told = if event.data.dragonUid == "moss" then event.data else told
		end
		equal(told and told.copies, 9, "the copies the client hears")
		equal(told.tier, 1, "the tier the client hears")
		noErrors(world)
	end)

	test("every dragon has the two pictures the merged looks are drawn with", function()
		local world = Player.server()
		local sheets = world.module("ReplicatedStorage", "Shared", "SpriteSheets")
		local dragons = world.module("ReplicatedStorage", "Shared", "Config", "Dragons")
		for id in dragons.List do
			equal(type(sheets[id] and sheets[id].flash), "string", id .. "'s flash picture")
			equal(type(sheets[id] and sheets[id].shades), "string", id .. "'s colourless picture (merge/build_merge_sheets.py)")
		end
	end)
end
