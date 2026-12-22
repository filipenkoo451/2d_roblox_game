--!strict
-- Reference curves for waves, Gold/XP and levels. Not loaded by the game: Logic copies
-- the numbers and functions it needs. Why they look like this: progression.md.
--
-- Two exponential curves that fight each other (enemy HP against level cost) are
-- impossible to tune by hand: 1% off turns 11 weeks into 10 days or 3 years. So the level
-- cost is worked out from WORLD_HOURS, the time each world should take.

local Curve = {}

Curve.WAVES_PER_WORLD = 50

-- Hours at 1x speed that each world should cost in levels. An hour at 2x counts as 2, an hour offline as 0.25.
Curve.WORLD_HOURS = { 5, 5, 15, 60, 84, 74, 70, 64 }
Curve.IN_WORLD_GROWTH = 1.06 -- each wave takes this much longer than the last, inside a world

Curve.OFFLINE_RATE = 0.25 -- of the 1x rate at the current wave

Curve.HP_GROWTH = 1.12 -- enemy HP per wave, as today
Curve.DAMAGE_GROWTH = 1.12 -- enemy damage per wave (today 1.08)
Curve.REWARD_GROWTH = 1.08 -- Gold and XP per kill, per wave
Curve.POWER_GROWTH = 1.12 -- dragon Power per level, as today
Curve.DRAGON_HP_GROWTH = 1.12 -- dragon HP per level (today 1.10)

-- Everything that isn't levels (rarity, stars, gear, pets) together, at wave 400.
-- Measured with player-sim. 1 = levels only.
Curve.OTHER_POWER_AT_END = 50

-- Rewards per 1x hour, counted in kills of a normal mob at the current wave. Measured with
-- player-sim (dragons, gear and pets, replaying the wave below after a loss).
Curve.KILLS_PER_HOUR = 2000

-- Waves the squad runs ahead of its level, thanks to dragons and gear found early. It builds
-- up over the first HEAD_START_LEVELS levels, so level 1 isn't priced like wave 14.
Curve.HEAD_START = 13
Curve.HEAD_START_LEVELS = 40

local TOTAL_WAVES = #Curve.WORLD_HOURS * Curve.WAVES_PER_WORLD

function Curve.reward(base: number, wave: number): number
	return base * Curve.REWARD_GROWTH ^ (wave - 1)
end

-- Waves that one level is worth, once other power has done its share.
function Curve.wavesPerLevel(): number
	local other = math.log(Curve.OTHER_POWER_AT_END) / (TOTAL_WAVES - 1)
	return math.log(Curve.POWER_GROWTH) / (math.log(Curve.HP_GROWTH) - other)
end

-- Hours at 1x that one wave should take. Past world 8 it keeps growing.
function Curve.hoursForWave(wave: number): number
	local world = math.min((math.max(wave, 1) - 1) // Curve.WAVES_PER_WORLD + 1, #Curve.WORLD_HOURS)
	local step = math.max(wave, 1) - 1 - (world - 1) * Curve.WAVES_PER_WORLD
	local growth = Curve.IN_WORLD_GROWTH
	local sum = (growth ^ Curve.WAVES_PER_WORLD - 1) / (growth - 1)
	return Curve.WORLD_HOURS[world] * growth ^ step / sum
end

-- Price of going from `level` to `level + 1`, in Gold or XP. `base` is the reward of a
-- normal mob on wave 1.
function Curve.levelCost(base: number, level: number): number
	local perLevel = Curve.wavesPerLevel()
	local head = Curve.HEAD_START * math.min(1, level / Curve.HEAD_START_LEVELS)
	local wave = math.floor(level * perLevel + head) + 1
	return math.ceil(Curve.reward(base, wave) * Curve.KILLS_PER_HOUR * Curve.hoursForWave(wave) * perLevel)
end

return Curve
