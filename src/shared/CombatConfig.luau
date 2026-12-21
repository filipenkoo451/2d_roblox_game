--!strict
-- Combat numbers for the playable slice (world 1, a squad of 4 starter dragons).
-- The server simulates fights with these values; the client reads them for display.
-- The economy-balancer agent should tune the curves later.

local CombatConfig = {}

CombatConfig.WAVE_BREAK = 2.0 -- seconds between a cleared wave and the next one
CombatConfig.KO_PAUSE = 2.5 -- seconds before retrying after the whole squad faints
CombatConfig.BOSS_EVERY = 10 -- every 10th wave is a boss wave
CombatConfig.SPEEDS = { 1, 2 } -- 3x unlocks at world 3 (design doc, section 11)
CombatConfig.CRIT_CHANCE = 0.1
CombatConfig.CRIT_MULTIPLIER = 2

CombatConfig.ENERGY_MAX = 100
CombatConfig.ENERGY_PER_ATTACK = 20
CombatConfig.ENERGY_PER_HIT_TAKEN = 8

CombatConfig.HP_GROWTH = 1.10 -- per player level
CombatConfig.POWER_GROWTH = 1.12 -- per player level

-- Order is front to back: enemies always hit the front-most dragon still standing.
CombatConfig.Team = {
	{
		name = "Terra",
		element = "Earth",
		role = "Tank",
		color = Color3.fromRGB(205, 150, 70),
		baseHp = 220,
		basePower = 7,
		attackInterval = 1.1,
		ultimate = { name = "QUAKE SLAM", target = "AOE", multiplier = 3 },
	},
	{
		name = "Ember",
		element = "Fire",
		role = "Damage",
		color = Color3.fromRGB(255, 120, 40),
		baseHp = 110,
		basePower = 13,
		attackInterval = 0.9,
		ultimate = { name = "INFERNO BURST", target = "AOE", multiplier = 4 },
	},
	{
		name = "Gale",
		element = "Wind",
		role = "Damage",
		color = Color3.fromRGB(60, 200, 160),
		baseHp = 100,
		basePower = 7,
		attackInterval = 0.5,
		ultimate = { name = "CYCLONE STRIKE", target = "Single", multiplier = 10 },
	},
	{
		name = "Tide",
		element = "Water",
		role = "Support",
		color = Color3.fromRGB(70, 140, 255),
		baseHp = 120,
		basePower = 8,
		attackInterval = 1.0,
		ultimate = { name = "TIDAL BLESSING", target = "Heal", multiplier = 1.5, heal = 0.35 },
	},
}

-- Multipliers on the per-wave enemy curve.
CombatConfig.Enemies = {
	Slime = { hp = 1, damage = 1, reward = 1 },
	Bat = { hp = 0.7, damage = 1.2, reward = 1 },
	SlimeKing = { hp = 8, damage = 2.5, reward = 10 },
}

CombatConfig.Enemy = {
	baseHp = 45,
	hpGrowth = 1.12, -- per wave (design doc: about 12%)
	baseDamage = 6,
	damageGrowth = 1.08, -- per wave
	walkTime = 2.5, -- seconds from the right edge to the fight line
	spacing = 0.7, -- seconds between enemies entering
	attackInterval = 1.5,
	targetableAfter = 0.6, -- seconds after entering before dragons can hit it
	batChance = 0.35,
	baseGold = 2,
	goldGrowth = 1.08,
	baseXp = 3,
}

-- Offline earnings (paid on the server when the save loads).
CombatConfig.Offline = {
	capHours = 8,
	minSeconds = 120, -- shorter absences (server hops) earn nothing
	efficiency = 0.25, -- share of the 1x-speed online rate (monetization progression doc)
}

-- Gold per second the squad earns at a wave, roughly: one wave every ~12 s.
function CombatConfig.offlineGoldPerSecond(bestWave: number): number
	local wave = math.max(1, bestWave - 1) -- the last wave they reliably clear
	local perWave = CombatConfig.enemyGold(wave, "Slime") * CombatConfig.enemyCount(wave)
		+ CombatConfig.waveBonusGold(wave)
	return perWave / 12 * CombatConfig.Offline.efficiency
end

function CombatConfig.isBossWave(wave: number): boolean
	return wave % CombatConfig.BOSS_EVERY == 0
end

function CombatConfig.enemyCount(wave: number): number
	return math.min(3 + wave // 5, 6)
end

function CombatConfig.enemyHp(wave: number, kind: string): number
	local e = CombatConfig.Enemy
	return math.floor(e.baseHp * e.hpGrowth ^ (wave - 1) * CombatConfig.Enemies[kind].hp)
end

function CombatConfig.enemyDamage(wave: number, kind: string): number
	local e = CombatConfig.Enemy
	return math.floor(e.baseDamage * e.damageGrowth ^ (wave - 1) * CombatConfig.Enemies[kind].damage)
end

function CombatConfig.enemyGold(wave: number, kind: string): number
	local e = CombatConfig.Enemy
	return math.floor(e.baseGold * e.goldGrowth ^ (wave - 1) * CombatConfig.Enemies[kind].reward)
end

function CombatConfig.enemyXp(wave: number, kind: string): number
	return (CombatConfig.Enemy.baseXp + wave) * CombatConfig.Enemies[kind].reward
end

function CombatConfig.waveBonusGold(wave: number): number
	return CombatConfig.enemyGold(wave, "Slime") * 5
end

function CombatConfig.xpToNext(level: number): number
	return math.floor(20 * 1.3 ^ (level - 1))
end

function CombatConfig.dragonStats(index: number, level: number)
	local d = CombatConfig.Team[index]
	return {
		maxHp = math.floor(d.baseHp * CombatConfig.HP_GROWTH ^ (level - 1)),
		-- Kept as a decimal so every level counts; damage is rounded when dealt.
		power = d.basePower * CombatConfig.POWER_GROWTH ^ (level - 1),
	}
end

return CombatConfig
