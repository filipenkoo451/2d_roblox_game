--!strict
-- The Summon Altar holds every world's egg dragons, not only World 1's (launch check):
-- before this its only Mythic was Pyrecrest, which wave 15 gives everyone, so the
-- 300-summon guarantee and the Star Dust Mythic choice only ever gave copies.

local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal = Suite.test, Suite.equal

return function()
	test("Summon pool: every world's egg dragons, odds shown match odds rolled", function()
		local world = Player.server()
		local Roster = world.module("ServerScriptService", "Server", "Dragons", "Roster")
		local Summon = world.module("ServerScriptService", "Server", "Monetization", "Summon")
		local Wallet = world.module("ServerScriptService", "Server", "Monetization", "Wallet")
		local Dragons = world.module("ReplicatedStorage", "Shared", "Config", "Dragons")
		local Worlds = world.module("ReplicatedStorage", "Shared", "Config", "Worlds")
		local Summons = world.module("ReplicatedStorage", "Shared", "Config", "Summons")
		local banner = Summons.Banners.Standard
		local pool = Roster.getPool("Standard")

		equal(Summon.problem(Summons, banner, pool), nil, "the banner stays open")
		equal(#pool.Mythic, #Worlds.List, "one Mythic per world")
		assert(table.find(pool.Mythic, "Pyrecrest") and table.find(pool.Mythic, "Constellith"), "World 1 and World 8 Mythics")
		equal(#pool.Secret, 1, "Secret dragons come from secret bosses")
		equal(pool.Secret[1], "Goldenroot", "only World 1's Secret, as before")
		for rarity, ids in pool do
			for _, id in ids do
				local d = Dragons.List[id]
				assert(d and d.rarity == rarity, `{id} is in the {rarity} pool`)
				assert(d.world >= 1, `{id} is a season, event or starter dragon`)
			end
		end
		for _, rarity in Dragons.RarityOrder do
			if rarity ~= "Secret" then
				local want = 0
				for w = 1, #Worlds.List do
					want += #Dragons.pool(w, rarity)
				end
				equal(#pool[rarity], want, `every world's {rarity} dragons`)
			end
		end

		-- Shown odds: each dragon an equal share of its rarity, adding up to the rarity's odds.
		local data = Wallet.of({})
		local rarityOdds = Summon.rarityOdds(Summons, banner, nil)
		local shown: { [string]: number } = {}
		local sums: { [string]: number } = {}
		for _, entry in Summon.dragonOdds(Summons, "Standard", banner, pool, data, nil) do
			shown[entry.dragonId] = entry.percent
			sums[entry.rarity] = (sums[entry.rarity] or 0) + entry.percent
		end
		for rarity, ids in pool do
			assert(math.abs((sums[rarity] or 0) - rarityOdds[rarity]) < 1e-9, `{rarity} odds add up`)
			for _, id in ids do
				assert(math.abs(shown[id] - rarityOdds[rarity] / #ids) < 1e-9, `{id} has an equal share`)
			end
		end

		-- Rolled: a Mythic roll picks uniformly from the same list the odds show.
		local mythicRoll = 0
		for _, rarity in Summons.RARITIES do
			mythicRoll += banner.weights[rarity] or 0
			if rarity == "Mythic" then
				break
			end
		end
		local got: { [string]: boolean } = {}
		for i = 1, #pool.Mythic do
			local calls = 0
			local results = Summon.roll(Summons, "Standard", banner, pool, data, 1, function(_lo: number, _hi: number): number
				calls += 1
				return if calls == 1 then mythicRoll else i
			end)
			equal(results[1].rarity, "Mythic", "rolled a Mythic")
			got[results[1].dragonId] = true
		end
		for _, id in pool.Mythic do
			assert(got[id], `{id} can be rolled`)
			assert(shown[id] and shown[id] > 0, `{id} is shown`)
		end
	end)
end
