--!strict
-- The odds players see must be the odds the server rolls, and the enemy tables must be complete.

local FakeRoblox = require("../lib/FakeRoblox")
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, near = Suite.test, Suite.near

return function()
	local world = FakeRoblox.start()
	local function config(name: string): any
		return world.module("ReplicatedStorage", "Shared", "Config", name)
	end
	local Waves, Bosses, Enemies = config("Waves"), config("Bosses"), config("Enemies")

	test("every world's drop odds add up to 100%", function()
		for number, odds in Waves.RarityOdds do
			local total = 0
			for rarity, chance in odds do
				assert(table.find(Waves.RARITIES, rarity) and chance > 0, `world {number}: bad entry {rarity}`)
				total += chance
			end
			near(total, 100, 1e-6, `world {number} total`)
		end
	end)

	test("rolled rarities match the shown odds, including guaranteed minimums", function()
		local ROLLS = 200_000
		for number in Waves.RarityOdds do
			for _, min in { "Common", "Uncommon", "Rare", "Epic" } do
				local counts: { [string]: number } = {}
				for i = 0, ROLLS - 1 do -- evenly spaced rolls, so there is no luck in this test
					local rarity = Waves.pickRarity(number, (i + 0.5) / ROLLS, min)
					counts[rarity] = (counts[rarity] or 0) + 1
				end
				local shown = Waves.oddsFor(number, min)
				for _, rarity in Waves.RARITIES do
					local rolled = (counts[rarity] or 0) / ROLLS * 100
					near(rolled, shown[rarity] or 0, 0.002, `world {number}, at least {min}: {rarity} %`)
				end
			end
		end
	end)

	test("later worlds never have worse odds for Rare and better", function()
		for number = 2, #Waves.RarityOdds do
			for _, rarity in { "Rare", "Epic", "Legendary", "Mythic" } do
				assert(Waves.RarityOdds[number][rarity] > Waves.RarityOdds[number - 1][rarity], `{rarity} in world {number}`)
			end
		end
	end)

	test("every wave of every world can be filled with enemies or a boss", function()
		for number in Waves.RarityOdds do
			for wave = 1, 120 do
				local boss = Waves.bossFor(number, wave)
				if boss then
					assert(Bosses.List[boss], `world {number} wave {wave}: unknown boss {boss}`)
				else
					for _, roll in { 0, 0.5, 0.999999 } do
						local mobs = Waves.mobsFor(number, wave, 6, function()
							return roll
						end)
						assert(#mobs == 6, `world {number} wave {wave}: {#mobs} of 6 mobs`)
						for _, id in mobs do
							assert(Enemies.Mobs[id].world == number, `{id} is not from world {number}`)
							assert(wave >= Enemies.statsOf(id).minWave, `{id} appears too early, at wave {wave}`)
						end
					end
				end
			end
		end
	end)

	test("gear drops come in the slots the Codex shows, in World 1 and World 2", function()
		local server, m = Player.server()
		local player = Player.join(server, "Looter")
		local data = m.Data.getData(player)
		local Gear = server.module("ReplicatedStorage", "Shared", "Config", "Gear")
		local TOTAL = 7000
		for number = 1, 2 do
			local seen: { [string]: number } = {}
			for _ = 1, TOTAL do
				data.gear = {}
				local uid = m.Gear.give(player, "Common", "Wave", nil, number)
				local slot = data.gear[uid].slot
				seen[slot] = (seen[slot] or 0) + 1
			end
			for _, slot in Gear.SlotOrder do
				near((seen[slot] or 0) / TOTAL, Gear.slotChance(number, slot), 0.03, `World {number} {slot}`)
			end
		end
	end)
end
