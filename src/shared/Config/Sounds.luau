--!strict
-- Music and sound effects: every id, volume and start point. Owned by Maps.
-- src/client/SoundPlayer.luau plays these. Sources and reasons: docs/design/sound/sound.md.
--
-- Every id comes from the licensed libraries in Roblox's Creator Store (APM Music and
-- Pro Sound Effects), which any Roblox game may use for free.

export type Take = {
	id: number,
	loudness: number, -- dB, measured on the file: whole track for music, loudest 0.2 s for effects
	peak: number, -- highest sample, 1 = full scale
	start: number, -- seconds of silence to skip
	stop: number?, -- where a music track ends
}

export type Layer = {
	takes: { Take }, -- one is picked each time, never the same twice in a row
	level: number, -- dB to play at; louder is closer to 0
	at: number?, -- seconds after the effect starts. In Hatch: before (-) or after the reveal
	speed: number?, -- 0.5 is an octave lower and twice as long
	spread: number?, -- random speed change, 0.05 = up to 5% each way
}

export type Effect = {
	layers: { Layer },
	every: number?, -- shortest time between two plays, seconds
	duck: number?, -- seconds the music steps back for
}

local Sounds = {}

-- Ids that loaded inside Studio (SoundPlayer.findBroken, 2026-12-22). A new id that isn't
-- here has only been checked in the Creator Store.
Sounds.Confirmed = {
	[1837768494] = true, [1837769280] = true, [1843361046] = true, [1843361288] = true,
	[1843396932] = true, [1843397155] = true, [1843501478] = true, [1843501635] = true,
	[1843501951] = true, [1843502303] = true, [1843502663] = true, [1843503172] = true,
	[1843533302] = true, [9113958649] = true, [9113958797] = true, [9113959071] = true,
	[9113959332] = true, [9113959343] = true, [9113980319] = true, [9113987603] = true,
	[9114428740] = true, [9114428742] = true, [9114856016] = true, [9114856300] = true,
	[9116384473] = true, [9116384485] = true, [9116384757] = true, [9116384762] = true,
	[9116384799] = true, [9116385087] = true, [9117969584] = true, [9117969687] = true,
	[9117969717] = true, [9117969878] = true, [9117969892] = true, [9117969990] = true,
	[9117970193] = true, [9117970227] = true, [9119743392] = true, [9119743543] = true,
	[9119744718] = true, [9120016241] = true, [9120412339] = true, [9120412379] = true,
	[9125444505] = true, [9125444677] = true, [9125445376] = true, [9125445715] = true,
	[9125445719] = true, [9125805579] = true, [9125806383] = true, [9125806397] = true,
	[9126073026] = true, [9126073302] = true, [9126073318] = true, [9126082854] = true,
} :: { [number]: boolean }

Sounds.DEFAULT_MUSIC_VOLUME = 1 -- player settings, 0 to 1
Sounds.DEFAULT_EFFECTS_VOLUME = 1
Sounds.MUSIC_LEVEL = -28.5 -- dB every track is levelled to
Sounds.CROSSFADE = 1.5 -- seconds
Sounds.DUCK = 0.35 -- music volume while a big moment plays

-- Music ----------------------------------------------------------------------------
-- The first eight keys are the world keys from Worlds.luau.
Sounds.Music = {
	Greenvale = { id = 1843396932, loudness = -11.5, peak = 1, start = 0.85, stop = 129.5 }, -- Irish Adventure
	Frostfang = { id = 1843502663, loudness = -13.0, peak = 1, start = 0.89, stop = 111.2 }, -- Enchantress
	Emberforge = { id = 1843501635, loudness = -10.9, peak = 1, start = 0, stop = 157.3 }, -- Beast Rider (No Choir)
	Tidecrown = { id = 1843502303, loudness = -7.0, peak = 1, start = 0, stop = 141.1 }, -- Mystic Corridor (No Choir)
	CrystalFae = { id = 1843503172, loudness = -8.6, peak = 1, start = 1.5, stop = 123.5 }, -- Mischievous Creature
	StormSpires = { id = 1843501478, loudness = -8.6, peak = 1, start = 0.29, stop = 177.2 }, -- Mythic Mountain
	Skyhaven = { id = 1843533302, loudness = -8.9, peak = 1, start = 0.07, stop = 187.8 }, -- Triumphant Light
	VoidRift = { id = 1843501951, loudness = -7.6, peak = 1, start = 1.31, stop = 145.4 }, -- Ghastly Unknown
	EliteBoss = { id = 1843397155, loudness = -10.8, peak = 1, start = 0.27, stop = 91.6 }, -- The Fight
	WorldBoss = { id = 1843361046, loudness = -9.6, peak = 1, start = 0.34, stop = 208.8 }, -- Army of Darkness
	SecretBoss = { id = 1843361288, loudness = -12.4, peak = 1, start = 0.41, stop = 247.7 }, -- Fight the Death
	BossRush = { id = 1837768494, loudness = -11.3, peak = 1, start = 0, stop = 117.9 }, -- Battle Hero
} :: { [string]: Take }

local BOSS_MUSIC: { [string]: string } = { Tutorial = "EliteBoss", Elite = "EliteBoss", World = "WorldBoss", Secret = "SecretBoss" }

-- Which track a fight plays. bossTier is a tier from Bosses.luau, or nil for a normal wave.
function Sounds.fightMusic(worldKey: string, bossTier: string?, bossRush: boolean?): string
	if bossRush then
		return "BossRush"
	end
	return bossTier and BOSS_MUSIC[bossTier] or worldKey
end

-- Takes ----------------------------------------------------------------------------
local function take(id: number, loudness: number, peak: number, start: number): Take
	return { id = id, loudness = loudness, peak = peak, start = start }
end

-- Clicks are too short to measure loudness; these are set from their peak.
local CLICK = { take(9120412379, -27, 0.22, 0), take(9120412339, -23, 0.38, 0) }
local HIT = {
	take(9117969687, -9, 1.06, 0.02),
	take(9117969717, -8, 1.10, 0.02),
	take(9117969584, -10, 1.07, 0.01),
	take(9117969878, -8, 1.14, 0.01),
	take(9117969892, -8, 1.08, 0.02),
	take(9117970227, -8, 1.13, 0.02),
}
local HEAVY_HIT = { take(9117970193, -6, 1.26, 0.01), take(9117969990, -7, 1.17, 0.01) }
local COIN = {
	take(9125445719, -14, 0.81, 0),
	take(9125444677, -16, 0.77, 0),
	take(9125445715, -18, 0.53, 0),
	take(9125444505, -16, 0.60, 0),
}
local COIN_PILE = { take(9125445376, -17, 0.63, 0) }
local SHELL_TICK = { take(9113959071, -32, 0.32, 0.17), take(9113958797, -27, 0.39, 0.18) }
local SHELL_CRACK = { take(9113958649, -23, 0.50, 0.20), take(9113959343, -24, 0.48, 0.18), take(9113959332, -24, 0.46, 0.14) }
local BLADE = { take(9119744718, -23, 0.42, 0), take(9119743392, -22, 0.45, 0), take(9119743543, -23, 0.44, 0) }
-- One bright bell. Its speed sets the note, so all the little jingles share one instrument.
local BELL = { take(9126073026, -26, 0.11, 0.11) }
local SHIMMER = { take(9126073318, -21, 0.18, 0.11), take(9126073302, -22, 0.18, 0.11) } -- a bell that swells
local BURST_SMALL = { take(9116384757, -19, 0.30, 0.05), take(9116384799, -18, 0.39, 0.05) }
local BURST = { take(9116385087, -15, 0.68, 0.05), take(9116384762, -13, 0.77, 0.24) }
local BURST_BIG = { take(9116384485, -9, 0.89, 0.11), take(9116384473, -11, 0.91, 0.25) }
-- Rising swooshes, named by how long they take to reach their peak.
local RISE_065 = { take(9125805579, -22, 0.31, 0.12) }
local RISE_105 = { take(9125806383, -17, 0.56, 0.17) }
local RISE_147 = { take(9125806397, -18, 0.44, 0.17) }
local FIRE = { take(9114428742, -11, 0.84, 0.01) }
local FIRE_PASS = { take(9114428740, -17, 0.49, 0.15) }
local ICE = { take(9114856300, -13, 0.70, 0.40), take(9114856016, -16, 0.68, 0.60) }
local THUNDER = { take(9126082854, -16, 0.45, 0), take(9120016241, -15, 0.71, 0.37) }
local GROWL = { take(9113980319, -20, 0.32, 0.01) }
local ROAR = { take(9113987603, -13, 0.47, 0.59) }
local FANFARE = { take(1837769280, -10.9, 1, 0) } -- Battle Hero sting, 5 s

-- Notes on the bell, as speeds: a major chord upwards from a low start.
local DO, MI, SO, HIGH_DO = 0.4, 0.504, 0.599, 0.8

local function bell(level: number, at: number, note: number): Layer
	return { takes = BELL, level = level, at = at, speed = note }
end

-- Effects --------------------------------------------------------------------------
Sounds.Effects = {
	-- Menus
	Tap = { every = 0.04, layers = { { takes = CLICK, level = -29, spread = 0.03 } } },
	Deny = { every = 0.2, layers = { { takes = CLICK, level = -27, speed = 0.6 }, { takes = CLICK, level = -27, speed = 0.5, at = 0.09 } } },
	Buy = { every = 0.2, layers = { { takes = COIN_PILE, level = -23 }, bell(-26, 0.08, SO) } },
	Equip = { every = 0.1, layers = { { takes = BLADE, level = -22, spread = 0.04 } } },
	Upgrade = { every = 0.2, layers = { { takes = BLADE, level = -22 }, { takes = BURST_SMALL, level = -24, at = 0.05 }, bell(-24, 0.1, HIGH_DO) } },
	Merge = { every = 0.5, layers = { { takes = RISE_065, level = -24 }, { takes = BURST, level = -21, at = 0.65 }, bell(-22, 0.65, SO), bell(-22, 0.8, HIGH_DO) } },

	-- Fights
	Hit = { every = 0.05, layers = { { takes = HIT, level = -28, spread = 0.08 } } },
	Crit = { every = 0.05, layers = { { takes = HEAVY_HIT, level = -23, spread = 0.05 } } },
	DragonHurt = { every = 0.08, layers = { { takes = HIT, level = -29, speed = 0.7, spread = 0.06 } } },
	Coin = { every = 0.08, layers = { { takes = COIN, level = -29, spread = 0.06 } } },
	EggDrop = { every = 0.15, layers = { { takes = SHELL_TICK, level = -26 }, bell(-24, 0.05, MI), bell(-23, 0.17, HIGH_DO) } },
	GearDrop = { every = 0.15, layers = { { takes = BLADE, level = -25 }, bell(-25, 0.06, SO) } },
	LevelUp = { every = 0.5, layers = { bell(-23, 0, DO), bell(-22, 0.1, MI), bell(-21, 0.2, SO), bell(-20, 0.3, HIGH_DO), { takes = BURST_SMALL, level = -23, at = 0.3 } } },
	WaveCleared = { every = 0.5, layers = { bell(-26, 0, SO), bell(-25, 0.12, HIGH_DO) } },
	WorldCleared = { every = 5, duck = 5.5, layers = { { takes = FANFARE, level = -20 } } },
	TeamDown = { every = 1, duck = 2, layers = { bell(-22, 0, SO), bell(-22, 0.25, MI), bell(-21, 0.5, DO), { takes = BURST, level = -24, at = 0.5, speed = 0.5 } } },
	BossArrives = { every = 1, duck = 2, layers = { { takes = GROWL, level = -19 } } },
	WorldBossArrives = { every = 1, duck = 3.5, layers = { { takes = ROAR, level = -16, speed = 0.9 } } },
	BossSkill = { every = 0.2, layers = { { takes = GROWL, level = -23, speed = 1.2 }, { takes = HEAVY_HIT, level = -20, speed = 0.7 } } },

	-- Ultimates, by element. Gear attacks use the same ones.
	UltimateFire = { every = 0.15, layers = { { takes = BURST, level = -20, speed = 0.8 }, { takes = FIRE, level = -18 } } },
	UltimateFrost = { every = 0.15, layers = { { takes = BURST_SMALL, level = -22, speed = 1.2 }, { takes = ICE, level = -18, at = 0.15 }, { takes = SHIMMER, level = -24, at = 0.15 } } },
	UltimateNature = { every = 0.15, layers = { { takes = FIRE_PASS, level = -20, speed = 1.5 }, { takes = HEAVY_HIT, level = -20, speed = 0.6, at = 0.45 }, bell(-24, 0.45, SO) } },
	UltimateStorm = { every = 0.15, layers = { { takes = BURST_SMALL, level = -22, speed = 1.5 }, { takes = THUNDER, level = -17, at = 0.05 } } },
	UltimateLight = { every = 0.15, layers = { { takes = SHIMMER, level = -19 }, { takes = BURST_BIG, level = -19, at = 0.25 }, bell(-23, 0.35, HIGH_DO) } },
	UltimateShadow = { every = 0.15, layers = { { takes = RISE_065, level = -20, speed = 0.8 }, { takes = BURST_BIG, level = -18, speed = 0.5, at = 0.75 } } },

	-- Eggs
	EggWobble = { every = 0.1, layers = { { takes = SHELL_TICK, level = -25, spread = 0.08 } } },
	EggCrack = { every = 0.1, layers = { { takes = SHELL_CRACK, level = -20, spread = 0.05 } } },
} :: { [string]: Effect }

-- Hatching, by rarity: each one adds to the one before. `at` counts from the reveal, so the
-- rises start early and peak just as the dragon (or pet) appears.
Sounds.Hatch = {
	Common = { layers = { { takes = SHELL_CRACK, level = -20, at = 0 }, bell(-22, 0.05, SO) } },
	Uncommon = { layers = { { takes = SHELL_CRACK, level = -20, at = 0 }, bell(-22, 0.05, MI), bell(-21, 0.17, SO) } },
	Rare = { layers = { { takes = BURST_SMALL, level = -21, at = 0 }, bell(-22, 0.05, DO), bell(-21, 0.17, MI), bell(-20, 0.29, SO) } },
	Epic = {
		duck = 1.5,
		layers = {
			{ takes = RISE_065, level = -22, at = -0.65 },
			{ takes = BURST, level = -19, at = 0 },
			bell(-22, 0.05, DO), bell(-21, 0.17, MI), bell(-20, 0.29, SO), bell(-19, 0.41, HIGH_DO),
		},
	},
	Legendary = {
		duck = 2.5,
		layers = {
			{ takes = RISE_105, level = -20, at = -1.05 },
			{ takes = BURST_BIG, level = -17, at = 0 },
			{ takes = SHIMMER, level = -20, at = 0.3 },
			bell(-22, 0.05, DO), bell(-21, 0.17, MI), bell(-20, 0.29, SO), bell(-19, 0.41, HIGH_DO),
		},
	},
	Mythic = {
		duck = 3.5,
		layers = {
			{ takes = RISE_147, level = -18, at = -1.47 },
			{ takes = BURST_BIG, level = -16, at = 0 },
			{ takes = THUNDER, level = -20, at = 0 },
			{ takes = SHIMMER, level = -19, at = 0.3 },
			{ takes = SHIMMER, level = -21, at = 0.9, speed = 0.8 },
			bell(-21, 0.05, DO), bell(-20, 0.17, MI), bell(-19, 0.29, SO), bell(-18, 0.41, HIGH_DO),
		},
	},
	Secret = {
		duck = 7,
		layers = {
			{ takes = RISE_147, level = -17, at = -1.47 },
			{ takes = RISE_147, level = -19, at = -2.1, speed = 0.7 },
			{ takes = BURST_BIG, level = -15, at = 0 },
			{ takes = THUNDER, level = -18, at = 0 },
			{ takes = ROAR, level = -16, at = 0.2 },
			{ takes = SHIMMER, level = -19, at = 0.3 },
			{ takes = SHIMMER, level = -21, at = 0.9, speed = 0.8 },
			bell(-21, 0.05, DO), bell(-20, 0.17, MI), bell(-19, 0.29, SO), bell(-18, 0.41, HIGH_DO),
			{ takes = FANFARE, level = -19, at = 1.6 },
		},
	},
} :: { [string]: Effect }

-- Turns "play this file at this level" into a Volume. Capped so a file never clips.
function Sounds.volume(from: Take, level: number): number
	return math.min(10 ^ ((level - from.loudness) / 20), 1 / from.peak, 10)
end

-- Every id in use, for preloading and for checking them in Studio.
function Sounds.allIds(): { number }
	local seen: { [number]: boolean }, ids = {}, {} :: { number }
	local function add(id: number)
		if not seen[id] then
			seen[id] = true
			table.insert(ids, id)
		end
	end
	for _, group in { Sounds.Effects, Sounds.Hatch } do
		for _, effect in group do
			for _, layer in effect.layers do
				for _, one in layer.takes do
					add(one.id)
				end
			end
		end
	end
	for _, track in Sounds.Music do
		add(track.id)
	end
	table.sort(ids)
	return ids
end

return Sounds
