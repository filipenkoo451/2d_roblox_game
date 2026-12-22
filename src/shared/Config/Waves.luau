--!strict
-- What each wave is made of, and what enemies drop.
-- Drop odds are the real ones: the server rolls with these tables and the Codex
-- shows them through the same functions.

local Enemies = require(script.Parent:WaitForChild("Enemies"))
local Bosses = require(script.Parent:WaitForChild("Bosses"))

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic"
export type Odds = { [Rarity]: number } -- percent, adds up to 100
export type BossDrop = {
	eggs: number, -- guaranteed eggs
	eggMin: Rarity,
	gear: number, -- guaranteed gear pieces
	gearMin: Rarity,
	fragments: { min: number, max: number }?, -- Secret dragon fragments
	mythicGearChance: number?, -- percent, one extra Mythic piece
}

local Waves = {}

Waves.PER_WORLD = 50
Waves.ELITE_EVERY = 10
Waves.TUTORIAL_BOSS_WAVE = 15 -- world 1, first run only
Waves.SECRET_FROM_WAVE = 41
Waves.SECRET_CHANCE = 0.5 -- percent, rolled after each cleared wave

Waves.RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" } :: { Rarity }

-- Percent chance per mob kill, worlds 1 to 8. Lower in later worlds, where drops are
-- rarer kinds; from the pacing simulation in docs/design/monetization/progression.md.
Waves.EggChances = { 1.5, 1.5, 0.8, 0.5, 0.5, 0.5, 0.5, 0.5 }
Waves.GearChances = { 3, 2, 0.8, 0.3, 0.3, 0.3, 0.3, 0.3 }

-- Old flat chances. Kept until the server rolls with the functions below.
Waves.EGG_CHANCE = 1.5
Waves.GEAR_CHANCE = 3

-- Rarity of a dropped egg or gear piece, by world.
Waves.RarityOdds = {
	{ Common = 65, Uncommon = 25, Rare = 8, Epic = 1.8, Legendary = 0.19, Mythic = 0.01 },
	{ Common = 58, Uncommon = 28, Rare = 11, Epic = 2.7, Legendary = 0.28, Mythic = 0.02 },
	{ Common = 50, Uncommon = 31, Rare = 14.5, Epic = 4.05, Legendary = 0.42, Mythic = 0.03 },
	{ Common = 42, Uncommon = 33, Rare = 18.5, Epic = 5.85, Legendary = 0.6, Mythic = 0.05 },
	{ Common = 34, Uncommon = 34, Rare = 23, Epic = 8.1, Legendary = 0.82, Mythic = 0.08 },
	{ Common = 27, Uncommon = 33, Rare = 28, Epic = 10.8, Legendary = 1.08, Mythic = 0.12 },
	{ Common = 20, Uncommon = 31, Rare = 33, Epic = 14.4, Legendary = 1.43, Mythic = 0.17 },
	{ Common = 14, Uncommon = 28, Rare = 37, Epic = 18.8, Legendary = 1.95, Mythic = 0.25 },
} :: { Odds }

-- Tutorial gives the fixed Mythic egg from the design doc, handed out by the tutorial itself.
Waves.BossDrops = {
	Tutorial = { eggs = 0, eggMin = "Rare", gear = 1, gearMin = "Uncommon" },
	Elite = { eggs = 1, eggMin = "Rare", gear = 1, gearMin = "Uncommon" },
	World = { eggs = 1, eggMin = "Rare", gear = 2, gearMin = "Rare" },
	Secret = {
		eggs = 1,
		eggMin = "Epic",
		gear = 2,
		gearMin = "Epic",
		fragments = { min = 3, max = 5 },
		mythicGearChance = 5,
	},
} :: { [Bosses.Tier]: BossDrop }

-- Percent chance that a mob in this world drops an egg or a gear piece, before the
-- player's own bonuses. The server and the Codex must both use these.
function Waves.eggChance(world: number): number
	return Waves.EggChances[math.clamp(world, 1, #Waves.EggChances)]
end

function Waves.gearChance(world: number): number
	return Waves.GearChances[math.clamp(world, 1, #Waves.GearChances)]
end

-- A world's odds with everything below `min` removed and the rest scaled back to 100%.
function Waves.oddsFor(world: number, min: Rarity?): Odds
	local base = Waves.RarityOdds[world]
	local from = if min then table.find(Waves.RARITIES, min) :: number else 1
	local total = 0
	for i = from, #Waves.RARITIES do
		total += base[Waves.RARITIES[i]]
	end
	local odds: Odds = {}
	for i = from, #Waves.RARITIES do
		local rarity = Waves.RARITIES[i]
		odds[rarity] = base[rarity] / total * 100
	end
	return odds
end

-- `roll` is a random number from 0 up to 1.
function Waves.pickRarity(world: number, roll: number, min: Rarity?): Rarity
	local odds = Waves.oddsFor(world, min)
	local left = roll * 100
	local last: Rarity = Waves.RARITIES[#Waves.RARITIES]
	for _, rarity in Waves.RARITIES do
		local chance = odds[rarity]
		if chance then
			if left < chance then
				return rarity
			end
			left -= chance
			last = rarity
		end
	end
	return last
end

-- The boss on this wave of a world, or nil for a normal wave.
-- Waves past 50 are the endless farm: an elite every 10, the world boss every 50.
function Waves.bossFor(world: number, wave: number, tutorial: boolean?): string?
	if tutorial and world == 1 and wave == Waves.TUTORIAL_BOSS_WAVE then
		return Bosses.forWorld(1, "Tutorial")
	elseif wave % Waves.PER_WORLD == 0 then
		return Bosses.forWorld(world, "World")
	elseif wave % Waves.ELITE_EVERY == 0 then
		return Bosses.forWorld(world, "Elite")
	end
	return nil
end

local mobsByWorld: { { string } } = {}
for id, mob in Enemies.Mobs do
	local list = mobsByWorld[mob.world] or {}
	mobsByWorld[mob.world] = list
	table.insert(list, id)
end
for _, list in mobsByWorld do
	table.sort(list) -- fixed order, so the same rolls always give the same wave
end

-- Mob ids for a normal wave. `random` returns a number from 0 up to 1.
function Waves.mobsFor(world: number, wave: number, count: number, random: () -> number): { string }
	local pool, total = {}, 0
	for _, id in mobsByWorld[world] do
		local role = Enemies.statsOf(id)
		if wave >= role.minWave then
			table.insert(pool, id)
			total += role.weight
		end
	end
	local picked = {}
	for i = 1, count do
		local left = random() * total
		picked[i] = pool[#pool]
		for _, id in pool do
			left -= Enemies.statsOf(id).weight
			if left < 0 then
				picked[i] = id
				break
			end
		end
	end
	return picked
end

return Waves
