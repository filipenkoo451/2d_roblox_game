--!strict
-- Elites, world bosses and secret bosses. Tier stats multiply the per-wave enemy
-- curve, the same way mob roles do. Drops: Waves.BossDrops.

local Enemies = require(script.Parent:WaitForChild("Enemies"))

export type Tier = "Tutorial" | "Elite" | "World" | "Secret"
export type Skill = {
	name: string, -- shown on the skill banner
	target: Enemies.Target,
	multiplier: number, -- x the boss's normal hit
	cooldown: number, -- seconds between uses
	start: number?, -- seconds after arriving until the first use; default: cooldown
	windUp: number?, -- seconds of warning on screen before it lands
	effect: Enemies.Effect?,
}
export type TierStats = {
	hp: number,
	damage: number,
	reward: number,
	attackInterval: number,
	walkTime: number,
	enrageBelow: number, -- share of max HP; below it the boss acts faster
	enrageSpeed: number, -- attack and cooldown speed multiplier while enraged
	timeLimit: number, -- seconds; after it the boss's damage doubles every 10 s
	frameSize: number, -- px, faces left
}
export type Boss = {
	name: string,
	title: string,
	tier: Tier,
	world: number,
	element: Enemies.Element,
	skills: { Skill },
	sprite: string, -- file name in assets/sprites/bosses/, without .png
}

local Bosses = {}

Bosses.Tiers = {
	Tutorial = { hp = 5, damage = 1.5, reward = 10, attackInterval = 1.8, walkTime = 3, enrageBelow = 0, enrageSpeed = 1, timeLimit = 120, frameSize = 256 },
	Elite = { hp = 8, damage = 2.5, reward = 10, attackInterval = 1.6, walkTime = 3, enrageBelow = 0.25, enrageSpeed = 1.25, timeLimit = 60, frameSize = 256 },
	World = { hp = 15, damage = 3, reward = 40, attackInterval = 1.6, walkTime = 3.5, enrageBelow = 0.4, enrageSpeed = 1.4, timeLimit = 90, frameSize = 256 },
	Secret = { hp = 25, damage = 3.5, reward = 60, attackInterval = 1.5, walkTime = 4, enrageBelow = 0.5, enrageSpeed = 1.5, timeLimit = 120, frameSize = 256 },
} :: { [Tier]: TierStats }

Bosses.List = {
	-- World 1 tutorial (wave 15, first run only)
	Magpilfer = {
		name = "Magpilfer",
		title = "The Nest Thief",
		tier = "Tutorial",
		world = 1,
		element = "Nature",
		skills = {
			{ name = "Shiny Grab", target = "Front", multiplier = 2, cooldown = 8 },
		},
		sprite = "boss_magpilfer",
	},

	-- Elites: waves 10, 20, 30 and 40
	OldMillhorn = {
		name = "Old Millhorn",
		title = "Terror of the Hayfields",
		tier = "Elite",
		world = 1,
		element = "Nature",
		skills = {
			{ name = "Haystack Charge", target = "Front", multiplier = 3, cooldown = 8 },
		},
		sprite = "boss_old_millhorn",
	},
	Hoarfang = {
		name = "Hoarfang",
		title = "The White Hunger",
		tier = "Elite",
		world = 2,
		element = "Frost",
		skills = {
			{ name = "Frozen Fangs", target = "Front", multiplier = 3, cooldown = 8, effect = { kind = "Slow", amount = 0.25, seconds = 3 } },
		},
		sprite = "boss_hoarfang",
	},
	Anvilgore = {
		name = "Anvilgore",
		title = "The Living Anvil",
		tier = "Elite",
		world = 3,
		element = "Fire",
		skills = {
			{ name = "Hammerfall", target = "Front", multiplier = 3, cooldown = 8, effect = { kind = "Burn", amount = 0.3, seconds = 3 } },
		},
		sprite = "boss_anvilgore",
	},
	DrownedAdmiral = {
		name = "Drowned Admiral",
		title = "Lord of Lost Ships",
		tier = "Elite",
		world = 4,
		element = "Storm",
		skills = {
			{ name = "Broadside", target = "All", multiplier = 1.6, cooldown = 9 },
		},
		sprite = "boss_drowned_admiral",
	},
	Antlerveil = {
		name = "Antlerveil",
		title = "The Glass Stag",
		tier = "Elite",
		world = 5,
		element = "Light",
		skills = {
			{ name = "Shatterlight", target = "All", multiplier = 1.6, cooldown = 9 },
		},
		sprite = "boss_antlerveil",
	},
	Cyclomane = {
		name = "Cyclomane",
		title = "The Roaring Wind",
		tier = "Elite",
		world = 6,
		element = "Storm",
		skills = {
			{ name = "Thunder Roar", target = "All", multiplier = 1.5, cooldown = 9, effect = { kind = "Stun", amount = 1, seconds = 0.6 } },
		},
		sprite = "boss_cyclomane",
	},
	Gatewarden = {
		name = "Gatewarden",
		title = "Keeper of the Golden Gate",
		tier = "Elite",
		world = 7,
		element = "Light",
		skills = {
			{ name = "Gate Crash", target = "Front", multiplier = 3.2, cooldown = 8, effect = { kind = "Stun", amount = 1, seconds = 0.6 } },
		},
		sprite = "boss_gatewarden",
	},
	EchoOfTheNest = {
		name = "Echo of the Nest",
		title = "What Never Hatched",
		tier = "Elite",
		world = 8,
		element = "Shadow",
		skills = {
			{ name = "Empty Cry", target = "All", multiplier = 1.7, cooldown = 9, effect = { kind = "Weaken", amount = 0.2, seconds = 4 } },
		},
		sprite = "boss_echo_of_the_nest",
	},

	-- World bosses: wave 50
	Grumblemill = {
		name = "Grumblemill",
		title = "The Walking Windmill",
		tier = "World",
		world = 1,
		element = "Nature",
		-- Pattern: two fists on the front dragon, then the sails hit everyone.
		skills = {
			{ name = "Boulder Fist", target = "Front", multiplier = 2.5, cooldown = 6, start = 3 },
			{ name = "Reaping Sails", target = "All", multiplier = 1.8, cooldown = 13, start = 12, windUp = 1.5 },
		},
		sprite = "boss_grumblemill",
	},
	Peakback = {
		name = "Peakback",
		title = "The Mountain That Woke",
		tier = "World",
		world = 2,
		element = "Frost",
		-- Pattern: mostly quiet, then one big avalanche.
		skills = {
			{ name = "Icefall", target = "Random", multiplier = 2, cooldown = 8, start = 4, effect = { kind = "Slow", amount = 0.25, seconds = 3 } },
			{ name = "Avalanche", target = "All", multiplier = 2.8, cooldown = 17, start = 10, windUp = 2, effect = { kind = "Slow", amount = 0.35, seconds = 4 } },
		},
		sprite = "boss_peakback",
	},
	ForgemasterKragmaul = {
		name = "Forgemaster Kragmaul",
		title = "Smith of the Pit",
		tier = "World",
		world = 3,
		element = "Fire",
		-- Pattern: a steady hammer beat on the front dragon, then slag for everyone.
		skills = {
			{ name = "Tempering Blow", target = "Front", multiplier = 1.5, cooldown = 3, start = 2 },
			{ name = "Rain of Slag", target = "All", multiplier = 1.7, cooldown = 13, start = 11.5, windUp = 1.5, effect = { kind = "Burn", amount = 0.3, seconds = 4 } },
		},
		sprite = "boss_forgemaster_kragmaul",
	},
	Krakthrone = {
		name = "Krakthrone",
		title = "King Under the Tide",
		tier = "World",
		world = 4,
		element = "Storm",
		-- Pattern: small tentacles grab dragons at random, then the whirlpool.
		skills = {
			{ name = "Tentacle Crush", target = "Random", multiplier = 1.4, cooldown = 2.5, start = 2 },
			{ name = "Maelstrom", target = "All", multiplier = 1.9, cooldown = 14, start = 10, windUp = 1.5, effect = { kind = "Weaken", amount = 0.2, seconds = 4 } },
		},
		sprite = "boss_krakthrone",
	},
	Mycelith = {
		name = "Mycelith",
		title = "Mother of the Glowing Wood",
		tier = "World",
		world = 5,
		element = "Nature",
		-- Pattern: snares the rear dragon, then spores, over and over.
		skills = {
			{ name = "Root Snare", target = "Back", multiplier = 2.5, cooldown = 7, start = 4, windUp = 1, effect = { kind = "Slow", amount = 0.4, seconds = 3 } },
			{ name = "Spore Bloom", target = "All", multiplier = 1.2, cooldown = 8, start = 6, effect = { kind = "Weaken", amount = 0.2, seconds = 4 } },
		},
		sprite = "boss_mycelith",
	},
	Tempestarch = {
		name = "Tempestarch",
		title = "The Storm's Own Tower",
		tier = "World",
		world = 6,
		element = "Storm",
		-- Pattern: quick lightning on random dragons, then the sky falls.
		skills = {
			{ name = "Rod Strike", target = "Random", multiplier = 1.6, cooldown = 3, start = 2, effect = { kind = "Stun", amount = 1, seconds = 0.6 } },
			{ name = "Sky Collapse", target = "All", multiplier = 2.4, cooldown = 16, start = 9.5, windUp = 2 },
		},
		sprite = "boss_tempestarch",
	},
	Solthrone = {
		name = "Solthrone",
		title = "The Thousand-Winged",
		tier = "World",
		world = 7,
		element = "Light",
		-- Pattern: one huge verdict on the front dragon. Shield it.
		skills = {
			{ name = "Blinding Dawn", target = "All", multiplier = 1.6, cooldown = 13, start = 4, effect = { kind = "Weaken", amount = 0.25, seconds = 4 } },
			{ name = "Verdict", target = "Front", multiplier = 6, cooldown = 12, start = 8, windUp = 2.5 },
		},
		sprite = "boss_solthrone",
	},
	Nihilarch = {
		name = "Nihilarch",
		title = "The Egg-Eater",
		tier = "World",
		world = 8,
		element = "Shadow",
		-- Pattern: eats the squad from the back, then ends the nest.
		skills = {
			{ name = "Devour", target = "Back", multiplier = 3.5, cooldown = 6, start = 3, windUp = 1 },
			{ name = "End of the Nest", target = "All", multiplier = 2.8, cooldown = 17, start = 11, windUp = 2.5, effect = { kind = "Burn", amount = 0.35, seconds = 4 } },
		},
		sprite = "boss_nihilarch",
	},

	-- Secret bosses: any wave past 40, or with a Secret Key
	Goldenroot = {
		name = "Goldenroot",
		title = "The Gilded Wyrm",
		tier = "Secret",
		world = 1,
		element = "Nature",
		skills = {
			{ name = "Gilded Breath", target = "All", multiplier = 2.2, cooldown = 9, windUp = 1.2 },
			{ name = "Statue Slam", target = "Front", multiplier = 3.5, cooldown = 7, effect = { kind = "Stun", amount = 1, seconds = 0.6 } },
		},
		sprite = "boss_goldenroot",
	},
	Borealyx = {
		name = "Borealyx",
		title = "The Aurora Wyrm",
		tier = "Secret",
		world = 2,
		element = "Frost",
		skills = {
			{ name = "Aurora Veil", target = "All", multiplier = 2.2, cooldown = 9, windUp = 1.2, effect = { kind = "Slow", amount = 0.3, seconds = 3 } },
			{ name = "Polar Lance", target = "Front", multiplier = 3.5, cooldown = 7 },
		},
		sprite = "boss_borealyx",
	},
	Vulkarra = {
		name = "Vulkarra",
		title = "The Molten Wyrm",
		tier = "Secret",
		world = 3,
		element = "Fire",
		skills = {
			{ name = "Magma Tide", target = "All", multiplier = 2.2, cooldown = 9, windUp = 1.2, effect = { kind = "Burn", amount = 0.35, seconds = 4 } },
			{ name = "Obsidian Claw", target = "Front", multiplier = 3.5, cooldown = 7 },
		},
		sprite = "boss_vulkarra",
	},
	Thalassor = {
		name = "Thalassor",
		title = "The Abyss Wyrm",
		tier = "Secret",
		world = 4,
		element = "Storm",
		skills = {
			{ name = "Pressure Wave", target = "All", multiplier = 2.2, cooldown = 9, windUp = 1.2, effect = { kind = "Weaken", amount = 0.2, seconds = 4 } },
			{ name = "Lure and Snap", target = "Random", multiplier = 3.5, cooldown = 7 },
		},
		sprite = "boss_thalassor",
	},
	Prismara = {
		name = "Prismara",
		title = "The Crystal Wyrm",
		tier = "Secret",
		world = 5,
		element = "Light",
		skills = {
			{ name = "Prism Storm", target = "All", multiplier = 2.2, cooldown = 9, windUp = 1.2 },
			{ name = "Facet Cut", target = "Front", multiplier = 3.5, cooldown = 7, effect = { kind = "Weaken", amount = 0.2, seconds = 4 } },
		},
		sprite = "boss_prismara",
	},
	Voltharion = {
		name = "Voltharion",
		title = "The Thunder Wyrm",
		tier = "Secret",
		world = 6,
		element = "Storm",
		skills = {
			{ name = "Chain Thunder", target = "All", multiplier = 2.2, cooldown = 9, windUp = 1.2, effect = { kind = "Stun", amount = 1, seconds = 0.6 } },
			{ name = "Skysplitter", target = "Front", multiplier = 3.5, cooldown = 7 },
		},
		sprite = "boss_voltharion",
	},
	Lumenara = {
		name = "Lumenara",
		title = "The Dawn Wyrm",
		tier = "Secret",
		world = 7,
		element = "Light",
		skills = {
			{ name = "First Light", target = "All", multiplier = 2.2, cooldown = 9, windUp = 1.2, effect = { kind = "Weaken", amount = 0.2, seconds = 4 } },
			{ name = "Halo Ram", target = "Front", multiplier = 3.5, cooldown = 7 },
		},
		sprite = "boss_lumenara",
	},
	Oblivyx = {
		name = "Oblivyx",
		title = "The Void Wyrm",
		tier = "Secret",
		world = 8,
		element = "Shadow",
		skills = {
			{ name = "Erase", target = "All", multiplier = 2.4, cooldown = 9, windUp = 1.2 },
			{ name = "Swallow Stars", target = "Front", multiplier = 3.8, cooldown = 7, effect = { kind = "Weaken", amount = 0.25, seconds = 4 } },
		},
		sprite = "boss_oblivyx",
	},
} :: { [string]: Boss }

-- Boss Rush and the server world boss both go through the world bosses in this order.
Bosses.RushOrder = {
	"Grumblemill",
	"Peakback",
	"ForgemasterKragmaul",
	"Krakthrone",
	"Mycelith",
	"Tempestarch",
	"Solthrone",
	"Nihilarch",
}

function Bosses.statsOf(id: string): TierStats
	return Bosses.Tiers[Bosses.List[id].tier]
end

function Bosses.forWorld(world: number, tier: Tier): string?
	for id, boss in Bosses.List do
		if boss.world == world and boss.tier == tier then
			return id
		end
	end
	return nil
end

return Bosses
