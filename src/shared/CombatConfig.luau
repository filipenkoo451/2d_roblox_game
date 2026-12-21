--!strict
-- Combat numbers for the first playable slice (world 1, one starter dragon).
-- The server simulates fights with these values; the client only reads them for display.
-- The economy-balancer agent should tune the curves later.

local CombatConfig = {}

CombatConfig.WAVE_BREAK = 1.5 -- seconds between a cleared wave and the next one
CombatConfig.KO_PAUSE = 2.5 -- seconds before retrying after the dragon faints

CombatConfig.Dragon = {
	name = "Ember",
	element = "Fire",
	baseHp = 120,
	hpGrowth = 1.10, -- per level
	basePower = 12,
	powerGrowth = 1.12, -- per level
	attackInterval = 0.8,
	critChance = 0.1,
	critMultiplier = 2,
}

CombatConfig.Enemy = {
	name = "Slime",
	baseHp = 20,
	hpGrowth = 1.12, -- per wave (design doc: about 12%)
	baseDamage = 4,
	damageGrowth = 1.08, -- per wave
	walkTime = 2.5, -- seconds from the right edge to the fight line
	spacing = 0.7, -- seconds between enemies entering
	attackInterval = 1.5,
	targetableAfter = 0.6, -- seconds after entering before the dragon can hit it
	baseGold = 2,
	goldGrowth = 1.08,
	baseXp = 3,
}

function CombatConfig.enemyCount(wave: number): number
	return math.min(3 + wave // 5, 6)
end

function CombatConfig.enemyHp(wave: number): number
	local e = CombatConfig.Enemy
	return math.floor(e.baseHp * e.hpGrowth ^ (wave - 1))
end

function CombatConfig.enemyDamage(wave: number): number
	local e = CombatConfig.Enemy
	return math.floor(e.baseDamage * e.damageGrowth ^ (wave - 1))
end

function CombatConfig.enemyGold(wave: number): number
	local e = CombatConfig.Enemy
	return math.floor(e.baseGold * e.goldGrowth ^ (wave - 1))
end

function CombatConfig.enemyXp(wave: number): number
	return CombatConfig.Enemy.baseXp + wave
end

function CombatConfig.waveBonusGold(wave: number): number
	return CombatConfig.enemyGold(wave) * 5
end

function CombatConfig.xpToNext(level: number): number
	return math.floor(20 * 1.3 ^ (level - 1))
end

function CombatConfig.dragonStats(level: number)
	local d = CombatConfig.Dragon
	return {
		maxHp = math.floor(d.baseHp * d.hpGrowth ^ (level - 1)),
		power = math.floor(d.basePower * d.powerGrowth ^ (level - 1)),
	}
end

return CombatConfig
