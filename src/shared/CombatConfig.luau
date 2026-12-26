--!strict
-- Combat and pacing numbers. The server simulates fights with these; the client
-- reads them for display. Dragons come from Config/Dragons, enemies and bosses from
-- Config/Enemies, Config/Bosses and Config/Waves (owned by their areas).
-- Pacing follows docs/design/monetization/progression.md (BUG-006).

local Shared = script.Parent
local ConfigFolder = Shared:WaitForChild("Config")
local Dragons = require(ConfigFolder:WaitForChild("Dragons"))
local Enemies = require(ConfigFolder:WaitForChild("Enemies"))
local Bosses = require(ConfigFolder:WaitForChild("Bosses"))
local Waves = require(ConfigFolder:WaitForChild("Waves"))

local CombatConfig = {}

CombatConfig.WAVE_BREAK = 2.0 -- seconds between a cleared wave and the next one
CombatConfig.KO_PAUSE = 2.5 -- seconds before retrying after the whole squad faints
CombatConfig.RETRY_AFTER_WAVES = 10 -- at the level cap: cleared waves before a lost wave is tried again
CombatConfig.SPEEDS = { 1, 2, 3 } -- 3x needs world 3 opened or the 3x pass (design doc 11)
CombatConfig.SPEED3_WORLD = 3
CombatConfig.CRIT_CHANCE = 0.1
CombatConfig.CRIT_MULTIPLIER = 2
CombatConfig.SQUAD_SIZE = 4
CombatConfig.SHIELD_SECONDS = 8
CombatConfig.SPAWN_SPACING = 0.7 -- seconds between enemies entering
CombatConfig.TARGETABLE_AFTER = 0.6 -- seconds after entering before dragons can hit it

CombatConfig.ENERGY_MAX = 100
CombatConfig.ENERGY_PER_ATTACK = 20
CombatConfig.ENERGY_PER_HIT_TAKEN = 8

-- Per player level (the squad levels together for now; Gold levels come later).
CombatConfig.HP_GROWTH = 1.12
CombatConfig.POWER_GROWTH = 1.12
CombatConfig.STAR_BONUS = 0.2 -- +20% base stats per star (design doc 4.4)
CombatConfig.LEVEL_CAP_PER_WORLD = 50 -- cap = 50 x worlds opened, 400 at the end

CombatConfig.Enemy = {
	baseHp = 90,
	hpGrowth = 1.12, -- per wave
	baseDamage = 12,
	damageGrowth = 1.12, -- per wave
	baseGold = 2,
	goldGrowth = 1.08,
	baseXp = 10,
	xpGrowth = 1.08,
}

-- The first waves are gentler, so every starter clears them alone in about two minutes and
-- reaches the tutorial egg (BUG-021). Multiplies enemy HP and damage on curve waves 1, 2, 3...
CombatConfig.EARLY_EASE = { 0.35, 0.42, 0.5, 0.55, 0.6, 0.65, 0.68, 0.7, 0.72, 0.75, 0.8, 0.85, 0.9, 0.95 }

local function ease(wave: number): number
	return CombatConfig.EARLY_EASE[wave] or 1
end

-- Normal skills (design doc 4.5): every dragon fires one on a cooldown, with a short
-- banner. A dragon's own `special` in Config/Dragons wins; otherwise its role's.
--   target: "Single" (front enemy), "AOE" (every enemy), "Heal" (weakest ally,
--   multiplier x its max HP), "Taunt" (enemies hit this dragon for `seconds`, and it gets
--   a shield of multiplier x its max HP).
CombatConfig.RoleSkills = {
	Striker = { name = "PIERCING BITE", target = "Single", multiplier = 2.5, cooldown = 6 },
	Breath = { name = "SWEEPING BREATH", target = "AOE", multiplier = 1.2, cooldown = 7 },
	Guardian = { name = "STAND GUARD", target = "Taunt", multiplier = 0.1, seconds = 5, cooldown = 9 },
	Mystic = { name = "MENDING SONG", target = "Heal", multiplier = 0.15, cooldown = 8 },
}
CombatConfig.SKILL_FIRST_DELAY = 2 -- seconds into a wave before skills can start

-- Role traits (design doc 4.3).
CombatConfig.RoleTraits = {
	breathSplash = 0.35, -- Breath basic attacks also hit every other enemy for this share
	guardianToughness = 0.15, -- Guardians take this much less damage
}

-- Effects enemies and boss skills can put on dragons (from Enemies / Bosses data).
--   Slow: attack speed -amount. Weaken: damage dealt -amount. Stun: can't act.
--   Burn: amount x the hit's damage, spread over `seconds` in ticks of BURN_TICK.
CombatConfig.EFFECT_MAX_AMOUNT = 0.6 -- Slow and Weaken never go past this
CombatConfig.BURN_TICK = 1
CombatConfig.STUN_IMMUNE_SECONDS = 3 -- after a stun ends, no new stun for this long

-- Boss side (design doc section 10).
CombatConfig.BossRush = {
	ticketsPerDay = 1, -- free runs per UTC day
}
CombatConfig.FRAGMENTS_TO_HATCH = 100 -- Secret dragon fragments that hatch one (design doc 8.2)

-- Offline earnings (paid on the server when the save loads).
CombatConfig.Offline = {
	capHours = 8,
	minSeconds = 120, -- shorter absences (server hops) earn nothing
	efficiency = 0.25, -- share of the 1x-speed online rate (monetization progression doc)
}

-- Pacing curve (copied from docs/design/monetization/progression-curve.luau).
local Curve = {
	WAVES_PER_WORLD = 50,
	WORLD_HOURS = { 5, 5, 15, 60, 84, 74, 70, 64 }, -- final pacing with Gold levels (2026-12-22)
	IN_WORLD_GROWTH = 1.06,
	OTHER_POWER_AT_END = 50, -- rarity, stars, gear and pets together at wave 400
	KILLS_PER_HOUR = 2000,
	HEAD_START = 13, -- waves the early squad clears without levels
	HEAD_START_LEVELS = 40, -- the head start fades in over these levels
}
CombatConfig.Curve = Curve
local TOTAL_WAVES = #Curve.WORLD_HOURS * Curve.WAVES_PER_WORLD

local function wavesPerLevel(): number
	local other = math.log(Curve.OTHER_POWER_AT_END) / (TOTAL_WAVES - 1)
	return math.log(CombatConfig.POWER_GROWTH) / (math.log(CombatConfig.Enemy.hpGrowth) - other)
end

local function hoursForWave(wave: number): number
	local world = math.min((math.max(wave, 1) - 1) // Curve.WAVES_PER_WORLD + 1, #Curve.WORLD_HOURS)
	local step = math.max(wave, 1) - 1 - (world - 1) * Curve.WAVES_PER_WORLD
	local growth = Curve.IN_WORLD_GROWTH
	local sum = (growth ^ Curve.WAVES_PER_WORLD - 1) / (growth - 1)
	return Curve.WORLD_HOURS[world] * growth ^ step / sum
end

-- Price of going from `level` to `level + 1`; `base` is a wave 1 mob's reward.
function CombatConfig.levelCost(base: number, level: number): number
	local perLevel = wavesPerLevel()
	local head = Curve.HEAD_START * math.min(1, level / Curve.HEAD_START_LEVELS)
	local wave = math.floor(level * perLevel + head) + 1
	local reward = base * CombatConfig.Enemy.xpGrowth ^ (wave - 1)
	return math.ceil(reward * Curve.KILLS_PER_HOUR * hoursForWave(wave) * perLevel)
end

-- The wave number the curves use: waves keep counting across worlds.
function CombatConfig.curveWave(world: number, wave: number): number
	return (world - 1) * Waves.PER_WORLD + wave
end

-- Multipliers on the per-wave enemy curve, for every mob and boss id.
-- (`Enemies` keeps its old name: tests and tools iterate it.)
local multipliers: { [string]: { hp: number, damage: number, reward: number } } = {}
for id in Enemies.Mobs do
	local s = Enemies.statsOf(id)
	multipliers[id] = { hp = s.hp, damage = s.damage, reward = s.reward }
end
for id in Bosses.List do
	local s = Bosses.statsOf(id)
	multipliers[id] = { hp = s.hp, damage = s.damage, reward = s.reward }
end
CombatConfig.Enemies = multipliers

-- Timing and targeting of one enemy kind.
function CombatConfig.enemyInfo(kind: string): any
	local mob = Enemies.Mobs[kind]
	if mob then
		local s = Enemies.statsOf(kind)
		return {
			name = mob.name,
			element = mob.element,
			role = mob.role,
			flying = mob.flying,
			sprite = mob.sprite,
			attackInterval = s.attackInterval,
			walkTime = s.walkTime,
			target = s.target,
			effect = mob.effect,
		}
	end
	local boss = Bosses.List[kind]
	assert(boss, "unknown enemy " .. kind)
	local s = Bosses.statsOf(kind)
	return {
		name = boss.name,
		title = boss.title,
		tier = boss.tier,
		element = boss.element,
		flying = false,
		sprite = boss.sprite,
		attackInterval = s.attackInterval,
		walkTime = s.walkTime,
		target = "Front",
		skills = boss.skills,
		enrageBelow = s.enrageBelow,
		enrageSpeed = s.enrageSpeed,
		timeLimit = s.timeLimit,
	}
end

-- Mobs in a normal wave.
function CombatConfig.enemyCount(wave: number): number
	return math.min(3 + wave // 5, 6)
end

-- XP per second offline, on the same terms as offline gold.
function CombatConfig.offlineXpPerSecond(wave: number): number
	local w = math.max(1, wave - 1)
	local perWave = CombatConfig.enemyXp(w, "Dewblob") * CombatConfig.enemyCount(w)
	return perWave / CombatConfig.OFFLINE_WAVE_SECONDS * CombatConfig.Offline.efficiency
end

function CombatConfig.isBossWave(wave: number): boolean
	return wave % Waves.ELITE_EVERY == 0
end

function CombatConfig.enemyHp(wave: number, kind: string): number
	local e = CombatConfig.Enemy
	return math.max(1, math.floor(e.baseHp * e.hpGrowth ^ (wave - 1) * multipliers[kind].hp * ease(wave)))
end

function CombatConfig.enemyDamage(wave: number, kind: string): number
	local e = CombatConfig.Enemy
	return math.max(1, math.floor(e.baseDamage * e.damageGrowth ^ (wave - 1) * multipliers[kind].damage * ease(wave)))
end

function CombatConfig.enemyGold(wave: number, kind: string): number
	local e = CombatConfig.Enemy
	return math.floor(e.baseGold * e.goldGrowth ^ (wave - 1) * multipliers[kind].reward)
end

function CombatConfig.enemyXp(wave: number, kind: string): number
	local e = CombatConfig.Enemy
	return math.floor(e.baseXp * e.xpGrowth ^ (wave - 1) * multipliers[kind].reward)
end

function CombatConfig.waveBonusGold(wave: number): number
	return CombatConfig.enemyGold(wave, "Dewblob") * 5
end

-- The first levels come quicker, so dragons can level with Gold from about wave 4 or 5:
-- levels 1 to 3 cost this part of the curve, and levels 4 to 9 cost a little more, so
-- the XP to reach level 10 stays the same (long-term pacing doesn't move).
CombatConfig.EarlyXp = { 0.23, 0.3, 0.5 }
CombatConfig.EARLY_XP_UNTIL = 10 -- the total to this level is kept
local earlyRefund = nil :: number?
local function earlyCompensation(): number
	if earlyRefund == nil then
		local saved, rest = 0, 0
		for level = 1, CombatConfig.EARLY_XP_UNTIL - 1 do
			local cost = CombatConfig.levelCost(CombatConfig.Enemy.baseXp, level)
			local share = CombatConfig.EarlyXp[level]
			if share then
				saved += cost * (1 - share)
			else
				rest += cost
			end
		end
		earlyRefund = if rest > 0 then 1 + saved / rest else 1
	end
	return earlyRefund :: number
end

function CombatConfig.xpToNext(level: number): number
	local cost = CombatConfig.levelCost(CombatConfig.Enemy.baseXp, level)
	local share = CombatConfig.EarlyXp[level]
	if share then
		return math.max(1, math.ceil(cost * share))
	elseif level < CombatConfig.EARLY_XP_UNTIL then
		return math.ceil(cost * earlyCompensation())
	end
	return cost
end

-- Dragon levels cost Gold (design doc 4.4). The squad's XP level is the player level and
-- the cap for every dragon. `goldShare` is the part of the XP curve paid in Gold; the
-- price is split between the 4 squad dragons. The final pacing run may move goldShare.
CombatConfig.DragonLevels = {
	goldShare = 0.4,
	split = 4,
	-- Caps start by rarity and rise with stars (design doc 4.4), so the best new dragons
	-- can follow the player far: the base for 0 stars, +50 a star.
	capByRarity = {
		Common = 150,
		Uncommon = 150,
		Rare = 200,
		Epic = 250,
		Legendary = 300,
		Mythic = 350,
		Secret = 400,
	} :: { [string]: number },
	capPerStar = 50,
}
-- The highest level a dragon of this rarity with this many stars can reach (the player
-- level caps it too).
function CombatConfig.dragonMaxLevel(stars: number, rarity: string?): number
	local d = CombatConfig.DragonLevels
	local base = d.capByRarity[rarity or "Common"] or d.capByRarity.Common
	return base + d.capPerStar * math.max(0, stars or 0)
end
function CombatConfig.dragonLevelCost(level: number): number
	local d = CombatConfig.DragonLevels
	return math.ceil(CombatConfig.levelCost(CombatConfig.Enemy.baseGold * d.goldShare, level) / d.split)
end

-- Friends boost (design doc 14): +10% damage per Roblox friend in the server, max +30%.
CombatConfig.FriendsBoost = { perFriend = 0.1, max = 0.3 }

-- Beating a world boss the first time (design doc 9): a victory moment with a small
-- reward, and a pause before the next world's first wave so its banner never covers a
-- fight. The Gems stay small: shop prices assume about 200 a day (balance chat's numbers).
CombatConfig.WorldClear = {
	gems = { 100, 100, 100, 100, 150, 150, 200, 300 } :: { number }, -- by the world beaten
	egg = nil :: string?,
	pauseSeconds = 6,
}

function CombatConfig.levelCap(worldsOpened: number): number
	return CombatConfig.LEVEL_CAP_PER_WORLD * math.max(1, worldsOpened)
end

-- Gold per second a squad earns at a curve wave. Idle play clears about one wave every
-- 12 s, and offline pays that times `Offline.efficiency` (25%). At 48 s it paid only
-- about 5% of playing from world 3 on (monetization check).
CombatConfig.OFFLINE_WAVE_SECONDS = 12
function CombatConfig.offlineGoldPerSecond(wave: number): number
	local w = math.max(1, wave - 1)
	local perWave = CombatConfig.enemyGold(w, "Dewblob") * CombatConfig.enemyCount(w) + CombatConfig.waveBonusGold(w)
	return perWave / CombatConfig.OFFLINE_WAVE_SECONDS * CombatConfig.Offline.efficiency
end

-- The starters, for tools and tests that walk "the team".
-- (Old HUD code reads name, role, color and ultimate from here; the real squad
-- comes from the save, see the WaveStart event's `team`.)
CombatConfig.Team = {} :: { any }
for _, id in Dragons.StarterIds do
	local d = Dragons.List[id]
	table.insert(CombatConfig.Team, {
		name = id,
		displayName = d.displayName,
		element = d.element,
		role = d.role,
		color = d.color,
		ultimate = d.ultimate,
	})
end

-- Evolution stages (design doc 4.4): visual growth plus a stat bump. `size` scales the
-- dragon's sprite on screen (kept small so four Elders don't hide each other, BUG-036); `statBonus` multiplies its HP and Power.
CombatConfig.Evolution = {
	{ name = "Hatchling", level = 1, statBonus = 0, size = 1 },
	{ name = "Juvenile", level = 20, statBonus = 0.1, size = 1.08 },
	{ name = "Adult", level = 50, statBonus = 0.25, size = 1.16 },
	{ name = "Elder", level = 100, statBonus = 0.45, size = 1.25 },
}

-- The stage for a level, and its index.
function CombatConfig.evolutionOf(level: number): any
	local stage = CombatConfig.Evolution[1]
	for _, s in CombatConfig.Evolution do
		if level >= s.level then
			stage = s
		end
	end
	return stage
end

-- One evolution by the names in the server's "Evolved" message: both stages, and how much
-- health and power it adds (in percent). nil when a name is unknown.
function CombatConfig.evolutionStep(from: string?, to: string): any
	local before, after = nil :: any, nil :: any
	for _, stage in CombatConfig.Evolution do
		if stage.name == from then
			before = stage
		elseif stage.name == to then
			after = stage
		end
	end
	if not before or not after then
		return nil
	end
	return { from = before.name, stage = after.name, gain = math.round(((1 + after.statBonus) / (1 + before.statBonus) - 1) * 100) }
end

-- Merging: 5 of the same dragon make a Golden one, 5 Golden a Diamond, 5 Diamond a Rainbow.
-- `copies` counts every copy ever owned, the first dragon included, so nothing is used up
-- twice: 5, 25 and 125. `bonus` multiplies HP and Power. A merge keeps level, stars, gear and
-- squad place, so it can only make a dragon stronger. A Rainbow stays just below a dragon two
-- rarities up with the same stars, so rare dragons stay special (pacing: progression.md).
CombatConfig.MergeTiers = {
	{ name = "Golden", copies = 5, bonus = 1.2 },
	{ name = "Diamond", copies = 25, bonus = 1.45 },
	{ name = "Rainbow", copies = 125, bonus = 1.8 },
}

-- What a new copy means for a dragon of this merge tier: "copy 12 of 25 for Diamond", or that
-- a merge is waiting. nil for a Rainbow, which has nothing left to merge into.
function CombatConfig.copyNote(copies: number, tier: number?): string?
	local goal = CombatConfig.MergeTiers[(tier or 0) + 1]
	if not goal then
		return nil
	end
	return if copies >= goal.copies then `copy {copies}, {goal.name} is ready!` else `copy {copies} of {goal.copies} for {goal.name}`
end

-- A dragon's merge tier (0 = normal), whatever the save holds.
function CombatConfig.mergeTier(tier: any): number
	return if type(tier) == "number" then math.clamp(math.floor(tier), 0, #CombatConfig.MergeTiers) else 0
end

-- A dragon's fighting stats. `dragon` is an id (or an index into Team, for old callers).
function CombatConfig.dragonStats(dragon: string | number, level: number, stars: number?, tier: number?)
	local id: string = if type(dragon) == "number" then CombatConfig.Team[dragon].name else dragon :: string
	local baseHp, basePower = Dragons.baseStats(id)
	local starBonus = 1 + CombatConfig.STAR_BONUS * (stars or 0)
	local stage = CombatConfig.evolutionOf(level)
	local merged = CombatConfig.MergeTiers[CombatConfig.mergeTier(tier)]
	local bump = (1 + stage.statBonus) * (if merged then merged.bonus else 1)
	return {
		maxHp = math.floor(baseHp * starBonus * bump * CombatConfig.HP_GROWTH ^ (level - 1)),
		-- Kept as a decimal so every level counts; damage is rounded when dealt.
		power = basePower * starBonus * bump * CombatConfig.POWER_GROWTH ^ (level - 1),
	}
end

return CombatConfig
