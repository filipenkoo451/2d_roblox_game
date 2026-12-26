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

-- World sets (design doc 5.4): gear drops belong to the set of the world it dropped in
-- (Worlds.List[i].gearSet). Wearing several pieces of one set on a dragon adds these.
-- First version by Logic; the Dragon design area tunes it.
Gear.SetBonuses = {
	{ pieces = 3, stats = { Power = 0.10 }, text = "+10% POWER" },
	{ pieces = 5, stats = { Health = 0.15, AttackSpeed = 0.05 }, text = "+15% HEALTH, +5% SPEED" },
} :: { { pieces: number, stats: { [string]: number }, text: string } }

Gear.FUSE_COUNT = 3 -- three of the same rarity and slot make one of the next rarity
Gear.MAX_STORED = 150

-- Full gear bag (launch check: an idle player filled it in under 4 hours, then lost every
-- find). A found piece then makes room: the weakest spare piece (not worn, from a drop)
-- turns into Essence, or the new piece does if it is no stronger. Salvage values as usual.
Gear.FullBag = {
	-- Finds that make room. Rewards (Codex, World Boss start) check for room and wait.
	makesRoom = { Wave = true, Boss = true, WorldBoss = true },
	-- Pieces that may be turned into Essence. Gifts, fused and rewarded gear never are.
	spare = { Wave = true, Boss = true, WorldBoss = true },
} :: { makesRoom: { [string]: boolean }, spare: { [string]: boolean } }

-- Gear abilities (design doc 5.2 and 5.4). They only work when the gear is not
-- rarer than its dragon. Epic and up: a passive. Legendary and up: an attack of its
-- own on a timer, with the skill banner. Mythic and Secret make both stronger.
--   passive.kind: "BossDamage" (+value dmg vs bosses), "BossGuard" (-value dmg from
--   bosses), or any gear stat name (added to the dragon's stats).
--   active.target: "Single" (front enemy), "AOE" (every enemy), "Shield" (whole squad,
--   value x max HP). `hits` = how many strikes; `energy` = energy to the whole squad.
Gear.ABILITY_FROM = { passive = "Epic", active = "Legendary" }
Gear.AbilityScale = { Epic = 1, Legendary = 1, Mythic = 1.5, Secret = 2.2 } :: { [string]: number }

Gear.Abilities = {
	Saddle = {
		passive = { name = "Sturdy", text = "+10% HEALTH", kind = "Health", value = 0.10 },
		active = { name = "SKY BURNER", text = "FIRE CARPET", target = "AOE", multiplier = 3, cooldown = 20 },
	},
	Armor = {
		passive = { name = "Iron Hide", text = "-10% BOSS HITS", kind = "BossGuard", value = 0.10 },
		active = { name = "BASTION", text = "SQUAD SHIELD", target = "Shield", multiplier = 0.2, cooldown = 16 },
	},
	Helm = {
		passive = { name = "Boss Hunter", text = "+10% VS BOSSES", kind = "BossDamage", value = 0.10 },
		active = { name = "JUDGEMENT RAY", text = "SCREEN BEAM", target = "AOE", multiplier = 2.5, cooldown = 18 },
	},
	Claws = {
		passive = { name = "Keen Edge", text = "+5% CRIT", kind = "CritChance", value = 0.05 },
		active = { name = "LAVA REND", text = "3 SLASHES", target = "Single", multiplier = 1.5, hits = 3, cooldown = 12 },
	},
	Tail = {
		passive = { name = "Swift Tail", text = "+5% ATK SPEED", kind = "AttackSpeed", value = 0.05 },
		active = { name = "UNDERTOW", text = "PULL AND HIT", target = "AOE", multiplier = 1.5, cooldown = 14 },
	},
	Wings = {
		passive = { name = "Tailwind", text = "+10% ENERGY", kind = "Energy", value = 0.10 },
		active = { name = "GALE BURST", text = "+20 SQUAD ENERGY", target = "AOE", multiplier = 1.2, energy = 20, cooldown = 15 },
	},
	Charm = {
		passive = { name = "Lucky", text = "+10% GOLD FIND", kind = "GoldFind", value = 0.10 },
		active = { name = "FORTUNE STRIKE", text = "BIG HIT", target = "Single", multiplier = 4, cooldown = 12 },
	},
} :: { [string]: { passive: any, active: any } }

-- Named pieces (Dragon design area): Legendary, Mythic and Secret gear gets its own
-- name in place of "Legendary Helm" etc. Names only; the abilities stay in
-- Gear.Abilities above, so each name was picked to fit its slot's attack.
Gear.Names = {
	Saddle = { Legendary = "Emberhide Saddle", Mythic = "Rootbound Saddle", Secret = "Worldflame Saddle" },
	Armor = { Legendary = "Glacier Plate", Mythic = "Aegis of Dawn", Secret = "Starwoven Mantle" },
	Helm = { Legendary = "Thunder Crest", Mythic = "Halo Crown", Secret = "Crown of First Flame" },
	Claws = { Legendary = "Magma Claws", Mythic = "Voidrend Talons", Secret = "Fangs of the Eclipse" },
	Tail = { Legendary = "Thornlash Tail", Mythic = "Abyss Tail", Secret = "Comet Tail" },
	Wings = { Legendary = "Tempest Wing Guards", Mythic = "Aurora Wings", Secret = "Wings of Eternity" },
	Charm = { Legendary = "Golden Clover Charm", Mythic = "Phoenix Feather", Secret = "Heart of the Rift" },
} :: { [Slot]: { [string]: string } }

-- Which slot a dropped piece is, per world (weights, any total). Worlds not listed drop
-- every slot equally. World 1 leans toward the slots that early dragons can wear:
-- Common and Uncommon dragons use only the Saddle, Rare adds Armor, Epic adds the Helm.
-- Rarity chances and the number of drops don't change; this only picks the slot.
Gear.SlotWeights = {
	[1] = { Saddle = 35, Armor = 25, Helm = 12, Claws = 7, Tail = 7, Wings = 7, Charm = 7 },
} :: { [number]: { [Slot]: number } }

-- Chance (0 to 1) that a gear drop in `world` is `slot`. The Codex shows this number.
function Gear.slotChance(world: number, slot: Slot): number
	local w = Gear.SlotWeights[world]
	if not w then
		return 1 / #Gear.SlotOrder
	end
	local total = 0
	for _, id in Gear.SlotOrder :: { any } do
		total += w[id :: Slot] or 0
	end
	return (w[slot] or 0) / total
end

-- The slot of a gear drop in `world`, from one random number (0 up to 1).
function Gear.pickSlot(world: number, roll: number): Slot
	local order: { any } = Gear.SlotOrder
	local acc = 0
	for _, id in order do
		acc += Gear.slotChance(world, id :: Slot)
		if roll < acc then
			return id :: Slot
		end
	end
	return order[#order] :: Slot
end

-- The name to show for a gear piece: its own name from Legendary up, otherwise
-- "<Rarity> <slot name>", e.g. "Rare Claw Blades".
function Gear.displayName(slot: Slot, rarity: string): string
	local own = Gear.Names[slot] and Gear.Names[slot][rarity]
	if own then
		return own
	end
	return rarity .. " " .. Gear.Slots[slot].name
end

return Gear
