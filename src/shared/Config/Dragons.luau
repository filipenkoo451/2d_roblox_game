--!strict
-- Every dragon in the game: who it is, and its base numbers at level 1, 0 stars.
-- Owned by the Dragon design area. Logic reads this table; the shape is described
-- in docs/design/dragons/config-shape.md. Looks and sprites:
-- docs/design/dragons/world1-roster.md and assets/sprites/dragons/.

export type Element = "Fire" | "Frost" | "Nature" | "Storm" | "Light" | "Shadow"
export type Role = "Striker" | "Breath" | "Guardian" | "Mystic"
export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Secret"
export type Target = "Single" | "AOE" | "Heal" | "Shield"

export type Ultimate = {
	name: string, -- shown in the skill banner, upper case
	target: Target,
	multiplier: number, -- x Power for damage, x max HP of the healed dragon for Heal/Shield
}

export type Dragon = {
	id: string, -- key in Dragons.List and SpriteSheets
	displayName: string,
	rarity: Rarity,
	element: Element,
	role: Role,
	world: number, -- egg pool it drops in; 0 = starter only
	color: Color3, -- banner and placeholder colour
	baseHp: number, -- before the rarity multiplier
	basePower: number,
	attackInterval: number, -- seconds
	ultimate: Ultimate,
}

export type RarityInfo = { statMultiplier: number, gearSlots: number, hatchSeconds: number }

local Dragons = {}

-- Design doc, section 4.1.
Dragons.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }

local rarityTable: { [Rarity]: RarityInfo } = {
	Common = { statMultiplier = 1.0, gearSlots = 1, hatchSeconds = 5 },
	Uncommon = { statMultiplier = 1.3, gearSlots = 1, hatchSeconds = 30 },
	Rare = { statMultiplier = 1.7, gearSlots = 2, hatchSeconds = 5 * 60 },
	Epic = { statMultiplier = 2.3, gearSlots = 3, hatchSeconds = 30 * 60 },
	Legendary = { statMultiplier = 3.2, gearSlots = 5, hatchSeconds = 2 * 3600 },
	Mythic = { statMultiplier = 4.5, gearSlots = 6, hatchSeconds = 6 * 3600 },
	Secret = { statMultiplier = 6.0, gearSlots = 7, hatchSeconds = 12 * 3600 },
}
Dragons.Rarity = rarityTable

-- Design doc, section 4.2: strong +25%, weak -15%.
local strongVs: { [Element]: Element } = {
	Fire = "Nature",
	Nature = "Storm",
	Storm = "Frost",
	Frost = "Fire",
	Light = "Shadow",
	Shadow = "Light",
}
Dragons.ElementStrongVs = strongVs
Dragons.STRONG_BONUS = 1.25
Dragons.WEAK_PENALTY = 0.85

Dragons.StarterIds = { "Ember", "Frostnip", "Sproutwing" }

local function dragon(d: Dragon): Dragon
	return d
end

local list: { [string]: Dragon } = {
	-- Starters (all Rare)
	Ember = dragon({
		id = "Ember",
		displayName = "Emberling",
		rarity = "Rare",
		element = "Fire",
		role = "Striker",
		world = 0,
		color = Color3.fromRGB(220, 60, 40),
		baseHp = 100,
		basePower = 13,
		attackInterval = 0.9,
		ultimate = { name = "MAGMA FANG", target = "Single", multiplier = 8 },
	}),
	Frostnip = dragon({
		id = "Frostnip",
		displayName = "Frostnip",
		rarity = "Rare",
		element = "Frost",
		role = "Guardian",
		world = 0,
		color = Color3.fromRGB(130, 200, 255),
		baseHp = 220,
		basePower = 6,
		attackInterval = 1.1,
		ultimate = { name = "GLACIER WALL", target = "Shield", multiplier = 0.4 },
	}),
	Sproutwing = dragon({
		id = "Sproutwing",
		displayName = "Sproutwing",
		rarity = "Rare",
		element = "Nature",
		role = "Mystic",
		world = 0,
		color = Color3.fromRGB(90, 190, 70),
		baseHp = 180, -- raised from 120 (2026-12-22): it died at wave 5; now wave 6 in 2-6 min like the others
		basePower = 11, -- raised from 7: 41 min to the first boss vs 5-8 for other starters
		attackInterval = 1.0,
		ultimate = { name = "BLOSSOM RAIN", target = "Heal", multiplier = 0.35 },
	}),

	-- World 1: Greenvale Meadows (Nature, Fire)
	Mossling = dragon({
		id = "Mossling",
		displayName = "Mossling",
		rarity = "Common",
		element = "Nature",
		role = "Guardian",
		world = 1,
		color = Color3.fromRGB(120, 140, 60),
		baseHp = 210,
		basePower = 5,
		attackInterval = 1.2,
		ultimate = { name = "MOSS BULWARK", target = "Shield", multiplier = 0.3 },
	}),
	Cinderpup = dragon({
		id = "Cinderpup",
		displayName = "Cinderpup",
		rarity = "Common",
		element = "Fire",
		role = "Striker",
		world = 1,
		color = Color3.fromRGB(80, 75, 80),
		baseHp = 95,
		basePower = 12,
		attackInterval = 0.9,
		ultimate = { name = "CINDER POUNCE", target = "Single", multiplier = 7 },
	}),
	Clovertail = dragon({
		id = "Clovertail",
		displayName = "Clovertail",
		rarity = "Uncommon",
		element = "Nature",
		role = "Mystic",
		world = 1,
		color = Color3.fromRGB(140, 220, 180),
		baseHp = 115,
		basePower = 7,
		attackInterval = 1.0,
		ultimate = { name = "LUCKY BREEZE", target = "Heal", multiplier = 0.3 },
	}),
	Hearthscale = dragon({
		id = "Hearthscale",
		displayName = "Hearthscale",
		rarity = "Uncommon",
		element = "Fire",
		role = "Guardian",
		world = 1,
		color = Color3.fromRGB(190, 80, 50),
		baseHp = 230,
		basePower = 6,
		attackInterval = 1.2,
		ultimate = { name = "HEARTH GUARD", target = "Shield", multiplier = 0.35 },
	}),
	Bramblefang = dragon({
		id = "Bramblefang",
		displayName = "Bramblefang",
		rarity = "Rare",
		element = "Nature",
		role = "Striker",
		world = 1,
		color = Color3.fromRGB(40, 90, 50),
		baseHp = 105,
		basePower = 13,
		attackInterval = 0.85,
		ultimate = { name = "THORN LASH", target = "Single", multiplier = 9 },
	}),
	Sunpetal = dragon({
		id = "Sunpetal",
		displayName = "Sunpetal",
		rarity = "Epic",
		element = "Nature",
		role = "Breath",
		world = 1,
		color = Color3.fromRGB(250, 200, 40),
		baseHp = 115,
		basePower = 10,
		attackInterval = 1.1,
		ultimate = { name = "SOLAR BLOOM", target = "AOE", multiplier = 4 },
	}),
	Blazehorn = dragon({
		id = "Blazehorn",
		displayName = "Blazehorn",
		rarity = "Legendary",
		element = "Fire",
		role = "Breath",
		world = 1,
		color = Color3.fromRGB(230, 150, 40),
		baseHp = 125,
		basePower = 11,
		attackInterval = 1.0,
		ultimate = { name = "CROWNFIRE INFERNO", target = "AOE", multiplier = 5 },
	}),
	Pyrecrest = dragon({
		id = "Pyrecrest",
		displayName = "Pyrecrest",
		rarity = "Mythic",
		element = "Fire",
		role = "Mystic",
		world = 1,
		color = Color3.fromRGB(255, 110, 40),
		baseHp = 140,
		basePower = 8,
		attackInterval = 1.0,
		ultimate = { name = "REBIRTH FLAME", target = "Heal", multiplier = 0.5 },
	}),
	Goldenroot = dragon({
		id = "Goldenroot",
		displayName = "Goldenroot",
		rarity = "Secret",
		element = "Nature",
		role = "Breath",
		world = 1,
		color = Color3.fromRGB(240, 200, 60),
		baseHp = 130,
		basePower = 12,
		attackInterval = 1.0,
		ultimate = { name = "GILDED BREATH", target = "AOE", multiplier = 6 },
	}),

	-- World 2: Frostfang Peaks (Frost)
	Snowpuff = dragon({
		id = "Snowpuff",
		displayName = "Snowpuff",
		rarity = "Common",
		element = "Frost",
		role = "Guardian",
		world = 2,
		color = Color3.fromRGB(230, 240, 255),
		baseHp = 215,
		basePower = 5,
		attackInterval = 1.2,
		ultimate = { name = "SNOWDRIFT HUG", target = "Shield", multiplier = 0.3 },
	}),
	Shardling = dragon({
		id = "Shardling",
		displayName = "Shardling",
		rarity = "Common",
		element = "Frost",
		role = "Striker",
		world = 2,
		color = Color3.fromRGB(120, 220, 220),
		baseHp = 95,
		basePower = 12,
		attackInterval = 0.9,
		ultimate = { name = "SHARD POUNCE", target = "Single", multiplier = 7 },
	}),
	Glimmerfrost = dragon({
		id = "Glimmerfrost",
		displayName = "Glimmerfrost",
		rarity = "Uncommon",
		element = "Frost",
		role = "Mystic",
		world = 2,
		color = Color3.fromRGB(210, 190, 255),
		baseHp = 115,
		basePower = 7,
		attackInterval = 1.0,
		ultimate = { name = "AURORA LULLABY", target = "Heal", multiplier = 0.3 },
	}),
	Pinebrace = dragon({
		id = "Pinebrace",
		displayName = "Pinebrace",
		rarity = "Uncommon",
		element = "Nature",
		role = "Guardian",
		world = 2,
		color = Color3.fromRGB(40, 100, 60),
		baseHp = 230,
		basePower = 6,
		attackInterval = 1.2,
		ultimate = { name = "EVERGREEN WALL", target = "Shield", multiplier = 0.35 },
	}),
	Rimeclaw = dragon({
		id = "Rimeclaw",
		displayName = "Rimeclaw",
		rarity = "Rare",
		element = "Frost",
		role = "Striker",
		world = 2,
		color = Color3.fromRGB(110, 150, 200),
		baseHp = 105,
		basePower = 13,
		attackInterval = 0.85,
		ultimate = { name = "GLACIER CLEAVE", target = "Single", multiplier = 9 },
	}),
	Crystalmane = dragon({
		id = "Crystalmane",
		displayName = "Crystalmane",
		rarity = "Epic",
		element = "Frost",
		role = "Breath",
		world = 2,
		color = Color3.fromRGB(150, 200, 255),
		baseHp = 115,
		basePower = 10,
		attackInterval = 1.1,
		ultimate = { name = "DIAMOND DUST", target = "AOE", multiplier = 4 },
	}),
	Glaciarch = dragon({
		id = "Glaciarch",
		displayName = "Glaciarch",
		rarity = "Legendary",
		element = "Frost",
		role = "Guardian",
		world = 2,
		color = Color3.fromRGB(90, 140, 220),
		baseHp = 260,
		basePower = 7,
		attackInterval = 1.15,
		ultimate = { name = "ETERNAL GLACIER", target = "Shield", multiplier = 0.5 },
	}),
	Tempestfang = dragon({
		id = "Tempestfang",
		displayName = "Tempestfang",
		rarity = "Mythic",
		element = "Storm",
		role = "Breath",
		world = 2,
		color = Color3.fromRGB(90, 90, 200),
		baseHp = 125,
		basePower = 12,
		attackInterval = 1.0,
		ultimate = { name = "WHITEOUT TEMPEST", target = "AOE", multiplier = 5.5 },
	}),
	Borealyx = dragon({
		id = "Borealyx",
		displayName = "Borealyx",
		rarity = "Secret",
		element = "Frost",
		role = "Mystic",
		world = 2,
		color = Color3.fromRGB(120, 230, 200),
		baseHp = 140,
		basePower = 9,
		attackInterval = 1.0,
		ultimate = { name = "AURORA VEIL", target = "Heal", multiplier = 0.6 },
	}),

	-- World 3: Emberforge Hell (docs/design/dragons/world3-roster.md)
	Sootling = dragon({
		id = "Sootling",
		displayName = "Sootling",
		rarity = "Common",
		element = "Fire",
		role = "Striker",
		world = 3,
		color = Color3.fromRGB(70, 64, 66),
		baseHp = 95,
		basePower = 12,
		attackInterval = 0.9,
		ultimate = { name = "SOOT SNAP", target = "Single", multiplier = 7 },
	}),
	Rivetpup = dragon({
		id = "Rivetpup",
		displayName = "Rivetpup",
		rarity = "Common",
		element = "Fire",
		role = "Guardian",
		world = 3,
		color = Color3.fromRGB(170, 70, 50),
		baseHp = 220,
		basePower = 5,
		attackInterval = 1.2,
		ultimate = { name = "IRON HUDDLE", target = "Shield", multiplier = 0.3 },
	}),
	Gloomwick = dragon({
		id = "Gloomwick",
		displayName = "Gloomwick",
		rarity = "Uncommon",
		element = "Shadow",
		role = "Mystic",
		world = 3,
		color = Color3.fromRGB(140, 90, 200),
		baseHp = 115,
		basePower = 7,
		attackInterval = 1.0,
		ultimate = { name = "CANDLE VIGIL", target = "Heal", multiplier = 0.3 },
	}),
	Hexhorn = dragon({
		id = "Hexhorn",
		displayName = "Hexhorn",
		rarity = "Uncommon",
		element = "Shadow",
		role = "Striker",
		world = 3,
		color = Color3.fromRGB(60, 40, 80),
		baseHp = 100,
		basePower = 12,
		attackInterval = 0.9,
		ultimate = { name = "HEX RUSH", target = "Single", multiplier = 7.5 },
	}),
	Forgeling = dragon({
		id = "Forgeling",
		displayName = "Forgeling",
		rarity = "Rare",
		element = "Fire",
		role = "Guardian",
		world = 3,
		color = Color3.fromRGB(220, 120, 50),
		baseHp = 240,
		basePower = 6,
		attackInterval = 1.15,
		ultimate = { name = "TEMPERED GUARD", target = "Shield", multiplier = 0.4 },
	}),
	Obsidrake = dragon({
		id = "Obsidrake",
		displayName = "Obsidrake",
		rarity = "Epic",
		element = "Shadow",
		role = "Striker",
		world = 3,
		color = Color3.fromRGB(50, 40, 60),
		baseHp = 105,
		basePower = 15,
		attackInterval = 0.8,
		ultimate = { name = "GLASS FANG", target = "Single", multiplier = 11 },
	}),
	Crucibrax = dragon({
		id = "Crucibrax",
		displayName = "Crucibrax",
		rarity = "Legendary",
		element = "Fire",
		role = "Guardian",
		world = 3,
		color = Color3.fromRGB(110, 90, 70),
		baseHp = 270,
		basePower = 7,
		attackInterval = 1.15,
		ultimate = { name = "FURNACE HEART", target = "Shield", multiplier = 0.5 },
	}),
	Umbravex = dragon({
		id = "Umbravex",
		displayName = "Umbravex",
		rarity = "Mythic",
		element = "Shadow",
		role = "Striker",
		world = 3,
		color = Color3.fromRGB(90, 50, 130),
		baseHp = 115,
		basePower = 17,
		attackInterval = 0.8,
		ultimate = { name = "SIXFOLD ECLIPSE", target = "Single", multiplier = 15 },
	}),
	Vulkarra = dragon({
		id = "Vulkarra",
		displayName = "Vulkarra",
		rarity = "Secret",
		element = "Fire",
		role = "Breath",
		world = 3,
		color = Color3.fromRGB(240, 110, 30),
		baseHp = 130,
		basePower = 13,
		attackInterval = 1.0,
		ultimate = { name = "MAGMA TIDE", target = "AOE", multiplier = 6 },
	}),

	-- World 4: Tidecrown Depths (docs/design/dragons/world4-roster.md)
	Foamfin = dragon({
		id = "Foamfin",
		displayName = "Foamfin",
		rarity = "Common",
		element = "Frost",
		role = "Mystic",
		world = 4,
		color = Color3.fromRGB(110, 200, 170),
		baseHp = 110,
		basePower = 7,
		attackInterval = 1.0,
		ultimate = { name = "BUBBLE MEND", target = "Heal", multiplier = 0.25 },
	}),
	Clamcub = dragon({
		id = "Clamcub",
		displayName = "Clamcub",
		rarity = "Common",
		element = "Frost",
		role = "Guardian",
		world = 4,
		color = Color3.fromRGB(150, 200, 235),
		baseHp = 225,
		basePower = 5,
		attackInterval = 1.2,
		ultimate = { name = "CLAM SHUT", target = "Shield", multiplier = 0.3 },
	}),
	Sparkeel = dragon({
		id = "Sparkeel",
		displayName = "Sparkeel",
		rarity = "Uncommon",
		element = "Storm",
		role = "Striker",
		world = 4,
		color = Color3.fromRGB(40, 70, 140),
		baseHp = 95,
		basePower = 12,
		attackInterval = 0.85,
		ultimate = { name = "VOLT WRIGGLE", target = "Single", multiplier = 7.5 },
	}),
	Coralhorn = dragon({
		id = "Coralhorn",
		displayName = "Coralhorn",
		rarity = "Uncommon",
		element = "Frost",
		role = "Striker",
		world = 4,
		color = Color3.fromRGB(40, 160, 150),
		baseHp = 100,
		basePower = 12,
		attackInterval = 0.9,
		ultimate = { name = "CORAL RAM", target = "Single", multiplier = 7.5 },
	}),
	Pearlwhisk = dragon({
		id = "Pearlwhisk",
		displayName = "Pearlwhisk",
		rarity = "Rare",
		element = "Frost",
		role = "Mystic",
		world = 4,
		color = Color3.fromRGB(190, 240, 235),
		baseHp = 120,
		basePower = 8,
		attackInterval = 1.0,
		ultimate = { name = "PEARL GLOW", target = "Heal", multiplier = 0.35 },
	}),
	Tidelash = dragon({
		id = "Tidelash",
		displayName = "Tidelash",
		rarity = "Epic",
		element = "Storm",
		role = "Striker",
		world = 4,
		color = Color3.fromRGB(50, 110, 170),
		baseHp = 105,
		basePower = 15,
		attackInterval = 0.8,
		ultimate = { name = "RIPTIDE LASH", target = "Single", multiplier = 11 },
	}),
	Reefwarden = dragon({
		id = "Reefwarden",
		displayName = "Reefwarden",
		rarity = "Legendary",
		element = "Frost",
		role = "Guardian",
		world = 4,
		color = Color3.fromRGB(70, 120, 110),
		baseHp = 280,
		basePower = 7,
		attackInterval = 1.2,
		ultimate = { name = "LIVING REEF", target = "Shield", multiplier = 0.5 },
	}),
	Maelstryx = dragon({
		id = "Maelstryx",
		displayName = "Maelstryx",
		rarity = "Mythic",
		element = "Storm",
		role = "Breath",
		world = 4,
		color = Color3.fromRGB(60, 120, 150),
		baseHp = 125,
		basePower = 12,
		attackInterval = 1.0,
		ultimate = { name = "TRIPLE MAELSTROM", target = "AOE", multiplier = 5.5 },
	}),
	Thalassor = dragon({
		id = "Thalassor",
		displayName = "Thalassor",
		rarity = "Secret",
		element = "Storm",
		role = "Striker",
		world = 4,
		color = Color3.fromRGB(30, 40, 70),
		baseHp = 120,
		basePower = 18,
		attackInterval = 0.85,
		ultimate = { name = "LURE AND SNAP", target = "Single", multiplier = 16 },
	}),
}
Dragons.List = list

-- Base stats with the rarity multiplier applied (level 1, 0 stars).
function Dragons.baseStats(id: string): (number, number)
	local d = Dragons.List[id]
	assert(d, "unknown dragon " .. id)
	local m = Dragons.Rarity[d.rarity].statMultiplier
	return math.floor(d.baseHp * m), math.floor(d.basePower * m)
end

function Dragons.elementMultiplier(attacker: Element, defender: Element): number
	if Dragons.ElementStrongVs[attacker] == defender then
		return Dragons.STRONG_BONUS
	elseif Dragons.ElementStrongVs[defender] == attacker then
		return Dragons.WEAK_PENALTY
	end
	return 1
end

-- Ids in one world's egg pool, for one rarity.
function Dragons.pool(world: number, rarity: Rarity): { string }
	local ids = {}
	for id, d in Dragons.List do
		if d.world == world and d.rarity == rarity then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

return Dragons
