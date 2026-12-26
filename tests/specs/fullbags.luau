--!strict
-- Full bags (launch check): an idle player filled the egg bag in about 1 h 40 min and the
-- gear bag in under 4 hours, and from then on every find vanished, Mythics too. Now a find
-- makes room: the weakest spare piece becomes Essence and the lowest spare egg becomes a
-- little Gold, or the find itself does when it is no better. Worn gear, gifts, fixed eggs
-- and rewards are never touched, and the player is told once.

local FakeRoblox = require("../lib/FakeRoblox")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors

local function server()
	local world = FakeRoblox.start(1)
	return world,
		{
			Roster = world.module("ServerScriptService", "Server", "Dragons", "Roster"),
			Gear = world.module("ServerScriptService", "Server", "Gear", "GearService"),
			Data = world.module("ServerScriptService", "Server", "Data", "DataService"),
			GearConfig = world.module("ReplicatedStorage", "Shared", "Config", "Gear"),
			Waves = world.module("ReplicatedStorage", "Shared", "Config", "Waves"),
			Combat = world.module("ReplicatedStorage", "Shared", "CombatConfig"),
		}
end

local function join(world, name: string): any
	local player = world.join(name)
	world.send(player, "CombatEvent", "Ready")
	world.advance(2)
	world.advance(0.3)
	world.invoke(player, "CollectionRequest", "ChooseStarter", { dragonId = "Ember" })
	return player
end

local function count(list): number
	local n = 0
	for _ in list do
		n += 1
	end
	return n
end

local function notices(world, player, bag: string): number
	local n = 0
	for _, event in world.eventsOf("BagFull", player) do
		if event.data and event.data.bag == bag then
			n += 1
		end
	end
	return n
end

return function()
	test("Full gear bag: the weakest spare piece becomes Essence, worn and gift gear stay", function()
		local world, m = server()
		local player = join(world, "GearHoarder")
		local data = m.Data.getData(player)
		local starter = next(data.dragons)
		local worn = m.Gear.give(player, "Common", "Wave", "Saddle") -- worn: never touched
		data.dragons[starter].gear.Saddle = worn
		local gift = m.Gear.give(player, "Common", "Tutorial", "Helm") -- a gift: never touched
		local spare = m.Gear.give(player, "Common", "Wave", "Helm") -- the weakest spare piece
		local upgraded = m.Gear.give(player, "Common", "Wave", "Helm")
		data.gear[upgraded].level = 3 -- same rarity but upgraded, so stronger than `spare`
		while count(data.gear) < m.GearConfig.MAX_STORED do
			assert(m.Gear.give(player, "Epic", "Test"), "couldn't fill the bag")
		end
		equal(m.Gear.give(player, "Epic", "Test"), nil, "a non-find still finds no room")
		equal(m.Gear.give(player, "Rare", "Codex"), nil, "a reward still waits")

		local essence = data.counters.gearEssence or 0
		local rare = m.Gear.give(player, "Rare", "Wave")
		assert(rare and data.gear[rare], "the Rare find is kept")
		equal(data.gear[spare], nil, "the weakest spare piece made room")
		equal(data.counters.gearEssence, essence + m.Gear.salvageValue({ rarity = "Common", level = 0 }), "it became Essence")
		equal(count(data.gear), m.GearConfig.MAX_STORED, "the bag stays at its size")

		-- Next weakest spare is the upgraded Common: a plain Common find is weaker, so it goes.
		essence = data.counters.gearEssence
		equal(m.Gear.give(player, "Common", "Wave", "Helm"), nil, "a weaker find becomes Essence itself")
		equal(data.counters.gearEssence, essence + m.Gear.salvageValue({ rarity = "Common", level = 0 }), "the find's Essence")
		assert(data.gear[upgraded], "the upgraded piece stays")
		assert(data.gear[worn] and data.gear[gift], "worn and gift gear are never touched")

		-- With nothing spare left, a find becomes Essence and nothing is lost.
		data.gear[upgraded].source = "Fuse"
		data.gear[rare].source = "Fuse"
		essence = data.counters.gearEssence
		equal(m.Gear.give(player, "Mythic", "Boss"), nil, "no spare piece: the find becomes Essence")
		assert(data.counters.gearEssence > essence, "Mythic Essence paid")

		equal(notices(world, player, "gear"), 1, "the player is told once")
		world.advance(0.3)
		local state = world.invoke(player, "CollectionRequest", "GetState").state
		equal(state.gearFull, true, "the menus can show FULL")
		noErrors(world)
	end)

	test("Full egg bag: the lowest spare egg is paid out in Gold, gifts and fixed eggs stay", function()
		local world, m = server()
		local player = join(world, "EggHoarder")
		local data = m.Data.getData(player)
		data.bestWave = 50
		local gift = m.Roster.giveEgg(player, "Common", 1, "Tutorial") -- a gift (may sit in a nest)
		local fixed = m.Roster.giveEgg(player, "Common", 1, "Test", "Cinderpup")
		local spare = m.Roster.giveEgg(player, "Uncommon", 1, "Wave")
		while count(data.eggs) < m.Roster.MAX_STORED_EGGS do
			assert(m.Roster.giveEgg(player, "Epic", 1, "Test"), "couldn't fill the bag")
		end
		equal(m.Roster.giveEgg(player, "Rare", 1, "DailyQuest"), nil, "a reward still waits")
		equal(m.Roster.giveEgg(player, "Rare", 1, "Wave", "Cinderpup"), nil, "a fixed egg still waits")

		local perSecond = m.Combat.offlineGoldPerSecond(50) / m.Combat.Offline.efficiency
		local function pay(rarity: string): number
			return math.floor(perSecond * 60 * (m.Waves.FullEggBag.goldSeconds[rarity] / 60))
		end
		local gold = data.gold
		local rare = m.Roster.giveEgg(player, "Rare", 1, "Wave")
		assert(rare and data.eggs[rare], "the Rare find is kept")
		equal(data.eggs[spare], nil, "the lowest spare egg made room")
		equal(data.gold, gold + pay("Uncommon"), "it was paid out in Gold")
		assert(pay("Uncommon") > 0 and pay("Uncommon") < perSecond * 60, "a little Gold, under a minute's worth")
		equal(count(data.eggs), m.Roster.MAX_STORED_EGGS, "the bag stays at its size")

		gold = data.gold
		equal(m.Roster.giveEgg(player, "Common", 1, "Wave"), nil, "a lower find is paid out itself")
		equal(data.gold, gold + pay("Common"), "the find's Gold")
		assert(data.eggs[rare], "the Rare egg stays")
		assert(data.eggs[gift] and data.eggs[fixed], "gift and fixed eggs are never touched")

		equal(notices(world, player, "eggs"), 1, "the player is told once")
		world.advance(0.3)
		local state = world.invoke(player, "CollectionRequest", "GetState").state
		equal(state.eggsFull, true, "the menus can show FULL")
		equal(state.gearFull, false, "the gear bag isn't full")
		noErrors(world)
	end)
	test("Full bags and rewards: a reward makes room from a lower spare, else it waits", function()
		local world, m = server()
		local player = join(world, "Claimer")
		local data = m.Data.getData(player)
		data.bestWave = 20
		local spare = m.Roster.giveEgg(player, "Rare", 1, "Wave")
		while count(data.eggs) < m.Roster.MAX_STORED_EGGS do
			assert(m.Roster.giveEgg(player, "Epic", 1, "Test"), "couldn't fill the egg bag")
		end
		equal(m.Roster.makeEggRoom(player, "Common"), false, "a Common reward never costs a Rare egg")
		assert(data.eggs[spare], "the Rare egg stays")
		local gold = data.gold
		equal(m.Roster.makeEggRoom(player, "Epic"), true, "an Epic reward makes room")
		equal(data.eggs[spare], nil, "from the Rare spare egg")
		assert(data.gold > gold, "paid out in Gold")
		assert(m.Roster.giveEgg(player, "Epic", 1, "DailyQuest"), "the reward egg fits")

		local piece = m.Gear.give(player, "Rare", "Wave")
		while count(data.gear) < m.GearConfig.MAX_STORED do
			assert(m.Gear.give(player, "Epic", "Test"), "couldn't fill the gear bag")
		end
		equal(m.Gear.makeRoom(player, "Uncommon"), false, "an Uncommon reward never costs a Rare piece")
		local essence = data.counters.gearEssence or 0
		equal(m.Gear.makeRoom(player, "Rare"), true, "a Rare reward makes room")
		equal(data.gear[piece], nil, "from the Rare spare piece")
		assert(data.counters.gearEssence > essence, "it became Essence")
		noErrors(world)
	end)
end