--!strict
-- "Equip best" (Shared/BestSquad): which squad it picks, and that the server takes it.

local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal = Suite.test, Suite.equal

return function()
	local world = Player.server()
	local BestSquad = world.module("ReplicatedStorage", "Shared", "BestSquad")
	local Dragons = world.module("ReplicatedStorage", "Shared", "Config", "Dragons")
	local CombatConfig = world.module("ReplicatedStorage", "Shared", "CombatConfig")

	local byRole: { [string]: string } = {} -- one Common dragon of each role, always the same
	local ids: { string } = {}
	for id in Dragons.List do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local def = Dragons.List[id]
		if def.rarity == "Common" and not byRole[def.role] then
			byRole[def.role] = id
		end
	end

	local function card(uid: string, id: string, level: number, stars: number?): any
		local def, stats = Dragons.List[id], CombatConfig.dragonStats(id, level, stars or 0)
		return { uid = uid, art = id, rarity = def.rarity, role = def.role, hp = stats.maxHp, power = stats.power }
	end
	local function has(team: any, uid: string): boolean
		return team ~= nil and table.find(team, uid) ~= nil
	end

	test("equip best fills the squad and puts the tank first", function()
		local dragons = {
			card("s1", byRole.Striker, 20), card("s2", byRole.Striker, 20), card("s3", byRole.Striker, 20),
			card("s4", byRole.Striker, 20), card("g", byRole.Guardian, 20), card("m", byRole.Mystic, 20),
		}
		local team = BestSquad.pick(dragons, {}, { "s1" }, 4)
		equal(#team, 4, "squad size")
		equal(team[1], "g", "first in the squad")
		equal(has(team, "m"), true, "healer in the squad")
		equal(BestSquad.pick(dragons, {}, team, 4), nil, "nothing better after equipping")
	end)

	test("equip best counts level, stars and worn gear", function()
		local function pick(better: any, gear: any?): any
			local dragons = { better }
			for i = 1, 4 do
				table.insert(dragons, card("s" .. i, byRole.Striker, 20))
			end
			return BestSquad.pick(dragons, gear or {}, { "s1", "s2", "s3", "s4" }, 4)
		end
		equal(pick(card("new", byRole.Striker, 20)), nil, "an equal dragon changes nothing")
		equal(has(pick(card("new", byRole.Striker, 25)), "new"), true, "higher level")
		equal(has(pick(card("new", byRole.Striker, 20, 2)), "new"), true, "more stars")
		local helm = { rarity = "Common", wornBy = "new", stats = { Power = 0.3 } }
		equal(has(pick(card("new", byRole.Striker, 20), { helm }), "new"), true, "worn gear")
		equal(pick(card("new", byRole.Striker, 5)), nil, "a weak dragon stays out")
	end)

	test("equip best works with few dragons and stays quick with many", function()
		equal(BestSquad.pick({}, {}, {}, 4), nil, "no dragons")
		equal(#BestSquad.pick({ card("a", byRole.Striker, 1), card("b", byRole.Mystic, 1) }, {}, { "a" }, 4), 2, "two dragons")
		local many = {}
		for i, id in ids do
			table.insert(many, card("d" .. i, id, 1 + i % 60))
		end
		local before = os.clock()
		equal(#BestSquad.pick(many, {}, {}, 4), 4, "a full collection")
		equal(os.clock() - before < 0.1, true, "time to pick")
	end)

	test("the server takes the squad that equip best sends", function()
		local world, server = Player.server()
		local player = Player.join(world, "Tester")
		local data = server.Data.getData(player)
		local start = data.team[1]
		data.dragons.tank = { id = byRole.Guardian, rarity = "Common", stars = 0, level = 1, gear = {}, gotAt = 0 }
		local cards = { card(start, data.dragons[start].id, 1), card("tank", byRole.Guardian, 1) }
		local team = BestSquad.pick(cards, {}, data.team, 4)
		equal(Player.ask(world, player, "SetTeam", { team = team }).ok, true, "answer")
		equal(table.concat(data.team, ","), "tank," .. start, "saved squad")
	end)
end
