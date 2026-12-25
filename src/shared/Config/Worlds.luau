--!strict
-- The 8 worlds: names, elements, story lines, unlocks and how each one looks.
-- Mobs, bosses and drops live in Enemies, Bosses and Waves, keyed by the same
-- world number. Design notes: docs/design/worlds/worlds.md.
-- Art: assets/backgrounds/world<N>_far.png and world<N>_near.png. What drifts through
-- the air is in Ambient, by world key.

local Bosses = require(script.Parent:WaitForChild("Bosses"))
local Enemies = require(script.Parent:WaitForChild("Enemies"))

export type World = {
	key: string,
	name: string,
	tagline: string, -- shown under the name when you arrive
	elements: { Enemies.Element }, -- what the enemies lean on; the first is the main one
	gearSet: string, -- the set's key, kept in saves and the codex: never rename it
	gearSetName: string?, -- what players read, when it differs from the key
	intro: string, -- the keeper mentor, on the first visit
	victory: string, -- the keeper mentor, after the world boss
	accent: Color3, -- banners, map markers and buttons for this world
	sky: Color3, -- top row of the far layer, shown while the images load
	ground: Color3, -- average ground colour, shown while the images load
	far: string, -- image ids, 960 x 270, repeat sideways
	near: string,
	farSpeed: number, -- far layer scroll, as a share of the ground's speed
	nearTint: Color3?, -- the near layer is multiplied by this; no world needs it so far
}

local Worlds = {}

Worlds.LAYER_SIZE = Vector2.new(960, 270) -- px, both layers
Worlds.GROUND_LINE = 0.68 -- fraction of the height where the walkable ground starts

local rgb = Color3.fromRGB

Worlds.List = {
	{
		key = "Greenvale",
		name = "Greenvale Meadows",
		tagline = "Where the last keepers live",
		elements = { "Nature", "Fire" },
		gearSet = "Wildgrowth",
		intro = "Our nests stand empty, Keeper. But eggs are turning up in the fields again. Go and see.",
		victory = "The old mill is quiet. That cold wind comes from the north, and there are eggs in the snow.",
		accent = rgb(94, 178, 62),
		sky = rgb(79, 173, 237),
		ground = rgb(219, 175, 111),
		far = "rbxassetid://91134780948338",
		near = "rbxassetid://79403308538276",
		farSpeed = 0.2,
	},
	{
		key = "Frostfang",
		name = "Frostfang Peaks",
		tagline = "The mountain that never thaws",
		elements = { "Frost" },
		gearSet = "Glacier",
		intro = "Keepers froze their eggs here to hide them. Something was hunting them, even then.",
		victory = "Look under the ice: scorch marks. Follow them down to the old forges.",
		accent = rgb(92, 190, 235),
		sky = rgb(35, 73, 101),
		ground = rgb(200, 223, 232),
		far = "rbxassetid://92596679298965",
		near = "rbxassetid://108448802998516",
		farSpeed = 0.2,
	},
	{
		key = "Emberforge",
		name = "Emberforge",
		tagline = "Dragon armour was born here",
		elements = { "Fire", "Shadow" },
		gearSet = "Hellforged", -- key only (saves); players read gearSetName
		gearSetName = "Emberforged", -- renamed for the age rating (2026-12-25)
		intro = "This is where dragon armour was made. The smiths are gone, but the hammers still ring.",
		victory = "They were arming the dragons for a war. The last ones fled to the sea.",
		accent = rgb(240, 96, 40),
		sky = rgb(65, 26, 32),
		ground = rgb(71, 59, 52),
		far = "rbxassetid://82109073228995",
		near = "rbxassetid://108050083855066",
		farSpeed = 0.18,
	},
	{
		key = "Tidecrown",
		name = "Tidecrown Depths",
		tagline = "A palace the sea swallowed",
		elements = { "Frost", "Storm" },
		gearSet = "Abyssal",
		intro = "Breathe easy, the pearl keeps you dry. A dragon queen ruled here before the water came.",
		victory = "She sank her own palace to keep something out. The fairies may remember what.",
		accent = rgb(40, 190, 190),
		sky = rgb(87, 193, 208),
		ground = rgb(221, 203, 166),
		far = "rbxassetid://120796397912061",
		near = "rbxassetid://85239882220461",
		farSpeed = 0.18,
	},
	{
		key = "CrystalFae",
		name = "Crystal Fae Woods",
		tagline = "The forest remembers everything",
		elements = { "Nature", "Light" },
		gearSet = "Faebloom",
		intro = "Every crystal here holds a memory. Listen, and you can hear wings.",
		victory = "The crystals all end on the same night: every egg in the world going silent.",
		accent = rgb(214, 104, 214),
		sky = rgb(164, 114, 157),
		ground = rgb(67, 145, 125),
		far = "rbxassetid://87209225688939",
		near = "rbxassetid://88149988333597",
		farSpeed = 0.2,
	},
	{
		key = "StormSpires",
		name = "Storm Spires",
		tagline = "The sky broke here first",
		elements = { "Storm" },
		gearSet = "Tempest",
		intro = "The dragons made their stand on these rocks. The storm has not stopped since.",
		victory = "They held it back long enough for some to climb higher. Up through the clouds, then.",
		accent = rgb(246, 200, 60),
		sky = rgb(40, 51, 72),
		ground = rgb(99, 109, 119),
		far = "rbxassetid://129074316415589",
		near = "rbxassetid://92972405335770",
		farSpeed = 0.15,
	},
	{
		key = "Skyhaven",
		name = "Skyhaven Heaven",
		tagline = "Above the last cloud",
		elements = { "Light" },
		gearSet = "Seraphic",
		intro = "They say no dragon ever died here. So why are the gates locked from the inside?",
		victory = "The guardians weren't keeping us out. They were holding a door shut. It's open now.",
		accent = rgb(250, 206, 96),
		sky = rgb(179, 206, 213),
		ground = rgb(227, 213, 183),
		far = "rbxassetid://133064298615613",
		near = "rbxassetid://82893157771435",
		farSpeed = 0.15,
	},
	{
		key = "VoidRift",
		name = "The Void Rift",
		tagline = "Where the silence came from",
		elements = { "Shadow" },
		gearSet = "Voidborn",
		intro = "This is where it lives, the thing that eats eggs before they hatch. Stay close to your dragons.",
		victory = "Listen, Keeper. All over the world, eggs are cracking open. You brought them home.",
		accent = rgb(140, 92, 246),
		sky = rgb(28, 34, 63),
		ground = rgb(57, 62, 93),
		far = "rbxassetid://126598412230421",
		near = "rbxassetid://71448983691919",
		farSpeed = 0.12,
	},
} :: { World }

Worlds.COUNT = #Worlds.List

function Worlds.get(world: number): World
	return Worlds.List[math.clamp(world, 1, Worlds.COUNT)]
end

-- The name players read for a gear set key ("Hellforged" -> "Emberforged").
function Worlds.gearSetName(set: string): string
	for _, w in Worlds.List do
		if w.gearSet == set then
			return w.gearSetName or set
		end
	end
	return set
end

-- A world opens when the world boss of the one before it is beaten.
function Worlds.isUnlocked(world: number, bossesBeaten: { [string]: boolean }): boolean
	if world == 1 then
		return true
	end
	if world < 1 or world > Worlds.COUNT then
		return false
	end
	local boss = Bosses.forWorld(world - 1, "World")
	return boss ~= nil and bossesBeaten[boss] == true
end

return Worlds
