--!strict
-- What makes the fighters stand in the world and stay the clearest thing on screen: a haze
-- over the scenery behind them, a shadow under every creature and a thin dark edge around it.
-- Drawn by src/client/Background.luau (haze) and src/client/Grounding.luau (the rest).

local rgb = Color3.fromRGB

local Depth = {}

export type Haze = { color: Color3, strength: number } -- strength: 0 = none, 1 = hides the scenery

-- By key from Worlds.luau and Arenas.luau. Each colour is close to the place's own air: it
-- darkens pale places and lifts dark ones, so neither pale nor dark dragons melt into them.
Depth.Haze = {
	Greenvale = { color = rgb(96, 140, 170), strength = 0.18 },
	Frostfang = { color = rgb(30, 70, 110), strength = 0.3 },
	Emberforge = { color = rgb(130, 60, 45), strength = 0.18 },
	Tidecrown = { color = rgb(40, 110, 130), strength = 0.22 },
	CrystalFae = { color = rgb(95, 70, 130), strength = 0.22 },
	StormSpires = { color = rgb(80, 100, 140), strength = 0.24 },
	Skyhaven = { color = rgb(125, 140, 175), strength = 0.25 },
	VoidRift = { color = rgb(95, 90, 150), strength = 0.24 },
	WorldBoss = { color = rgb(95, 80, 130), strength = 0.22 },
	BossRush = { color = rgb(60, 70, 120), strength = 0.22 },
} :: { [string]: Haze }

-- { height on screen (0 = top), share of the strength }. It is thickest behind the fighters
-- and gone where the ground in front of them starts.
Depth.HAZE_SHAPE = { { 0, 0.15 }, { 0.3, 0.7 }, { 0.6, 1 }, { 0.685, 0.9 }, { 0.72, 0 }, { 1, 0 } }

Depth.SHADOW_COLOR = rgb(18, 24, 62)
Depth.SHADOW_CLEAR = 0.62 -- transparency of the soft outside; the middle is darker
Depth.SHADOW_CORE_CLEAR = 0.55 -- of the middle, on top of the outside
Depth.SHADOW_WIDTH = 1.25 -- times the width of the feet
Depth.SHADOW_RISE = 0.003 -- its middle lies this far above the feet line (screen heights)
-- Under a flier: smaller and fainter, on the ground below it.
Depth.FLY_WIDTH = 0.42 -- of its frame
Depth.FLY_CLEAR = 0.8
Depth.FLY_CORE_CLEAR = 0.8

Depth.EDGE_COLOR = rgb(12, 14, 38)
Depth.EDGE_CLEAR = 0.3

return Depth
