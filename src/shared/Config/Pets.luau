--!strict
-- Pets: small companions that buff the whole squad. Hatched from pet eggs bought with Gold.
-- The server rolls with WEIGHTS and the UI shows odds made from the same table.
-- Owned by Maps. Why the numbers look like this: docs/design/pets/pets.md.

export type Buff = "Power" | "AttackSpeed" | "Gold" | "EggFind"

export type Pet = {
	id: string,
	name: string,
	rarity: string,
	buff: Buff,
	blurb: string,
	cell: number, -- place in the sprite sheet, 1 to 16, left to right and top to bottom
	size: number, -- the pet fits in a square this big, at the bottom middle of its cell
}

export type Equipped = { id: string, golden: boolean }

local Pets = {}

Pets.RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" } :: { string }

-- Chance per pet egg. 1 = 0.01%, and they add up to TOTAL_WEIGHT.
Pets.TOTAL_WEIGHT = 10000
Pets.WEIGHTS = {
	Common = 5500,
	Uncommon = 2700,
	Rare = 1200,
	Epic = 440,
	Legendary = 125,
	Mythic = 30,
	Secret = 5,
} :: { [string]: number }

-- Buff in percent. Power and AttackSpeed both raise damage, so together they stay small.
Pets.BUFFS = {
	Power = { Common = 2, Uncommon = 3, Rare = 4, Epic = 6, Legendary = 9, Mythic = 13, Secret = 20 },
	AttackSpeed = { Common = 2, Uncommon = 3, Rare = 4, Epic = 6, Legendary = 9, Mythic = 13, Secret = 20 },
	Gold = { Common = 4, Uncommon = 6, Rare = 8, Epic = 12, Legendary = 18, Mythic = 25, Secret = 35 },
	EggFind = { Common = 5, Uncommon = 8, Rare = 11, Epic = 15, Legendary = 22, Mythic = 30, Secret = 40 },
} :: { [string]: { [string]: number } }

Pets.MERGE_COUNT = 5 -- this many of one pet become its golden version
Pets.GOLDEN_MULTIPLIER = 1.5

-- `bestWave` (highest wave reached) that opens each slot: wave 20, then world 1 and world 3 beaten.
-- The Pet Nest opens with the first one.
Pets.SLOT_WAVES = { 20, 51, 151 }

-- A pet egg costs as much Gold as this many normal kills at the player's best wave.
Pets.EGG_COST_KILLS = 700

-- 4 x 4 cells of 128 px, pets facing right, same pixel scale as the dragons. Same layout in
-- both sheets. Pets.frame gives the part to show.
Pets.CELL_SIZE = 128
Pets.SHEET_COLUMNS = 4
Pets.SHEET = "rbxassetid://83256486855324"
Pets.SHEET_GOLDEN = "rbxassetid://129131702051224"

-- Rarer pets are bigger. Must match SIZES in assets/sprites/pets/build_pets.py.
local SMALL, LARGE = 80, 128
local SIZES: { [string]: number } = { LanternMoth = 96 }

local BUFF_TEXT = { Power = "POWER", AttackSpeed = "SPEED", Gold = "GOLD", EggFind = "EGG FIND" }

Pets.List = ({
	{ id = "CloudPuff", name = "Cloud Puff", rarity = "Common", buff = "AttackSpeed", blurb = "Lighter than air, and twice as sleepy." },
	{ id = "CinderKitten", name = "Cinder Kitten", rarity = "Common", buff = "Power", blurb = "Naps in fireplaces. Purrs in sparks." },
	{ id = "BarnOwlet", name = "Barn Owlet", rarity = "Common", buff = "EggFind", blurb = "Knows a good nest when it sees one." },
	{ id = "LeafFairy", name = "Leaf Fairy", rarity = "Uncommon", buff = "Gold", blurb = "Finds coins under every leaf." },
	{ id = "MossWyvern", name = "Moss Wyvern", rarity = "Uncommon", buff = "Power", blurb = "A baby wyvern that thinks it is a bush." },
	{ id = "CrystalBeetle", name = "Crystal Beetle", rarity = "Uncommon", buff = "EggFind", blurb = "Rolls eggs home, very carefully." },
	{ id = "FireSprite", name = "Fire Sprite", rarity = "Rare", buff = "Power", blurb = "One spark is enough to start trouble." },
	{ id = "TideNewt", name = "Tide Newt", rarity = "Rare", buff = "AttackSpeed", blurb = "Rides its own little wave." },
	{ id = "LanternMoth", name = "Lantern Moth", rarity = "Rare", buff = "Gold", blurb = "Its light only falls on treasure." },
	{ id = "FrostFairy", name = "Frost Fairy", rarity = "Epic", buff = "AttackSpeed", blurb = "Skates on air she has just frozen." },
	{ id = "AmethystWyvern", name = "Amethyst Wyvern", rarity = "Epic", buff = "Power", blurb = "Hatched inside a crystal and kept it." },
	{ id = "StormWyvern", name = "Storm Wyvern", rarity = "Legendary", buff = "AttackSpeed", blurb = "The thunder is its heartbeat." },
	{ id = "GildedGryphlet", name = "Gilded Gryphlet", rarity = "Legendary", buff = "Gold", blurb = "Every feather it drops is worth a village." },
	{ id = "PyrePhoenix", name = "Pyre Phoenix", rarity = "Mythic", buff = "Power", blurb = "Has died nine times. Did not enjoy one of them." },
	{ id = "MoonFairyQueen", name = "Moon Fairy Queen", rarity = "Mythic", buff = "EggFind", blurb = "Sings, and lost eggs roll towards her." },
	{ id = "CosmicWyvern", name = "Cosmic Wyvern", rarity = "Secret", buff = "Power", blurb = "The night sky was missing a piece. Here it is." },
} :: { any }) :: { Pet } -- `cell` and `size` are filled in below

local byId: { [string]: Pet } = {}
local byRarity: { [string]: { Pet } } = {}
for cell, pet in Pets.List do
	pet.cell = cell
	pet.size = SIZES[pet.id] or if cell <= 8 then SMALL else LARGE
	byId[pet.id] = pet
	byRarity[pet.rarity] = byRarity[pet.rarity] or {}
	table.insert(byRarity[pet.rarity], pet)
end

function Pets.get(id: string): Pet?
	return byId[id]
end

-- ImageRectOffset and ImageRectSize for a pet, cropped to its own square.
function Pets.frame(pet: Pet): (Vector2, Vector2)
	local column = (pet.cell - 1) % Pets.SHEET_COLUMNS
	local row = (pet.cell - 1) // Pets.SHEET_COLUMNS
	local x = column * Pets.CELL_SIZE + (Pets.CELL_SIZE - pet.size) / 2
	local y = (row + 1) * Pets.CELL_SIZE - pet.size
	return Vector2.new(x, y), Vector2.new(pet.size, pet.size)
end

-- Odds for the pet egg screen, 0 to 1, in rarity order. Pets of one rarity share its chance equally.
function Pets.odds(): { { rarity: string, chance: number } }
	local odds = {}
	for _, rarity in Pets.RARITIES do
		table.insert(odds, { rarity = rarity, chance = Pets.WEIGHTS[rarity] / Pets.TOTAL_WEIGHT })
	end
	return odds
end

-- Server only. Both rolls are random numbers from 0 up to 1.
function Pets.roll(rarityRoll: number, petRoll: number): Pet
	local left = rarityRoll * Pets.TOTAL_WEIGHT
	for _, rarity in Pets.RARITIES do
		left -= Pets.WEIGHTS[rarity]
		if left < 0 then
			local pool = byRarity[rarity]
			return pool[math.floor(petRoll * #pool) + 1]
		end
	end
	error("roll must be below 1")
end

function Pets.slots(bestWave: number): number
	local open = 0
	for _, wave in Pets.SLOT_WAVES do
		if bestWave >= wave then
			open += 1
		end
	end
	return open
end

-- `goldPerKill` is what a normal mob pays at the player's best wave.
function Pets.eggCost(goldPerKill: number): number
	return math.ceil(goldPerKill * Pets.EGG_COST_KILLS)
end

-- One pet's buff in percent.
function Pets.buffPercent(pet: Pet, golden: boolean): number
	return Pets.BUFFS[pet.buff][pet.rarity] * (if golden then Pets.GOLDEN_MULTIPLIER else 1)
end

-- "+13% POWER", for the pet card.
function Pets.buffText(pet: Pet, golden: boolean): string
	return `+{Pets.buffPercent(pet, golden)}% {BUFF_TEXT[pet.buff]}`
end

-- What the equipped pets multiply. Equal buffs add up. The same pet counts once, golden or not.
function Pets.teamBuffs(equipped: { Equipped }): { [Buff]: number }
	local total = { Power = 1, AttackSpeed = 1, Gold = 1, EggFind = 1 } :: { [Buff]: number }
	local seen: { [string]: boolean } = {}
	for _, entry in equipped do
		local pet = byId[entry.id]
		if pet and not seen[entry.id] then
			seen[entry.id] = true
			total[pet.buff] += Pets.buffPercent(pet, entry.golden) / 100
		end
	end
	return total
end

return Pets
