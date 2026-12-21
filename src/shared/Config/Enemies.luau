--!strict
-- Regular mobs for all 8 worlds. One of each role per world.
-- hp, damage and reward multiply the per-wave enemy curve (CombatConfig.Enemy).
-- Look and design notes: docs/design/enemies/roster.md. Art: assets/sprites/mobs/.

export type Element = "Nature" | "Fire" | "Frost" | "Storm" | "Light" | "Shadow"
export type Role = "Grunt" | "Swift" | "Brute" | "Caster"
-- Front: front-most dragon standing. Back: rear-most. Random: any. All: whole squad.
export type Target = "Front" | "Back" | "Random" | "All"
-- Slow: attack speed -amount. Weaken: damage dealt -amount. Stun: can't act (amount unused).
-- Burn: amount x the hit's damage, spread over `seconds`.
export type Effect = { kind: "Slow" | "Weaken" | "Stun" | "Burn", amount: number, seconds: number }

export type RoleStats = {
	hp: number,
	damage: number,
	reward: number,
	attackInterval: number, -- seconds
	walkTime: number, -- seconds from the right edge to the fight line
	target: Target,
	weight: number, -- spawn weight inside a world
	minWave: number, -- first wave of a world where this role appears
}

export type Mob = {
	name: string,
	world: number,
	role: Role,
	element: Element,
	flying: boolean, -- drawn above the ground with a hover bob
	attack: string,
	effect: Effect?,
	sprite: string, -- file name in assets/sprites/mobs/, without .png
}

local Enemies = {}

Enemies.FRAME_SIZE = 128 -- px, faces left

Enemies.Roles = {
	Grunt = { hp = 1, damage = 1, reward = 1, attackInterval = 1.5, walkTime = 2.5, target = "Front", weight = 45, minWave = 1 },
	Swift = { hp = 0.65, damage = 0.8, reward = 0.9, attackInterval = 1.0, walkTime = 1.7, target = "Front", weight = 25, minWave = 2 },
	Brute = { hp = 1.8, damage = 1.5, reward = 1.6, attackInterval = 2.2, walkTime = 3.2, target = "Front", weight = 15, minWave = 6 },
	Caster = { hp = 0.75, damage = 1.1, reward = 1.2, attackInterval = 2.0, walkTime = 2.8, target = "Back", weight = 15, minWave = 11 },
} :: { [Role]: RoleStats }

Enemies.Mobs = {
	-- World 1: Greenvale Meadows
	Dewblob = {
		name = "Dewblob",
		world = 1,
		role = "Grunt",
		element = "Nature",
		flying = false,
		attack = "Dew Bounce",
		sprite = "mob_dewblob",
	},
	Gustmoth = {
		name = "Gustmoth",
		world = 1,
		role = "Swift",
		element = "Nature",
		flying = true,
		attack = "Wing Dust",
		sprite = "mob_gustmoth",
	},
	Thistlehog = {
		name = "Thistlehog",
		world = 1,
		role = "Brute",
		element = "Nature",
		flying = false,
		attack = "Thorn Roll",
		sprite = "mob_thistlehog",
	},
	Strawjack = {
		name = "Strawjack",
		world = 1,
		role = "Caster",
		element = "Fire",
		flying = false,
		attack = "Pitchfork Toss",
		sprite = "mob_strawjack",
	},
	-- World 2: Frostfang Peaks
	Snowmite = {
		name = "Snowmite",
		world = 2,
		role = "Grunt",
		element = "Frost",
		flying = false,
		attack = "Icicle Jab",
		sprite = "mob_snowmite",
	},
	Sleetwing = {
		name = "Sleetwing",
		world = 2,
		role = "Swift",
		element = "Frost",
		flying = true,
		attack = "Hail Dive",
		sprite = "mob_sleetwing",
	},
	Tuskling = {
		name = "Tuskling",
		world = 2,
		role = "Brute",
		element = "Frost",
		flying = false,
		attack = "Tusk Shove",
		sprite = "mob_tuskling",
	},
	RimeHexer = {
		name = "Rime Hexer",
		world = 2,
		role = "Caster",
		element = "Frost",
		flying = false,
		attack = "Cold Lantern",
		effect = { kind = "Slow", amount = 0.2, seconds = 3 },
		sprite = "mob_rime_hexer",
	},
	-- World 3: Emberforge Hell
	CinderImp = {
		name = "Cinder Imp",
		world = 3,
		role = "Grunt",
		element = "Fire",
		flying = false,
		attack = "Coal Punch",
		sprite = "mob_cinder_imp",
	},
	Chainwisp = {
		name = "Chainwisp",
		world = 3,
		role = "Swift",
		element = "Shadow",
		flying = true,
		attack = "Chain Lash",
		sprite = "mob_chainwisp",
	},
	Slaghound = {
		name = "Slaghound",
		world = 3,
		role = "Brute",
		element = "Fire",
		flying = false,
		attack = "Molten Bite",
		sprite = "mob_slaghound",
	},
	Bellowsmith = {
		name = "Bellowsmith",
		world = 3,
		role = "Caster",
		element = "Fire",
		flying = false,
		attack = "Bellows Blast",
		effect = { kind = "Burn", amount = 0.25, seconds = 3 },
		sprite = "mob_bellowsmith",
	},
	-- World 4: Tidecrown Depths
	Bubblurk = {
		name = "Bubblurk",
		world = 4,
		role = "Grunt",
		element = "Frost",
		flying = false,
		attack = "Bubble Bash",
		sprite = "mob_bubblurk",
	},
	Shockjelly = {
		name = "Shockjelly",
		world = 4,
		role = "Swift",
		element = "Storm",
		flying = true,
		attack = "Static Sting",
		sprite = "mob_shockjelly",
	},
	Anchorclaw = {
		name = "Anchorclaw",
		world = 4,
		role = "Brute",
		element = "Frost",
		flying = false,
		attack = "Anchor Swing",
		sprite = "mob_anchorclaw",
	},
	PearlHexer = {
		name = "Pearl Hexer",
		world = 4,
		role = "Caster",
		element = "Storm",
		flying = true,
		attack = "Pearl Beam",
		effect = { kind = "Weaken", amount = 0.15, seconds = 4 },
		sprite = "mob_pearl_hexer",
	},
	-- World 5: Crystal Fae Woods
	Sporeling = {
		name = "Sporeling",
		world = 5,
		role = "Grunt",
		element = "Nature",
		flying = false,
		attack = "Cap Bonk",
		sprite = "mob_sporeling",
	},
	Glimmerfly = {
		name = "Glimmerfly",
		world = 5,
		role = "Swift",
		element = "Light",
		flying = true,
		attack = "Prism Dart",
		sprite = "mob_glimmerfly",
	},
	GeodeBeetle = {
		name = "Geode Beetle",
		world = 5,
		role = "Brute",
		element = "Nature",
		flying = false,
		attack = "Crystal Ram",
		sprite = "mob_geode_beetle",
	},
	Hexpetal = {
		name = "Hexpetal",
		world = 5,
		role = "Caster",
		element = "Light",
		flying = false,
		attack = "Pollen Curse",
		effect = { kind = "Weaken", amount = 0.15, seconds = 4 },
		sprite = "mob_hexpetal",
	},
	-- World 6: Storm Spires
	StaticPuff = {
		name = "Static Puff",
		world = 6,
		role = "Grunt",
		element = "Storm",
		flying = true,
		attack = "Zap",
		sprite = "mob_static_puff",
	},
	Boltbeak = {
		name = "Boltbeak",
		world = 6,
		role = "Swift",
		element = "Storm",
		flying = true,
		attack = "Bolt Dive",
		sprite = "mob_boltbeak",
	},
	RuinSentinel = {
		name = "Ruin Sentinel",
		world = 6,
		role = "Brute",
		element = "Storm",
		flying = true,
		attack = "Pillar Slam",
		sprite = "mob_ruin_sentinel",
	},
	Rodcaller = {
		name = "Rodcaller",
		world = 6,
		role = "Caster",
		element = "Storm",
		flying = false,
		attack = "Call Lightning",
		effect = { kind = "Stun", amount = 1, seconds = 0.6 },
		sprite = "mob_rodcaller",
	},
	-- World 7: Skyhaven Heaven
	Chimeling = {
		name = "Chimeling",
		world = 7,
		role = "Grunt",
		element = "Light",
		flying = false,
		attack = "Bell Toll",
		sprite = "mob_chimeling",
	},
	Plumedart = {
		name = "Plumedart",
		world = 7,
		role = "Swift",
		element = "Light",
		flying = true,
		attack = "Feather Pierce",
		sprite = "mob_plumedart",
	},
	Marblemane = {
		name = "Marblemane",
		world = 7,
		role = "Brute",
		element = "Light",
		flying = false,
		attack = "Statue Pounce",
		sprite = "mob_marblemane",
	},
	ChoirMask = {
		name = "Choir Mask",
		world = 7,
		role = "Caster",
		element = "Light",
		flying = true,
		attack = "Piercing Hymn",
		effect = { kind = "Slow", amount = 0.2, seconds = 3 },
		sprite = "mob_choir_mask",
	},
	-- World 8: The Void Rift
	NullWhelp = {
		name = "Null Whelp",
		world = 8,
		role = "Grunt",
		element = "Shadow",
		flying = false,
		attack = "Void Nip",
		sprite = "mob_null_whelp",
	},
	RiftSkitter = {
		name = "Rift Skitter",
		world = 8,
		role = "Swift",
		element = "Shadow",
		flying = false,
		attack = "Phase Slash",
		sprite = "mob_rift_skitter",
	},
	Starhusk = {
		name = "Starhusk",
		world = 8,
		role = "Brute",
		element = "Shadow",
		flying = false,
		attack = "Hollow Fist",
		sprite = "mob_starhusk",
	},
	NowhereEye = {
		name = "Nowhere Eye",
		world = 8,
		role = "Caster",
		element = "Shadow",
		flying = true,
		attack = "Unmaking Gaze",
		effect = { kind = "Weaken", amount = 0.2, seconds = 4 },
		sprite = "mob_nowhere_eye",
	},
} :: { [string]: Mob }

function Enemies.statsOf(id: string): RoleStats
	return Enemies.Roles[Enemies.Mobs[id].role]
end

return Enemies
