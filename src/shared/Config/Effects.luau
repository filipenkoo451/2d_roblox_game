--!strict
-- Attack effects: which pictures play, when, where and how big. Owned by the
-- Enemies and bosses area. src/client/EffectPlayer.luau plays these recipes, and
-- the look of each one is described in docs/design/effects/effects.md.
--
-- Times are seconds at 1x speed. Positions and heights are shares of the screen
-- height or width. Recipes are written for attacks that go left to right; the
-- player mirrors them for bosses.

export type Element = "Fire" | "Frost" | "Nature" | "Storm" | "Light" | "Shadow"

export type Image = {
	image: string, -- rbxassetid://..., or "" until it is uploaded (a soft shape plays instead)
	frame: number, -- px, square
	frames: number, -- 1 for a still; 4 is a 2 x 2 sheet, read left to right, top to bottom
}

-- Where a layer's x and y are measured from.
-- Ground: x from the left edge, y from the ground line (negative is up).
-- Target: the centre of each enemy hit. Caster: the attacker. Squad: each living ally.
export type Anchor = "Ground" | "Target" | "Caster" | "Squad"

export type Layer = {
	image: string, -- key in Effects.Images
	anchor: Anchor,
	at: number, -- when it appears
	life: number, -- how long it stays
	height: number, -- share of screen height; snapped to whole art pixels
	x: number?,
	y: number?,
	toX: number?, -- glides here over its life; nil stays put
	toY: number?,
	foot: boolean?, -- true: x, y is the bottom centre, for things that rise from the ground
	grow: { number }?, -- size multiplier, start and end
	spin: { number }?, -- degrees, start and end
	count: number?, -- repeats of this layer
	stepX: number?, -- distance between repeats
	stepT: number?, -- delay between repeats
	fadeIn: number?,
	fadeOut: number?,
	behind: boolean?, -- true: drawn behind the fighters
	ease: ("Linear" | "In" | "Out")?,
}

export type Recipe = {
	length: number, -- total seconds
	impactAt: number, -- when damage numbers, HP bars and deaths should show
	dim: number?, -- how dark the background gets, 0 to 1 (fighters stay bright)
	flash: number?, -- strength of the colour flash at impact, 0 to 1
	shake: { number }?, -- pixels, seconds; starts at impact
	layers: { Layer },
}

local Effects = {}

Effects.Elements = { "Fire", "Frost", "Nature", "Storm", "Light", "Shadow" } :: { Element }

-- Colours: main for flashes and stand-in shapes, glow for highlights.
Effects.Colors = {
	Fire = { main = Color3.fromRGB(255, 110, 40), glow = Color3.fromRGB(255, 225, 120) },
	Frost = { main = Color3.fromRGB(110, 200, 255), glow = Color3.fromRGB(230, 250, 255) },
	Nature = { main = Color3.fromRGB(100, 200, 70), glow = Color3.fromRGB(255, 190, 220) },
	Storm = { main = Color3.fromRGB(110, 110, 255), glow = Color3.fromRGB(255, 245, 130) },
	Light = { main = Color3.fromRGB(255, 215, 90), glow = Color3.fromRGB(255, 255, 235) },
	Shadow = { main = Color3.fromRGB(130, 60, 200), glow = Color3.fromRGB(235, 130, 255) },
} :: { [Element]: { main: Color3, glow: Color3 } }

Effects.Images = {} :: { [string]: Image }

-- Uploaded pictures (assets/sprites/effects/fx_*.png).
local ids: { [string]: string } = {
	BossSigil = "rbxassetid://97443930850135",
	HealBloom = "rbxassetid://106175180553343",
	ShieldDome = "rbxassetid://87317607422657",
	FireBurst = "rbxassetid://109267863674589",
	FireHero = "rbxassetid://136684245882060",
	FireRise = "rbxassetid://71780211255232",
	FireShot = "rbxassetid://135247543825842",
	FrostBurst = "rbxassetid://121460248958200",
	FrostHero = "rbxassetid://140472043736048",
	FrostRise = "rbxassetid://70374364833708",
	FrostShot = "rbxassetid://139252728094747",
	LightBurst = "rbxassetid://107306116183003",
	LightHero = "rbxassetid://106821747942093",
	LightRise = "rbxassetid://75725541688673",
	LightShot = "rbxassetid://77923932768855",
	NatureBurst = "rbxassetid://73417307010552",
	NatureHero = "rbxassetid://82690606210856",
	NatureRise = "rbxassetid://73374159973123",
	NatureShot = "rbxassetid://97696647513275",
	ShadowBurst = "rbxassetid://87941805040902",
	ShadowHero = "rbxassetid://117129720096708",
	ShadowRise = "rbxassetid://96223047043928",
	ShadowShot = "rbxassetid://115131041268514",
	StormBurst = "rbxassetid://98365312406411",
	StormHero = "rbxassetid://74716921134738",
	StormRise = "rbxassetid://118541929854149",
	StormShot = "rbxassetid://73718064103274",
}

for _, element in Effects.Elements do
	Effects.Images[element .. "Shot"] = { image = "", frame = 64, frames = 1 }
	Effects.Images[element .. "Burst"] = { image = "", frame = 128, frames = 4 }
	Effects.Images[element .. "Rise"] = { image = "", frame = 256, frames = 1 }
	Effects.Images[element .. "Hero"] = { image = "", frame = 256, frames = 1 }
end
Effects.Images.HealBloom = { image = "", frame = 128, frames = 4 }
Effects.Images.ShieldDome = { image = "", frame = 256, frames = 1 }
Effects.Images.BossSigil = { image = "", frame = 256, frames = 1 }
for name, id in ids do
	Effects.Images[name].image = id
end

-- Pacing rules -----------------------------------------------------------------

-- A squad fires an ultimate about every 1.5 seconds, so not every one can fill the
-- screen. A full one plays if none started in the last FULL_GAP seconds; the rest
-- use the short version. Bosses always get the full one.
Effects.FULL_GAP = 4
Effects.MAX_SPRITES = 40 -- on screen at once; extra ones are skipped
Effects.FLASH_GAP = 0.5 -- at most 2 colour flashes a second, for photosensitive players
Effects.MAX_FLASH = 0.3

-- Basic attacks ----------------------------------------------------------------

Effects.Shot = {
	travel = 0.15, -- seconds from dragon to enemy, as today
	height = 0.07,
	critScale = 1.5,
	spin = { Fire = 0, Frost = 360, Nature = 540, Storm = 0, Light = 180, Shadow = -360 } :: { [Element]: number },
}

Effects.Burst = { life = 0.28, height = 0.14, critHeight = 0.21 }

-- Ultimates --------------------------------------------------------------------

local function burstOnTargets(element: Element, at: number, height: number): Layer
	return { image = element .. "Burst", anchor = "Target", at = at, life = 0.4, height = height }
end

-- One big blast in the middle of the enemies at the moment of impact.
local function shockwave(element: Element, at: number): Layer
	return { image = element .. "Burst", anchor = "Ground", at = at, life = 0.45, height = 0.5, x = 0.7, y = -0.12, grow = { 0.7, 1.4 }, fadeOut = 0.12, ease = "Out" }
end

-- Fits every element: short version, played when a full one ran moments ago.
local function short(element: Element): Recipe
	return {
		length = 0.65,
		impactAt = 0.15,
		flash = 0.12,
		shake = { 6, 0.25 },
		layers = {
			{ image = element .. "Rise", anchor = "Target", at = 0, life = 0.5, height = 0.3, y = 0.08, foot = true, grow = { 0.5, 1 }, fadeOut = 0.2, ease = "Out" },
			burstOnTargets(element, 0.15, 0.25),
		},
	}
end

local full: { [Element]: Recipe } = {
	-- METEOR: a burning dragon-skull meteor drops from the top left, then fire
	-- geysers march across the ground.
	Fire = {
		length = 1.5,
		impactAt = 0.5,
		dim = 0.55,
		flash = 0.25,
		shake = { 16, 0.6 },
		layers = {
			{ image = "FireHero", anchor = "Ground", at = 0, life = 0.5, height = 0.71, x = 0.1, y = -0.8, toX = 0.72, toY = -0.2, grow = { 0.6, 1.4 }, ease = "In" } :: Layer,
			{ image = "FireRise", anchor = "Ground", at = 0.5, life = 0.55, height = 0.71, x = 0.53, y = 0.08, foot = true, count = 6, stepX = 0.084, stepT = 0.06, grow = { 0.4, 1 }, fadeOut = 0.25, ease = "Out" } :: Layer,
			shockwave("Fire", 0.5),
			burstOnTargets("Fire", 0.5, 0.24),
		},
	},
	-- FROZEN STAR: a giant ice crystal turns above the enemies, bursts, and
	-- spikes shoot up under them.
	Frost = {
		length = 1.6,
		impactAt = 0.65,
		dim = 0.5,
		flash = 0.25,
		shake = { 12, 0.5 },
		layers = {
			{ image = "FrostHero", anchor = "Ground", at = 0, life = 0.65, height = 0.71, x = 0.7, y = -0.42, grow = { 0.2, 1.2 }, spin = { -90, 15 }, fadeIn = 0.1, fadeOut = 0.08, ease = "Out" } :: Layer,
			{ image = "FrostRise", anchor = "Ground", at = 0.6, life = 0.7, height = 0.71, x = 0.53, y = 0.08, foot = true, count = 6, stepX = 0.084, stepT = 0.04, grow = { 0.3, 1 }, fadeOut = 0.3, ease = "Out" } :: Layer,
			shockwave("Frost", 0.65),
			burstOnTargets("Frost", 0.65, 0.24),
		},
	},
	-- WORLD BLOOM: a huge flower opens behind the enemies while thorned roots
	-- tear out of the ground.
	Nature = {
		length = 1.6,
		impactAt = 0.55,
		dim = 0.4,
		flash = 0.2,
		shake = { 12, 0.6 },
		layers = {
			{ image = "NatureHero", anchor = "Ground", at = 0, life = 1.4, height = 0.95, x = 0.7, y = -0.3, grow = { 0.1, 1 }, spin = { -45, 10 }, fadeOut = 0.35, behind = true, ease = "Out" } :: Layer,
			{ image = "NatureRise", anchor = "Ground", at = 0.35, life = 0.8, height = 0.71, x = 0.53, y = 0.09, foot = true, count = 6, stepX = 0.084, stepT = 0.05, grow = { 0.3, 1 }, fadeOut = 0.3, ease = "Out" } :: Layer,
			shockwave("Nature", 0.55),
			burstOnTargets("Nature", 0.55, 0.24),
		},
	},
	-- SKY SERPENT: a thunder dragon made of cloud crosses the sky and bolts fall
	-- under it.
	Storm = {
		length = 1.4,
		impactAt = 0.4,
		dim = 0.65,
		flash = 0.25,
		shake = { 14, 0.6 },
		layers = {
			{ image = "StormHero", anchor = "Ground", at = 0, life = 1.2, height = 0.95, x = 0, y = -0.4, toX = 0.9, fadeIn = 0.1, fadeOut = 0.3, behind = true } :: Layer,
			{ image = "StormRise", anchor = "Ground", at = 0.35, life = 0.22, height = 0.95, x = 0.53, y = 0.06, foot = true, count = 7, stepX = 0.07, stepT = 0.08, fadeOut = 0.12 } :: Layer,
			shockwave("Storm", 0.4),
			burstOnTargets("Storm", 0.4, 0.24),
		},
	},
	-- JUDGEMENT: a golden sun seal opens overhead and pillars of light come down.
	Light = {
		length = 1.6,
		impactAt = 0.6,
		dim = 0.35,
		flash = 0.25,
		shake = { 10, 0.5 },
		layers = {
			{ image = "LightHero", anchor = "Ground", at = 0, life = 1.4, height = 0.71, x = 0.7, y = -0.42, grow = { 0.3, 1 }, spin = { -120, 30 }, fadeIn = 0.15, fadeOut = 0.3, behind = true, ease = "Out" } :: Layer,
			{ image = "LightRise", anchor = "Ground", at = 0.55, life = 0.6, height = 0.95, x = 0.53, y = 0.08, foot = true, count = 5, stepX = 0.105, stepT = 0.05, fadeIn = 0.05, fadeOut = 0.3 } :: Layer,
			shockwave("Light", 0.6),
			burstOnTargets("Light", 0.6, 0.24),
		},
	},
	-- DEVOURING STAR: a black hole opens, claws drag at the enemies, and it
	-- collapses into the hit.
	Shadow = {
		length = 1.5,
		impactAt = 0.9,
		dim = 0.8,
		flash = 0.25,
		shake = { 18, 0.6 },
		layers = {
			{ image = "ShadowHero", anchor = "Ground", at = 0, life = 0.9, height = 0.95, x = 0.7, y = -0.3, grow = { 0.1, 1.2 }, spin = { 0, -300 }, fadeOut = 0.06, behind = true, ease = "Out" } :: Layer,
			{ image = "ShadowRise", anchor = "Ground", at = 0.3, life = 0.8, height = 0.71, x = 0.53, y = 0.09, foot = true, count = 6, stepX = 0.084, stepT = 0.05, grow = { 0.3, 1 }, fadeOut = 0.25, ease = "Out" } :: Layer,
			shockwave("Shadow", 0.9),
			burstOnTargets("Shadow", 0.9, 0.24),
		},
	},
}

Effects.Ultimates = {} :: { [Element]: { full: Recipe, short: Recipe } }
for element, recipe in full do
	Effects.Ultimates[element :: any] = { full = recipe, short = short(element :: any) }
end

-- Support ultimates: same for every element, tinted with its colour.
Effects.Support = {
	Heal = {
		length = 1.0,
		impactAt = 0.3,
		flash = 0.15,
		layers = {
			{ image = "HealBloom", anchor = "Squad", at = 0, life = 0.8, height = 0.36, y = -0.07, stepT = 0.08, fadeOut = 0.2 } :: Layer,
		},
	},
	Shield = {
		length = 1.0,
		impactAt = 0.25,
		flash = 0.15,
		layers = {
			-- One giant ring of scales that opens behind the whole squad.
			{ image = "ShieldDome", anchor = "Ground", at = 0, life = 0.95, height = 0.71, x = 0.295, y = -0.08, grow = { 0.3, 1 }, spin = { -30, 0 }, fadeIn = 0.1, fadeOut = 0.35, behind = true, ease = "Out" } :: Layer,
		},
	},
} :: { [string]: Recipe }

-- World and secret bosses: a sigil burns behind the boss, then its element's
-- ultimate hits the squad, bigger and darker.
Effects.BossWarning = 0.45 -- seconds the sigil shows before the attack starts
Effects.BossSigil = {
	image = "BossSigil",
	anchor = "Caster",
	at = 0,
	life = 1.2,
	height = 0.95,
	grow = { 0.4, 1.05 },
	spin = { 0, 60 },
	fadeIn = 0.15,
	fadeOut = 0.4,
	behind = true,
	ease = "Out",
} :: Layer

local bossRecipes: { [Element]: Recipe } = {}
for element, base in full do
	local layers = { Effects.BossSigil }
	for _, layer in base.layers do
		local later = table.clone(layer)
		later.at += Effects.BossWarning
		table.insert(layers, later)
	end
	bossRecipes[element :: any] = {
		length = base.length + Effects.BossWarning,
		impactAt = base.impactAt + Effects.BossWarning,
		dim = math.min(0.85, (base.dim or 0) + 0.15),
		flash = base.flash,
		shake = { 20, 0.7 },
		layers = layers,
	}
end
Effects.BossSpecials = bossRecipes

-- Picks a dragon ultimate's recipe. `target` is Dragons.Target.
function Effects.ultimateFor(element: Element, target: string, wantFull: boolean): Recipe
	local support = Effects.Support[target]
	if support then
		return support
	end
	local set = Effects.Ultimates[element]
	return if wantFull then set.full else set.short
end

-- Picks a boss skill's recipe: the special for skills that hit everyone from a
-- World or Secret boss, the short one for everything else.
function Effects.bossSkillFor(element: Element, tier: string?, target: string): Recipe
	if target == "All" and (tier == "World" or tier == "Secret") then
		return Effects.BossSpecials[element]
	end
	return Effects.Ultimates[element].short
end

return Effects
