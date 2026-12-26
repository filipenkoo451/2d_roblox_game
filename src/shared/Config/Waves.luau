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
Waves.SECRET_CHANCE = 0.1 -- percent, rolled after each cleared wave

Waves.RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" } :: { Rarity }

-- Percent chance per mob kill, worlds 1 to 8. Lower in later worlds, where drops are
-- rarer kinds; from the pacing simulation in docs/design/monetization/progression.md.
Waves.EggChances = { 1.5, 1.5, 0.8, 0.5, 0.5, 0.5, 0.5, 0.5 }
Waves.GearChances = { 3, 2, 0.8, 0.3, 0.3, 0.3, 0.3, 0.3 }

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

-- Full egg bag (launch check: an idle player filled it in about 1 h 40 min, then lost
-- every find). A found egg then makes room: the lowest-rarity spare egg (waiting, not in
-- a nest, from a drop) is paid out in Gold, or the new egg is if it is no rarer.
-- goldSeconds: seconds of 1x online Gold at the best wave, by rarity. Kept small: with
-- eggs about every 2.5 minutes this adds roughly 5% (World 1) to 7% (World 8) Gold.
Waves.FullEggBag = {
	-- Finds that make room. Rewards that check for room (quests, Codex, season) wait.
	makesRoom = { Wave = true, Boss = true, WorldBoss = true, WorldClear = true },
	-- Eggs that may be paid out. Gifts, fixed eggs and rewards never are.
	spare = { Wave = true, Boss = true, WorldBoss = true },
	goldSeconds = { Common = 2, Uncommon = 4, Rare = 10, Epic = 20, Legendary = 60, Mythic = 240, Secret = 240 },
} :: { makesRoom: { [string]: boolean }, spare: { [string]: boolean }, goldSeconds: { [string]: number } }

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
		total += base[Waves.RARITIES[i] :: any]
	end
	local odds: Odds = {}
	for i = from, #Waves.RARITIES do
		local rarity: any = Waves.RARITIES[i]
		odds[rarity] = base[rarity] / total * 100
	end
	return odds
end

-- `roll` is a random number from 0 up to 1.
function Waves.pickRarity(world: number, roll: number, min: Rarity?): Rarity
	local odds = Waves.oddsFor(world, min)
	local left = roll * 100
	local last: Rarity = Waves.RARITIES[#Waves.RARITIES]
	for _, rarity in Waves.RARITIES :: { any } do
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

-- The curve wave (counted across worlds, see CombatConfig.curveWave) a secret boss always
-- fights at: the first wave it can appear on in its own world. Its numbers in Bosses.Tiers
-- are tuned so a squad that has just reached wave 50 there wins about half the time.
function Waves.secretCurve(bossId: string): number
	return (Bosses.List[bossId].world - 1) * Waves.PER_WORLD + Waves.SECRET_FROM_WAVE
end

-- Boss Rush: the last boss fights this far below the player's best wave, and every boss
-- before it `step` waves lower still. Never weaker than on its own world's last wave.
Waves.Rush = { belowBest = 10, step = 1 }

-- The curve wave of boss number `index` out of `count`. `bestWave` counts across worlds.
function Waves.rushCurve(bossId: string, index: number, count: number, bestWave: number): number
	local own = Bosses.List[bossId].world * Waves.PER_WORLD
	return math.max(own, bestWave - Waves.Rush.belowBest - Waves.Rush.step * (count - index))
end

-- Mechanics: what makes each world's fights different. The numbers are in Enemies
-- (`effect` and `change`); these are the words for the world map and the first visit.
Waves.Mechanics = {
	{ name = "Thorn Charge", hint = "Thistlehogs charge in faster than anyone else." },
	{ name = "Deep Chill", hint = "Hits slow your dragons' attacks." },
	{ name = "Wildfire", hint = "Hits keep burning after they land." },
	{ name = "Undertow", hint = "Nobody is safe in the back: enemies strike any dragon." },
	{ name = "Spore Haze", hint = "Spores weaken your dragons' damage." },
	{ name = "Quickstorm", hint = "Everything strikes fast, and lightning stuns." },
	{ name = "Judgement", hint = "Few blows, but each one is huge. Save your shields." },
	{ name = "Spreading Void", hint = "Void attacks hit the whole squad at once." },
} :: { { name: string, hint: string } }

-- Line-ups: who walks in, in order. G Grunt, S Swift, B Brute, C Caster. Waves 1 to 9
-- of each block of ten use rows 1 to 9 (the tenth is the elite), so a wave number always
-- means the same fight. Smaller waves use the first letters. Each world's nine rows hold
-- about 24 G, 14 S, 8 B and 8 C, the same as the role weights, so health and rewards per
-- hour match the pacing plan. Keep those totals when changing a row.
-- Row 9 is what a stuck squad farms before each elite, so it decides the pace: never a
-- tough row with a low reward there.
Waves.Lineups = {
	{ -- World 1
		{ name = "Twin Giants", roles = "SSCGBB" },
		{ name = "Scarecrow Field", roles = "CCGGCG" },
		{ name = "Escort", roles = "CSGSBG" },
		{ name = "Moth Cloud", roles = "GSSSSS" },
		{ name = "Ambush", roles = "CSBGBS" },
		{ name = "Dewblob Parade", roles = "GGGGGG" },
		{ name = "Patrol", roles = "GGGGSC" },
		{ name = "Stampede", roles = "GSGGBS" },
		{ name = "Shield Wall", roles = "GBGCCG" },
	},
	{ -- World 2
		{ name = "Vanguard", roles = "SSGGGB" },
		{ name = "Frozen Wall", roles = "BGGCCC" },
		{ name = "Outriders", roles = "GSGSGS" },
		{ name = "Hail Flight", roles = "SCSSSS" },
		{ name = "Rearguard", roles = "GGSCGB" },
		{ name = "Snowball Fight", roles = "GGCGGG" },
		{ name = "Hunting Party", roles = "CSGGSB" },
		{ name = "Mammoth March", roles = "CGGGBB" },
		{ name = "Warband", roles = "GSBGBG" },
	},
	{ -- World 3
		{ name = "Raiding Party", roles = "GSSSCG" },
		{ name = "Heavy Guard", roles = "GGGBGG" },
		{ name = "Bellows Line", roles = "GCCGCG" },
		{ name = "Chain Gang", roles = "SGSSBS" },
		{ name = "Twin Giants", roles = "GSBSCB" },
		{ name = "Rearguard", roles = "GGSCGB" },
		{ name = "Open Kennel", roles = "SGSBSB" },
		{ name = "Imp Riot", roles = "GGGSGG" },
		{ name = "Shield Wall", roles = "GBCGGC" },
	},
	{ -- World 4
		{ name = "Shield Wall", roles = "BGGGCC" },
		{ name = "Jelly Bloom", roles = "SGSSSS" },
		{ name = "Vanguard", roles = "GSGBSG" },
		{ name = "Anchors Down", roles = "GBGBGC" },
		{ name = "Warband", roles = "GGSGBB" },
		{ name = "Riptide", roles = "GGSSSG" },
		{ name = "Escort", roles = "CGBGSS" },
		{ name = "Pearl Court", roles = "BCCCGG" },
		{ name = "Patrol", roles = "GGGCSG" },
	},
	{ -- World 5
		{ name = "Raiding Party", roles = "SGSGCS" },
		{ name = "Spore Cloud", roles = "CCGGGG" },
		{ name = "Hunting Party", roles = "GCSSBG" },
		{ name = "Firefly Dance", roles = "SCSSSS" },
		{ name = "Rearguard", roles = "CSGGBG" },
		{ name = "Geode Wall", roles = "CCGGBB" },
		{ name = "Vanguard", roles = "GSGGBS" },
		{ name = "Overgrowth", roles = "GGGGGB" },
		{ name = "Warband", roles = "BGSGBG" },
	},
	{ -- World 6
		{ name = "Bolt Flock", roles = "SSSSSS" },
		{ name = "Vanguard", roles = "SGGGSB" },
		{ name = "Thunderhead", roles = "BGCCCG" },
		{ name = "Escort", roles = "GSBCSG" },
		{ name = "Ruin Guard", roles = "SSBBCS" },
		{ name = "Shield Wall", roles = "CCBGGG" },
		{ name = "Static Field", roles = "GGGGGG" },
		{ name = "Rearguard", roles = "GGBGSC" },
		{ name = "Heavy Guard", roles = "GGGGBG" },
	},
	{ -- World 7
		{ name = "Shield Wall", roles = "CCGGGB" },
		{ name = "Full Choir", roles = "CGGCCC" },
		{ name = "Outriders", roles = "SSGGGS" },
		{ name = "Feather Rain", roles = "SGSSSS" },
		{ name = "Vanguard", roles = "SGSGBG" },
		{ name = "Statue Garden", roles = "SSBBSB" },
		{ name = "Heavy Guard", roles = "GGGGGB" },
		{ name = "Procession", roles = "GGCGBB" },
		{ name = "Patrol", roles = "CGGGSG" },
	},
	{ -- World 8
		{ name = "Rearguard", roles = "GGSCGB" },
		{ name = "Staring Dark", roles = "CSBSCC" },
		{ name = "Escort", roles = "GSGSCB" },
		{ name = "Rift Storm", roles = "CSSSSS" },
		{ name = "Patrol", roles = "GGSGCG" },
		{ name = "Black Tide", roles = "GGGGGG" },
		{ name = "Heavy Guard", roles = "GGGBGG" },
		{ name = "Hollow March", roles = "SGGBBG" },
		{ name = "Twin Giants", roles = "SBSGCB" },
	},
} :: { { { name: string, roles: string } } }

local ROLE_OF: { [string]: Enemies.Role } = { G = "Grunt", S = "Swift", B = "Brute", C = "Caster" }

local mobByRole: { { [Enemies.Role]: string } } = {}
for id, mob in Enemies.Mobs do
	mobByRole[mob.world] = mobByRole[mob.world] or {}
	mobByRole[mob.world][mob.role] = id
end

local function lineupOf(world: number, wave: number): { name: string, roles: string }
	local list = Waves.Lineups[world]
	return list[(wave - 1) % Waves.ELITE_EVERY % #list + 1]
end

-- The line-up's name for the wave banner. Nil on boss waves, and on the first waves of a
-- world, where some of its enemies haven't appeared yet.
function Waves.lineupName(world: number, wave: number): string?
	if wave <= Waves.ELITE_EVERY or Waves.bossFor(world, wave) then
		return nil
	end
	return lineupOf(world, wave).name
end

-- Mob ids for a normal wave, in the order they walk in. A role that hasn't appeared yet
-- in this world is replaced by the Grunt. Nothing is random any more; callers may still
-- pass a random function, which is ignored.
function Waves.mobsFor(world: number, wave: number, count: number, _random: (() -> number)?): { string }
	local roles, mobs = lineupOf(world, wave).roles, mobByRole[world]
	local picked = {}
	for i = 1, count do
		local at = (i - 1) % #roles + 1
		local id = mobs[ROLE_OF[string.sub(roles, at, at)]]
		if wave < Enemies.statsOf(id).minWave then
			id = (mobs :: any).Grunt
		end
		picked[i] = id
	end
	return picked
end

return Waves
