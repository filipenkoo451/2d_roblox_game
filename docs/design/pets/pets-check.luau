--!strict
-- Checks the pet numbers and prints the tables in pets.md.
-- Run from the repo root: lune run docs/design/pets/pets-check

local Pets = (require)("../../../src/shared/Config/Pets")

local POWER_LIMIT = 1.75 -- damage from the best possible three pets
local KILLS_PER_HOUR = 2300 -- docs/design/monetization/progression.md

-- The table is complete and the odds add up.
local total = 0
local count: { [string]: number } = {}
local ids: { [string]: boolean } = {}
for _, rarity in Pets.RARITIES do
	total += Pets.WEIGHTS[rarity]
	count[rarity] = 0
end
assert(total == Pets.TOTAL_WEIGHT, `weights add up to {total}`)
for _, pet in Pets.List do
	assert(not ids[pet.id], `{pet.id} is listed twice`)
	ids[pet.id] = true
	count[pet.rarity] += 1
	for _, golden in { false, true } do
		assert(#Pets.buffText(pet, golden) <= 16, `{pet.id}: buff text is too long`)
	end
end
for rarity, pets in count do
	assert(pets > 0, `no {rarity} pet`)
end

-- Rolled rarities match the shown odds.
local ROLLS = 1_000_000
math.randomseed(7)
local rolled: { [string]: number } = {}
for _ = 1, ROLLS do
	local pet = Pets.roll(math.random(), math.random())
	rolled[pet.rarity] = (rolled[pet.rarity] or 0) + 1
end
for _, entry in Pets.odds() do
	local expected = entry.chance * ROLLS
	local got = rolled[entry.rarity] or 0
	assert(math.abs(got - expected) < 5 * math.sqrt(expected), `{entry.rarity}: rolled {got}, expected {expected}`)
end
-- The smallest and biggest possible rolls still give a pet.
Pets.roll(0, 0)
Pets.roll(1 - 2 ^ -53, 1 - 2 ^ -53)

-- The best three pets for each buff. Damage is Power times AttackSpeed.
local best = { Damage = 1, Gold = 1, EggFind = 1 }
local list = Pets.List
for a = 1, #list do
	for b = a + 1, #list do
		for c = b + 1, #list do
			local buffs = Pets.teamBuffs({
				{ id = list[a].id, golden = true },
				{ id = list[b].id, golden = true },
				{ id = list[c].id, golden = true },
			})
			best.Damage = math.max(best.Damage, buffs.Power * buffs.AttackSpeed)
			best.Gold = math.max(best.Gold, buffs.Gold)
			best.EggFind = math.max(best.EggFind, buffs.EggFind)
		end
	end
end
assert(best.Damage <= POWER_LIMIT, `best pets give {best.Damage}x damage`)
assert(Pets.teamBuffs({ { id = "CosmicWyvern", golden = true }, { id = "CosmicWyvern", golden = false } }).Power == 1.3, "a pet counted twice")
print(string.format("Best three golden pets: %.2fx damage, or %.2fx Gold, or %.2fx egg find", best.Damage, best.Gold, best.EggFind))

-- Days until the first pet of a rarity, on average. Hours are at 1x speed (2x play counts double, offline 0.25).
print("\nplayer    gold on eggs  eggs/day  Legendary  Mythic  Secret")
for _, player in { { "casual", 0.5 * 2 + 2 }, { "regular", 1.5 * 2 + 2 }, { "hardcore", 4 * 2 + 2 } } do
	for _, share in { 0.2, 1 } do
		local eggs = (player[2] :: number) * KILLS_PER_HOUR * share / Pets.EGG_COST_KILLS
		local function days(rarity: string): number
			return Pets.TOTAL_WEIGHT / Pets.WEIGHTS[rarity] / eggs
		end
		print(string.format("%-9s %11d%% %9.0f %10.1f %7.0f %7.0f", player[1] :: string, share * 100, eggs, days("Legendary"), days("Mythic"), days("Secret")))
	end
end
print("\nPets: all checks passed")
