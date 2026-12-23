--!strict
-- Dragons, eggs, nests and gear, through the same requests a player's client sends,
-- including requests a cheater could make up.

local FakeRoblox = require("../lib/FakeRoblox")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors

local function server(cloud: any?, jobId: string?, startAt: number?)
	local world = FakeRoblox.start(1, { cloud = cloud, jobId = jobId, startAt = startAt })
	local modules = {
		Roster = world.module("ServerScriptService", "Server", "Dragons", "Roster"),
		Gear = world.module("ServerScriptService", "Server", "Gear", "GearService"),
		Data = world.module("ServerScriptService", "Server", "Data", "DataService"),
	}
	return world, modules
end

local function join(world, name: string): any
	local player = world.join(name)
	world.send(player, "CombatEvent", "Ready")
	world.advance(2)
	return player
end

-- One request, spaced out so the rate limit never gets in the way.
local function ask(world, player, action: any, payload: any?): any
	world.advance(0.3)
	return world.invoke(player, "CollectionRequest", action, payload)
end

local function count(list): number
	local n = 0
	for _ in list do
		n += 1
	end
	return n
end

return function()
	test("an instant gift egg hatches at once, even while the only nest is busy", function()
		local world, m = server()
		local player = join(world, "Gifted")
		ask(world, player, "ChooseStarter", { dragonId = "Frostnip" })
		local slow = m.Roster.giveEgg(player, "Rare", 1, "Test")
		equal(ask(world, player, "PlaceEgg", { eggUid = slow }).ok, true, "a Rare egg in the nest")
		local gift = m.Roster.giveEgg(player, "Mythic", 1, "Tutorial", nil, true)
		world.advance(3)
		local state = ask(world, player, "GetState").state
		equal(state.eggs[gift], nil, "the gift egg, after hatching")
		equal(state.eggs[slow] ~= nil, true, "the Rare egg is still in its nest")
		equal(count(state.dragons), 2, "dragons")
		noErrors(world)
	end)

	test("the altar opens for whoever bought the Starter Pack, and nobody else early", function()
		local world, m = server()
		local tutorial = world.module("ServerScriptService", "Server", "Tutorial", "TutorialService")
		local player = join(world, "Buyer")
		local data = m.Data.getData(player)
		equal(tutorial.altarOpenFor(data), false, "a new player")
		data.monetization.claimed.StarterPack = true
		equal(tutorial.altarOpenFor(data), true, "after claiming the Starter Pack")
	end)

	test("dragons level with Gold: price, player level cap, junk requests and old saves", function()
		local world, m = server()
		local config = world.module("ReplicatedStorage", "Shared", "CombatConfig")
		local player = join(world, "Trainer")
		local data = m.Data.getData(player)
		local uid = data.team[1]
		data.level, data.dragons[uid].level = 40, nil
		m.Roster.ensureStarter(data)
		equal(data.dragons[uid].level, 40, "a dragon from an old save")

		data.dragons[uid].level, data.gold = 38, config.dragonLevelCost(38) - 1
		equal(ask(world, player, "LevelDragon", { dragonUid = "someone else's" }).ok, false, "a dragon that isn't theirs")
		equal(ask(world, player, "LevelDragon", "junk").ok, false, "junk")
		data.gold = 0
		equal(m.Roster.levelDragon(player, uid), false, "without Gold")
		data.gold = config.dragonLevelCost(38)
		equal(m.Roster.levelDragon(player, uid), true, "with exactly enough Gold")
		equal(data.gold, 0, "Gold left")
		data.gold = 1e9
		equal(m.Roster.levelAll(player), 1, "levels bought before the player's level stops it")
		equal(data.dragons[uid].level, 40, "level")
		equal(data.gold, 1e9 - config.dragonLevelCost(39), "Gold paid for one level")
		equal(m.Roster.levelAll(player), 0, "levels bought at the cap")
		noErrors(world)
	end)

	test("the level up step: shown when a level is affordable, and old tutorial saves keep their steps", function()
		local world, m = server()
		local tutorial = world.module("ServerScriptService", "Server", "Tutorial", "TutorialService")
		local player = join(world, "Learner")
		local data = m.Data.getData(player)
		local function stepAfterUpdate(step: number, flags: { [string]: boolean }): string?
			data.counters.tutorial, data.counters.tutorialVersion = step, nil
			for _, name in { "tutorialEgg10", "tutorialMythic", "levelledDragon" } do
				data.counters[name] = flags[name]
			end
			local at = tutorial.snapshot(data)
			return if at.done then "done" else tutorial.Steps[at.step].id
		end
		equal(stepAfterUpdate(7, { tutorialEgg10 = true, tutorialMythic = true }), "done", "a finished tutorial")
		equal(stepAfterUpdate(6, { tutorialEgg10 = true }), "NestThief", "waiting for the wave 15 thief")
		-- Since version 3 every step waits until it is done: LevelUp shows once a level is
		-- affordable, and an old save keeps the steps it hadn't finished.
		equal(stepAfterUpdate(5, {}), "MiniBoss", "on the way to the wave 10 boss, nothing affordable")
		equal(tutorial.Steps[tutorial.snapshot(data).step].id, "MiniBoss", "step after a second look")
		data.level, data.gold = 2, 1000
		equal(tutorial.Steps[tutorial.snapshot(data).step].id, "LevelUp", "a level is affordable")
		equal(ask(world, player, "LevelAll", {}).ok, true, "leveling up")
		equal(tutorial.Steps[data.counters.tutorial].id, "MiniBoss", "the step after leveling")
		equal(m.Roster.levelAllPreview(data).levels, 0, "levels left to buy")
		noErrors(world)
	end)

	test("the world effects choice is saved, and only yes or no is accepted", function()
		local cloud = FakeRoblox.newCloud()
		local world = server(cloud, "A")
		local player = join(world, "Calm")
		equal(ask(world, player, "GetState").state.settings.ambient, nil, "never chosen")
		equal(ask(world, player, "SetAmbient", { on = "yes" }).ok, false, "junk")
		equal(ask(world, player, "SetAmbient", nil).ok, false, "nothing")
		equal(ask(world, player, "SetAmbient", { on = false }).ok, true, "off")
		world.leave(player)
		world.advance(10)
		local later = server(cloud, "B")
		equal(ask(later, join(later, "Calm"), "GetState").state.settings.ambient, false, "after coming back")
	end)

	test("pick a starter, hatch an egg, use the dragon, leave and come back", function()
		local cloud = FakeRoblox.newCloud()
		local world, m = server(cloud, "A")
		local player = join(world, "Keeper")
		equal(ask(world, player, "ChooseStarter", { dragonId = "Frostnip" }).ok, true, "choosing Frostnip")
		equal(ask(world, player, "ChooseStarter", { dragonId = "Ember" }).ok, false, "choosing twice")

		local egg = m.Roster.giveEgg(player, "Common", 1, "Test")
		equal(ask(world, player, "GetState").state.eggs[egg].dragonId, nil, "the dragon inside, before hatching")
		equal(ask(world, player, "PlaceEgg", { eggUid = egg }).ok, true, "placing the egg")
		equal(ask(world, player, "PlaceEgg", { eggUid = egg }).ok, false, "placing it again")
		world.advance(10)
		local state = ask(world, player, "GetState").state
		equal(count(state.dragons), 2, "dragons after hatching")
		equal(#state.team, 2, "squad size after hatching")
		equal(ask(world, player, "SetTeam", { team = { state.team[2], state.team[1] } }).ok, true, "changing the order")
		local team = ask(world, player, "GetState").state.team
		world.leave(player)
		world.advance(10)

		local world2 = server(cloud, "B", world.now + 60)
		local again = join(world2, "Keeper")
		local back = ask(world2, again, "GetState").state
		equal(count(back.dragons), 2, "dragons after coming back")
		equal(table.concat(back.team, ","), table.concat(team, ","), "squad after coming back")
		noErrors(world)
		noErrors(world2)
	end)

	test("made-up squad and egg requests change nothing", function()
		local world, m = server()
		local player, other = join(world, "Cheater"), join(world, "Victim")
		local mine = ask(world, player, "GetState").state.team[1]
		local theirs = ask(world, other, "GetState").state.team[1]
		local theirEgg = m.Roster.giveEgg(other, "Legendary", 1, "Test")
		for name, team in {
			empty = {}, double = { mine, mine }, stolen = { theirs }, madeUp = { "x" }, numbers = { 1, 2 }, nested = { { mine } },
			tooLong = { mine, mine, mine, mine, mine },
		} :: { [string]: any } do
			equal(ask(world, player, "SetTeam", { team = team }).ok, false, `a squad that is {name}`)
		end
		for _, payload in { false, 5, "x", { eggUid = theirEgg }, { eggUid = {} } } :: { any } do
			equal(ask(world, player, "PlaceEgg", payload).ok, false, "a bad egg request")
			equal(ask(world, player, "ChooseStarter", payload).ok, false, "a bad starter request")
		end
		equal(ask(world, player, "ChooseStarter", { dragonId = "Goldenroot" }).ok, false, "a Secret dragon as starter")
		equal(ask(world, player, "GiveEgg", {}).ok, false, "an action that doesn't exist")
		equal(ask(world, player, "GetState").state.team[1], mine, "the squad")
		noErrors(world)
	end)

	test("gear can't be copied, borrowed or upgraded for free", function()
		local world, m = server()
		local player, other = join(world, "Cheater"), join(world, "Victim")
		m.Roster.grantDragons(player, { "Frostnip" }, "Test")
		local data = m.Data.getData(player)
		local one, two = data.team[1], data.team[2]
		local piece = m.Gear.give(player, "Rare", "Test", "Saddle") or m.Gear.give(player, "Rare", "Test")
		local slot = data.gear[piece].slot
		local theirs = m.Gear.give(other, "Rare", "Test", slot)

		equal(ask(world, player, "EquipGear", { dragonUid = one, gearUid = piece }).ok, true, "wearing a piece")
		equal(ask(world, player, "EquipGear", { dragonUid = two, gearUid = piece }).ok, true, "giving it to another dragon")
		equal(data.dragons[one].gear[slot], nil, "the first dragon's slot")
		equal(data.dragons[two].gear[slot], piece, "the second dragon's slot")
		equal(ask(world, player, "EquipGear", { dragonUid = one, gearUid = theirs }).ok, false, "wearing someone else's piece")

		data.gold, data.counters.gearEssence = 0, 0
		equal(ask(world, player, "UpgradeGear", { gearUid = piece }).error, "NotEnoughGold", "upgrading without Gold")
		data.gold = 1e6
		equal(ask(world, player, "UpgradeGear", { gearUid = piece }).error, "NotEnoughEssence", "upgrading without essence")
		data.counters.gearEssence = 1e6
		for _ = 1, 20 do
			ask(world, player, "UpgradeGear", { gearUid = piece })
			data.gold = 1e9
		end
		equal(data.gear[piece].level, 15, "the highest level")

		local before = count(data.gear)
		equal(ask(world, player, "FuseGear", { gearUids = { piece, piece, piece } }).ok, false, "fusing one piece with itself")
		equal(ask(world, player, "FuseGear", { gearUids = { piece, theirs, theirs } }).ok, false, "fusing someone else's pieces")
		equal(ask(world, player, "FuseGear", { gearUids = piece }).ok, false, "fusing something that isn't a list")
		equal(count(data.gear), before, "pieces after failed fuses")

		local essence = data.counters.gearEssence
		equal(ask(world, player, "SalvageGear", { gearUid = piece }).ok, true, "salvaging")
		local gained = data.counters.gearEssence - essence
		equal(ask(world, player, "SalvageGear", { gearUid = piece }).ok, false, "salvaging again")
		equal(data.counters.gearEssence - essence, gained, "essence from one piece")
		equal(data.dragons[two].gear[slot], nil, "the slot of a salvaged piece")
		equal(count(m.Data.getData(other).gear), 1, "the other player's gear")
		noErrors(world)
	end)

	test("three pieces fuse into one of the next rarity, even when worn or with a full bag", function()
		local world, m = server()
		local player = join(world, "Smith")
		local data = m.Data.getData(player)
		local Config = world.module("ReplicatedStorage", "Shared", "Config", "Gear")
		local slot = Config.SlotOrder[1]
		local pieces = {}
		for i = 1, 3 do
			pieces[i] = m.Gear.give(player, "Common", "Test", slot)
		end
		while m.Gear.give(player, "Common", "Test") do
		end
		equal(count(data.gear), Config.MAX_STORED, "a full bag")
		ask(world, player, "EquipGear", { dragonUid = data.team[1], gearUid = pieces[1] })
		equal(ask(world, player, "FuseGear", { gearUids = pieces }).ok, true, "fusing")
		equal(count(data.gear), Config.MAX_STORED - 2, "pieces after fusing")
		equal(data.dragons[data.team[1]].gear[slot], nil, "the slot of a fused piece")
		local uncommon = 0
		for _, item in data.gear do
			if item.rarity == "Uncommon" and item.slot == slot then
				uncommon += 1
			end
		end
		equal(uncommon, 1, "new pieces")
		noErrors(world)
	end)

	test("fusing takes the three listed pieces and nothing hidden next to them", function()
		local world, m = server()
		local player = join(world, "Tester")
		local data = m.Data.getData(player)
		local slot = world.module("ReplicatedStorage", "Shared", "Config", "Gear").SlotOrder[1]
		local request: { [any]: string } = {}
		for i = 1, 3 do
			request[i] = m.Gear.give(player, "Common", "Test", slot)
		end
		request.extra = m.Gear.give(player, "Common", "Test", slot)
		equal(m.Gear.fuse(player, request), true, "fusing")
		assert(data.gear[request.extra], "the piece hidden in the request is gone")
		equal(count(data.gear), 2, "pieces left")
		noErrors(world)
	end)

	test("the first level can be bought between waves 3 and 6, with every starter", function()
		for _, starter in { "Ember", "Frostnip", "Sproutwing" } do
			local world, m = server()
			local player = join(world, "Learner")
			equal(ask(world, player, "ChooseStarter", { dragonId = starter }).ok, true, starter)
			local data = m.Data.getData(player)
			assert(
				world.advanceUntil(function()
					return m.Roster.levelAllPreview(data).levels > 0
				end, 300),
				`{starter}: no level to buy after 5 minutes, at wave {data.wave}`
			)
			assert(data.wave >= 3 and data.wave <= 6, `{starter}: the first level opened at wave {data.wave}`)
			noErrors(world)
		end
	end)

	test("the Mythic gift joins a full squad at the player's level, and keeps the only tank and healer", function()
		local world, m = server()
		local player = join(world, "Learner")
		ask(world, player, "ChooseStarter", { dragonId = "Ember" })
		local data = m.Data.getData(player)
		m.Roster.grantDragons(player, { "Cinderpup", "Mossling", "Clovertail" }, "Test")
		local all = {}
		for uid in data.dragons do
			table.insert(all, uid)
		end
		equal(ask(world, player, "SetTeam", { team = all }).ok, true, "a full squad")
		data.level = 7
		local Dragons = world.module("ReplicatedStorage", "Shared", "Config", "Dragons")
		local function having(role: string): number
			local n = 0
			for _, uid in data.team do
				n += if Dragons.List[data.dragons[uid].id].role == role then 1 else 0
			end
			return n
		end
		local tanks, healers = having("Guardian"), having("Mystic")
		m.Roster.giveEgg(player, "Mythic", 1, "Tutorial", "Pyrecrest", true)
		world.advance(3)
		local mythic
		for uid, dragon in data.dragons do
			mythic = if dragon.id == "Pyrecrest" then uid else mythic
		end
		assert(mythic and table.find(data.team, mythic), "the Mythic is not in the squad")
		equal(#data.team, 4, "squad size")
		equal(data.dragons[mythic].level, 7, "its level")
		equal(count(data.dragons), 5, "dragons owned")
		assert(having("Guardian") >= math.min(tanks, 1) and having("Mystic") >= math.min(healers, 1), "the only tank or healer left the squad")
		noErrors(world)
	end)

	test("squad swaps: one for one, never a stranger's dragon or the same one twice", function()
		local world, m = server()
		local player, other = join(world, "Tester"), join(world, "Other")
		for _, who in { player, other } do
			ask(world, who, "ChooseStarter", { dragonId = "Ember" })
		end
		local data, theirs = m.Data.getData(player), m.Data.getData(other)
		m.Roster.grantDragons(player, { "Cinderpup", "Mossling" }, "Test")
		local first = data.counters.starterUid
		equal(ask(world, player, "SetTeam", { team = { first } }).ok, true, "a squad of one")
		local rest = {}
		for uid in data.dragons do
			if uid ~= first then
				table.insert(rest, uid)
			end
		end
		local function swap(out: any, into: any): any
			return ask(world, player, "SwapSquad", { outUid = out, inUid = into })
		end
		equal(swap(first, theirs.team[1]).ok, false, "someone else's dragon")
		equal(swap(first, first).ok, false, "a dragon with itself")
		equal(swap(rest[1], rest[2]).ok, false, "out of the squad without being in it")
		equal(swap(first, nil).ok, false, "nothing")
		equal(swap({}, 5).ok, false, "junk")
		equal(ask(world, player, "SwapSquad", "x").ok, false, "a request that isn't a table")
		equal(data.team[1], first, "the squad after refused swaps")
		equal(swap(first, rest[1]).ok, true, "a good swap")
		equal(data.team[1], rest[1], "who took the place")
		equal(ask(world, player, "SetTeam", { team = { rest[1], rest[2] } }).ok, true, "a squad of two")
		equal(swap(rest[1], rest[2]).ok, true, "swapping places")
		equal(table.concat(data.team, ","), rest[2] .. "," .. rest[1], "the order")
		noErrors(world)
	end)

	test("placing an egg without naming one starts the quickest, and junk is refused", function()
		local world, m = server()
		local player = join(world, "Tester")
		local data = m.Data.getData(player)
		data.eggs, data.nests = {}, {}
		equal(ask(world, player, "PlaceEgg", {}).ok, false, "no eggs at all")
		m.Roster.giveEgg(player, "Epic", 1, "Test")
		local quick = m.Roster.giveEgg(player, "Common", 1, "Test")
		m.Roster.giveEgg(player, "Rare", 1, "Test")
		for _, bad in { 5, true, {} } :: { any } do
			equal(ask(world, player, "PlaceEgg", { eggUid = bad }).ok, false, "a junk egg")
		end
		equal(ask(world, player, "PlaceEgg", {}).ok, true, "placing")
		equal(data.nests[1].eggUid, quick, "the egg in the nest")
		noErrors(world)
	end)
end
