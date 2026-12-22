--!strict
-- Dragon gear numbers (design doc section 5). First version written by Logic so the
-- gear system can run; owned by the Dragon design area from here on (retune freely,
-- keep the shape). The server rolls drops and stats with these tables, and the UI
-- shows the same numbers.
--
-- Stats are percentages, so gear stays useful at every wave: "Power" 0.10 = +10% power.

export type Stat = "Health" | "Power" | "Defense" | "AttackSpeed" | "CritChance" | "CritDamage" | "Energy" | "GoldFind" | "GearFind"
export type Slot = "Saddle" | "Armor" | "Helm" | "Claws" | "Tail" | "Wings" | "Charm"

local Gear = {}

-- Slot order: a dragon with N gear slots (Dragons.Rarity[r].gearSlots) uses the first N.
Gear.SlotOrder = { "Saddle", "Armor", "Helm", "Claws", "Tail", "Wings", "Charm" } :: { Slot }

-- Main stats of each slot at Common, level 0. Charm rolls one stat from CharmStats.
Gear.Slots = {
	Saddle = { name = "Saddle", main = { Health = 0.10 } },
	Armor = { name = "Armor", main = { Health = 0.06, Defense = 0.04 } },
	Helm = { name = "Helm", main = { Power = 0.10 } },
	Claws = { name = "Claw Blades", main = { Power = 0.06, CritChance = 0.03 } },
	Tail = { name = "Tail Ornament", main = { AttackSpeed = 0.08 } },
	Wings = { name = "Wing Guards", main = { Energy = 0.10 } },
	Charm = { name = "Charm", main = {} },
} :: { [Slot]: { name: string, main: { [Stat]: number } } }

Gear.CharmStats = { Power = 0.08, Health = 0.08, AttackSpeed = 0.06, Energy = 0.08 } :: { [Stat]: number }

-- Design doc 5.2.
Gear.Rarity = {
	Common = { main = 1.0, bonuses = 0 },
	Uncommon = { main = 1.4, bonuses = 1 },
	Rare = { main = 2.0, bonuses = 1 },
	Epic = { main = 2.8, bonuses = 2 },
	Legendary = { main = 4.0, bonuses = 3 },
	Mythic = { main = 5.5, bonuses = 3 },
	Secret = { main = 7.5, bonuses = 4 },
} :: { [string]: { main: number, bonuses: number } }

-- Bonus stats: [stat] = range at Common; scaled by the gear's main multiplier.
Gear.Bonuses = {
	Power = { 0.02, 0.04 },
	Health = { 0.02, 0.04 },
	AttackSpeed = { 0.01, 0.03 },
	CritChance = { 0.01, 0.02 },
	CritDamage = { 0.05, 0.10 },
	Energy = { 0.02, 0.04 },
	GoldFind = { 0.02, 0.05 },
	GearFind = { 0.02, 0.05 },
} :: { [Stat]: { number } }

-- Attunement (design doc 5.3).
Gear.OVER_RARITY_STRENGTH = 0.6 -- gear rarer than its dragon works at 60%
Gear.MATCHED_BONUS = 1.1 -- same rarity as its dragon: +10%

-- Upgrades (design doc 5.5): up to +15. Main stats grow each level; every bonus
-- grows at +5, +10 and +15.
Gear.MAX_LEVEL = 15
Gear.MAIN_PER_LEVEL = 0.08 -- +8% of the main stat per level
Gear.BONUS_STEP_LEVELS = { 5, 10, 15 }
Gear.BONUS_STEP = 0.25 -- +25% to each bonus at each step

-- Cost of the next level: gold scales with the player's progress wave, essence with rarity.
function Gear.upgradeGold(level: number, rarityIndex: number, wave: number): number
	return math.floor(50 * 1.08 ^ (wave - 1) * (level + 1) * rarityIndex)
end
function Gear.upgradeEssence(level: number, rarityIndex: number): number
	return (level + 1) * rarityIndex
end

-- Essence from salvaging, by rarity index (1 = Common).
function Gear.salvageEssence(rarityIndex: number, level: number): number
	return rarityIndex * 2 + level
end

Gear.FUSE_COUNT = 3 -- three of the same rarity and slot make one of the next rarity
Gear.MAX_STORED = 150

return Gear
