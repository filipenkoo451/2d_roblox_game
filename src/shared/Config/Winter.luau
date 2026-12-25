--!strict
-- The Christmas look of the worlds while the winter event runs: a picture with snow, light
-- strings and fir trees over the near layer, falling snow, and a cold tint. Owned by Maps;
-- drawn by src/client/Background.luau, switched on and off by src/client/UI/Snow.luau.
-- Notes: docs/design/worlds/worlds.md. Art: assets/backgrounds/winter/build_winter.py.

local Ambient = require(script.Parent:WaitForChild("Ambient"))

local rgb = Color3.fromRGB

export type Place = {
	picture: string, -- image id, 960 x 270 like the near layer; "" = not uploaded yet, only snow and tint show
	lights: { Vector2 }, -- bulbs in the picture that glow, in its pixels (printed by build_winter.py)
}

local Winter = {}

-- The layers are multiplied by these.
Winter.FAR_TINT = rgb(222, 232, 255)
Winter.NEAR_TINT = rgb(228, 236, 255)

-- Snow behind the dragons, from the back to the front. The biggest flakes fall in front of
-- them: FRONT_FLAKES below. Few enough in all for old phones; ambient-check tests it.
Winter.Snow = {
	{ sprites = { "SnowDot" }, colors = { rgb(214, 228, 246) }, count = 12, rise = -0.06, drift = -0.03, sway = 0.01, alpha = 0.7, distant = true },
	-- Every third one is drawn bigger, so the soft clump comes third.
	{ sprites = { "SnowDot", "Flake", "SnowClump" }, colors = { rgb(255, 255, 255), rgb(226, 240, 255) }, count = 18, rise = -0.12, drift = -0.05, sway = 0.025, alpha = 0.9 },
} :: { Ambient.Motes }

Winter.FRONT_FLAKES = 14

-- Snowy already: only the pictures and the front flakes are added.
Winter.OWN_SNOW = { Frostfang = true } :: { [string]: boolean }

-- What else is in the air makes way for the snow. It doesn't rain while it snows.
Winter.CLEAR_AIR = { StormSpires = true } :: { [string]: boolean }

Winter.LIGHT_COLOR = rgb(255, 214, 110)

local at = Vector2.new

-- By key from Worlds.luau and Arenas.luau.
Winter.Places = {
	Greenvale = {
		picture = "rbxassetid://81063012716415", -- winter/world1.png
		lights = { at(56, 89), at(144, 90), at(232, 98), at(320, 123), at(408, 114), at(496, 118), at(584, 120), at(672, 118), at(760, 104), at(848, 92), at(936, 89) },
	},
	Frostfang = {
		picture = "rbxassetid://135574871571115", -- winter/world2.png
		lights = { at(44, 92), at(132, 100), at(220, 104), at(308, 88), at(396, 77), at(484, 98), at(572, 82), at(660, 90), at(748, 103), at(836, 96), at(924, 88) },
	},
	Emberforge = {
		picture = "rbxassetid://79492844513751", -- winter/world3.png
		lights = { at(54, 63), at(142, 72), at(230, 81), at(318, 97), at(406, 67), at(494, 83), at(582, 80), at(670, 96), at(758, 58), at(846, 74), at(934, 59) },
	},
	Tidecrown = {
		picture = "rbxassetid://130953229264861", -- winter/world4.png
		lights = { at(36, 86), at(116, 80), at(204, 98), at(292, 64), at(380, 106), at(468, 122), at(556, 106), at(644, 81), at(732, 95), at(820, 92), at(908, 83) },
	},
	CrystalFae = {
		picture = "rbxassetid://107595828108998", -- winter/world5.png
		lights = { at(44, 122), at(132, 63), at(220, 70), at(308, 85), at(396, 69), at(484, 151), at(572, 68), at(660, 84), at(748, 73), at(836, 67), at(924, 124) },
	},
	StormSpires = {
		picture = "rbxassetid://138765808786148", -- winter/world6.png
		lights = { at(68, 80), at(156, 75), at(244, 72), at(332, 87), at(420, 66), at(508, 63), at(596, 86), at(684, 76), at(772, 63), at(860, 85), at(948, 89) },
	},
	Skyhaven = {
		picture = "rbxassetid://92579123178453", -- winter/world7.png
		lights = { at(42, 89), at(130, 106), at(218, 87), at(306, 107), at(394, 105), at(482, 87), at(570, 106), at(658, 105), at(746, 90), at(834, 107), at(922, 85) },
	},
	VoidRift = {
		picture = "rbxassetid://82412454908802", -- winter/world8.png
		lights = { at(57, 86), at(145, 111), at(233, 132), at(321, 122), at(409, 128), at(497, 120), at(585, 125), at(673, 132), at(761, 123), at(849, 88), at(937, 84) },
	},
	WorldBoss = {
		picture = "rbxassetid://132358966007597", -- winter/arena_worldboss.png
		lights = { at(70, 63), at(158, 92), at(246, 106), at(334, 98), at(422, 53), at(510, 61), at(598, 91), at(686, 100), at(774, 95), at(862, 74), at(950, 65) },
	},
	BossRush = {
		picture = "rbxassetid://82486789927808", -- winter/arena_bossrush.png
		lights = { at(44, 89), at(132, 94), at(220, 83), at(308, 74), at(396, 97), at(484, 89), at(572, 96), at(660, 71), at(748, 81), at(836, 94), at(924, 84) },
	},
} :: { [string]: Place }

return Winter
