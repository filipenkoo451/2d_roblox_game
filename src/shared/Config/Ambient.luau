--!strict
-- What moves in each world: petals, snow, embers, bubbles, clouds and fish, and the
-- curtain that covers a trip to another world. Owned by Maps; drawn by
-- src/client/Background.luau. Notes: docs/design/worlds/worlds.md.
--
-- Distances are screen heights and times are seconds. Positive drift goes right,
-- positive rise goes up.

local rgb = Color3.fromRGB

export type Sprite = {
	frames: { Vector2 }, -- top-left corners in the sheet; more than one is an animation
	size: Vector2, -- art pixels
}

-- Many small things, spread over the whole screen.
export type Motes = {
	sprites: { string }, -- keys in Ambient.Sprites, handed out in turn
	colors: { Color3 },
	count: number,
	rise: number,
	drift: number,
	sway: number, -- how far it swings from side to side
	fps: number?, -- animation speed
	twinkle: boolean?, -- fades in and out
	alpha: number?, -- 1 is solid
	distant: boolean?, -- behind the buildings, and none drawn bigger
}

-- A few big things between the sky and the buildings.
export type Drifter = {
	sprite: string,
	color: Color3,
	alpha: number,
	y: number, -- height of its middle, 0 is the top of the screen
	drift: number,
	scale: number?, -- whole numbers only, or the pixels turn uneven
	fps: number?,
	bob: number?, -- slow up and down
}

export type World = {
	motes: { Motes },
	drifters: { Drifter },
	lightning: boolean?, -- now and then the sky flashes
}

local Ambient = {}

-- assets/backgrounds/ambient/ambient.png, 256 x 128. "" = not uploaded yet: motes are
-- plain pixels until then, and there are no drifters.
Ambient.SHEET = "rbxassetid://86741406120717"

-- Limits, so a cheap phone keeps up. docs/design/worlds/ambient-check.luau tests them.
Ambient.MAX_MOTES = 30
Ambient.MAX_DRIFTERS = 5

-- Every third mote is this many times bigger, as if it were closer to the player.
Ambient.CLOSE_EVERY = 3
Ambient.CLOSE_SCALE = 2

Ambient.Curtain = { columns = 12, stagger = 0.02, slide = 0.28, hold = 0.12 }

local function cells(row: number, first: number, count: number): Sprite
	local frames: { Vector2 } = {}
	for i = 0, count - 1 do
		table.insert(frames, Vector2.new((first + i) * 16, row * 16))
	end
	return { frames = frames, size = Vector2.new(16, 16) }
end

local function cut(x: number, y: number, width: number, height: number): Sprite
	return { frames = { Vector2.new(x, y) }, size = Vector2.new(width, height) }
end

Ambient.Sprites = {
	Petal = cells(0, 0, 4),
	Leaf = cells(0, 4, 4),
	Flake = cells(1, 0, 1),
	SnowClump = cells(1, 1, 1),
	SnowDot = cells(1, 2, 1),
	Ember = cells(1, 3, 1),
	EmberGlow = cells(1, 4, 1),
	Firefly = cells(1, 5, 2),
	Rain = cells(1, 7, 1),
	Bubble = cells(2, 0, 1),
	BubbleSmall = cells(2, 1, 1),
	BubbleTiny = cells(2, 2, 1),
	Feather = cells(2, 3, 3),
	Shard = cells(2, 6, 2),
	Fish = cells(3, 0, 2),
	CloudWide = cut(0, 64, 107, 28),
	CloudLow = cut(109, 64, 107, 30),
	CloudWisp = cut(128, 0, 56, 13),
} :: { [string]: Sprite }

local WHITE = rgb(255, 255, 255)

-- By key from Worlds.luau, and from Arenas.luau at the end.
Ambient.Worlds = {
	Greenvale = {
		motes = {
			{ sprites = { "Petal" }, colors = { rgb(255, 196, 214), rgb(255, 244, 214) }, count = 9, rise = -0.07, drift = -0.09, sway = 0.03, fps = 4 },
			{ sprites = { "Leaf" }, colors = { rgb(150, 205, 80) }, count = 4, rise = -0.09, drift = -0.12, sway = 0.04, fps = 3 },
			{ sprites = { "Ember" }, colors = { rgb(255, 240, 150) }, count = 7, rise = 0.01, drift = -0.03, sway = 0.02, twinkle = true },
		},
		drifters = {
			{ sprite = "CloudWide", color = rgb(236, 248, 255), alpha = 1, y = 0.09, drift = -0.012 },
			{ sprite = "CloudWisp", color = rgb(236, 248, 255), alpha = 0.9, y = 0.2, drift = -0.007 },
			{ sprite = "CloudLow", color = rgb(236, 248, 255), alpha = 1, y = 0.13, drift = -0.016 },
		},
	},
	Frostfang = {
		motes = {
			{ sprites = { "SnowDot", "SnowClump", "SnowDot", "Flake" }, colors = { WHITE, rgb(215, 236, 250) }, count = 28, rise = -0.13, drift = -0.07, sway = 0.02 },
		},
		drifters = {
			{ sprite = "CloudWisp", color = rgb(150, 200, 225), alpha = 0.35, y = 0.34, drift = -0.02, scale = 2 },
			{ sprite = "CloudWide", color = rgb(150, 200, 225), alpha = 0.25, y = 0.42, drift = -0.013, scale = 2 },
		},
	},
	Emberforge = {
		motes = {
			{ sprites = { "Ember", "EmberGlow", "Ember" }, colors = { rgb(255, 150, 50), rgb(255, 214, 90) }, count = 20, rise = 0.15, drift = 0.03, sway = 0.025, twinkle = true },
			{ sprites = { "SnowDot" }, colors = { rgb(95, 80, 85) }, count = 6, rise = -0.05, drift = 0.04, sway = 0.03, alpha = 0.8 },
		},
		drifters = {
			{ sprite = "CloudWide", color = rgb(120, 45, 40), alpha = 0.7, y = 0.08, drift = 0.018, scale = 2 },
			{ sprite = "CloudLow", color = rgb(90, 35, 40), alpha = 0.6, y = 0.2, drift = 0.026 },
		},
	},
	Tidecrown = {
		motes = {
			{ sprites = { "BubbleTiny", "BubbleSmall", "BubbleTiny", "Bubble" }, colors = { rgb(200, 244, 255), WHITE }, count = 18, rise = 0.1, drift = 0, sway = 0.015, alpha = 0.85 },
		},
		drifters = {
			{ sprite = "Fish", color = rgb(255, 176, 80), alpha = 0.95, y = 0.3, drift = 0.06, fps = 5, bob = 0.012 },
			{ sprite = "Fish", color = rgb(255, 200, 110), alpha = 0.95, y = 0.34, drift = 0.055, fps = 5, bob = 0.01 },
			{ sprite = "Fish", color = rgb(110, 205, 220), alpha = 0.8, y = 0.2, drift = 0.035, fps = 3, bob = 0.015 },
			{ sprite = "Fish", color = rgb(20, 80, 110), alpha = 0.7, y = 0.14, drift = 0.02, fps = 2, bob = 0.01, scale = 2 },
		},
	},
	CrystalFae = {
		motes = {
			{ sprites = { "Firefly" }, colors = { rgb(255, 240, 150), rgb(160, 255, 240), rgb(255, 180, 240) }, count = 14, rise = 0.015, drift = 0.02, sway = 0.05, fps = 1.5, twinkle = true },
			{ sprites = { "Petal" }, colors = { rgb(240, 130, 190) }, count = 7, rise = -0.05, drift = -0.03, sway = 0.04, fps = 3 },
		},
		drifters = {
			{ sprite = "CloudWisp", color = rgb(255, 205, 240), alpha = 0.3, y = 0.56, drift = -0.015, scale = 3 },
			{ sprite = "CloudWide", color = rgb(255, 205, 240), alpha = 0.25, y = 0.6, drift = 0.01, scale = 2 },
		},
	},
	StormSpires = {
		motes = {
			{ sprites = { "Rain" }, colors = { rgb(170, 195, 230) }, count = 30, rise = -1.1, drift = -0.55, sway = 0, alpha = 0.7 },
		},
		drifters = {
			{ sprite = "CloudLow", color = rgb(70, 80, 100), alpha = 0.9, y = 0.06, drift = -0.05, scale = 2 },
			{ sprite = "CloudWide", color = rgb(95, 105, 128), alpha = 0.8, y = 0.2, drift = -0.035 },
			{ sprite = "CloudWisp", color = rgb(110, 122, 146), alpha = 0.6, y = 0.3, drift = -0.065, scale = 2 },
		},
		lightning = true,
	},
	Skyhaven = {
		motes = {
			{ sprites = { "Feather" }, colors = { WHITE, rgb(255, 246, 220) }, count = 6, rise = -0.045, drift = -0.03, sway = 0.06, fps = 1.5 },
			{ sprites = { "Ember", "EmberGlow" }, colors = { rgb(255, 226, 130), WHITE }, count = 14, rise = 0.03, drift = 0.02, sway = 0.02, twinkle = true },
		},
		drifters = {
			{ sprite = "CloudWide", color = rgb(255, 244, 222), alpha = 0.95, y = 0.1, drift = -0.014 },
			{ sprite = "CloudLow", color = rgb(255, 238, 208), alpha = 0.9, y = 0.38, drift = -0.022, scale = 2 },
			{ sprite = "CloudWisp", color = WHITE, alpha = 0.8, y = 0.22, drift = -0.009 },
		},
	},
	VoidRift = {
		motes = {
			{ sprites = { "Shard" }, colors = { rgb(120, 100, 190), rgb(90, 190, 215) }, count = 8, rise = 0.035, drift = -0.02, sway = 0.01, fps = 1.5 },
			{ sprites = { "EmberGlow", "Ember" }, colors = { rgb(120, 240, 255), rgb(190, 150, 255) }, count = 16, rise = 0.07, drift = -0.02, sway = 0.015, twinkle = true },
		},
		drifters = {
			{ sprite = "CloudWide", color = rgb(110, 60, 170), alpha = 0.22, y = 0.08, drift = 0.008, scale = 2 },
			{ sprite = "CloudWisp", color = rgb(50, 150, 170), alpha = 0.22, y = 0.42, drift = -0.012, scale = 2 },
		},
	},
	WorldBoss = {
		motes = {
			{ sprites = { "EmberGlow", "Ember" }, colors = { rgb(255, 190, 90), rgb(255, 130, 60), rgb(190, 130, 255) }, count = 22, rise = 0.12, drift = 0.05, sway = 0.03, twinkle = true },
		},
		drifters = {
			{ sprite = "CloudWide", color = rgb(150, 96, 130), alpha = 0.8, y = 0.52, drift = -0.015, scale = 2 },
			{ sprite = "CloudLow", color = rgb(196, 118, 104), alpha = 0.7, y = 0.6, drift = -0.022 },
		},
	},
	BossRush = {
		motes = {
			{ sprites = { "Ember", "EmberGlow", "Ember" }, colors = { rgb(255, 170, 60), rgb(255, 220, 120) }, count = 14, rise = 0.12, drift = 0.02, sway = 0.03, twinkle = true },
			{ sprites = { "Petal" }, colors = { rgb(226, 70, 56), rgb(255, 206, 84) }, count = 12, rise = -0.09, drift = -0.03, sway = 0.04, fps = 5 },
		},
		drifters = {
			{ sprite = "CloudWisp", color = rgb(130, 52, 70), alpha = 0.8, y = 0.12, drift = -0.008 },
		},
	},
	Secret = {
		motes = {
			{ sprites = { "EmberGlow", "Ember" }, colors = { rgb(200, 120, 255), rgb(255, 214, 110) }, count = 26, rise = 0.09, drift = -0.02, sway = 0.03, twinkle = true },
		},
		drifters = {},
	},
} :: { [string]: World }

return Ambient
