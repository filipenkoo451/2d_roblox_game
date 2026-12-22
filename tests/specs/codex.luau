--!strict
-- The Codex: what counts as collected, and rewards paid once per world.

local FakeRoblox = require("../lib/FakeRoblox")
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors
local ask = Player.ask

local function collector(cloud: any?): (any, any, any, any, any)
	local world, m = Player.server(cloud)
	local player = Player.join(world, "Collector")
	ask(world, player, "ChooseStarter", { dragonId = "Emberling" })
	local config = world.module("ReplicatedStorage", "Shared", "Config", "Codex")
	return world, m, player, m.Data.getData(player), config
end

local function claim(world: any, player: any, kind: any, tier: any, target: any?): any
	return ask(world, player, "ClaimCodex", { world = target or 1, kind = kind, tier = tier })
end

local function size(list: any): number
	local n = 0
	for _ in list do
		n += 1
	end
	return n
end

local function book(world: any, player: any): any
	return ask(world, player, "GetState").state.codex
end

return function()
	test("junk Codex claims are refused and give nothing", function()
		local world, _, player, data = collector()
		local gems = player:GetAttribute("Gems")
		for _, bad in { 0, 9, -1, 1.5, math.huge, 0 / 0, "1", {} } :: { any } do
			equal(claim(world, player, "dragons", "half", bad).ok, false, `world {bad}`)
		end
		equal(claim(world, player, "claimed", "half").ok, false, "a kind that isn't there")
		equal(claim(world, player, "dragons", "all").ok, false, "a tier that isn't there")
		equal(ask(world, player, "ClaimCodex", "x").ok, false, "a request that isn't a table")
		equal(claim(world, player, "dragons", "half").error, "NotDone", "too early")
		equal(player:GetAttribute("Gems"), gems, "gems")
		equal(size(data.codex.claimed), 0, "claims")
		noErrors(world)
	end)

	test("collecting a world's dragons pays half and full once each", function()
		local world, m, player, data, config = collector()
		m.Roster.grantDragons(player, config.dragonsOf(1), "Test")
		local dragons = book(world, player).worlds[1].dragons
		equal(dragons.have, dragons.total, "dragons collected")
		equal(dragons.total, #config.dragonsOf(1) + 1, "only the chosen starter counts")
		local gems, eggs = player:GetAttribute("Gems"), size(data.eggs)
		for _, tier in { "half", "full" } do
			equal(claim(world, player, "dragons", tier).ok, true, tier)
			equal(claim(world, player, "dragons", tier).error, "AlreadyClaimed", `{tier} again`)
		end
		local rewards = config.Rewards.dragons
		equal(player:GetAttribute("Gems") - gems, rewards.half.gems + rewards.full.gems, "gems paid")
		equal(size(data.eggs), eggs + 1, "eggs")
		equal(claim(world, player, "dragons", "half", 2).error, "NotDone", "another world")
		noErrors(world)
	end)

	test("gear stays collected after salvaging, and a full bag never eats the reward", function()
		local world, m, player, data, config = collector()
		for _, key in config.gearOf(1) do
			local uid = m.Gear.give(player, "Common", "Test", key:split(":")[2], 1)
			world.advance(0.5)
			m.Roster.push(player)
			equal(ask(world, player, "SalvageGear", { gearUid = uid }).ok, true, `salvaging {key}`)
		end
		equal(book(world, player).worlds[1].gear.have, #config.gearOf(1), "pieces collected")
		while size(data.gear) < 150 do
			assert(m.Gear.give(player, "Common", "Test", nil, 1), "couldn't fill the bag")
		end
		local refused = claim(world, player, "gear", "full")
		equal(refused.error, "Full", "claiming with a full bag")
		data.gear[(next(data.gear))] = nil
		equal(claim(world, player, "gear", "full").ok, true, "claiming with room")
		local set = world.module("ReplicatedStorage", "Shared", "Config", "Worlds").List[1].gearSet
		local found = false
		for _, item in data.gear do
			found = found or (item.source == "Codex" and item.rarity == config.Rewards.gear.full.gear and item.set == set)
		end
		equal(found, true, "a piece of the world's set")
		noErrors(world)
	end)

	test("claims are remembered after a rejoin", function()
		local cloud = FakeRoblox.newCloud()
		local world, m, player, _, config = collector(cloud)
		m.Roster.grantDragons(player, config.dragonsOf(1), "Test")
		equal(claim(world, player, "dragons", "half").ok, true, "the claim")
		world.leave(player)
		world.advance(10)
		local again = Player.join(world, "Collector")
		equal(claim(world, again, "dragons", "half").error, "AlreadyClaimed", "claiming after a rejoin")
		noErrors(world)
	end)
end
