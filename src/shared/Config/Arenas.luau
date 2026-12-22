--!strict
-- Special places for big fights and big moments: the arenas, the dark look for secret
-- bosses, and the pictures behind a summon or a rare hatch. Owned by Maps.
-- src/client/Background.luau draws the arenas; the UI shows the backdrops.
-- Notes: docs/design/worlds/worlds.md. Art: assets/backgrounds/arena_*.png, backdrop_*.png.

local rgb = Color3.fromRGB

-- The part of a world that Background needs, so an arena can stand in for one.
export type Look = {
	key: string, -- what moves in the air: Ambient.Worlds[key]
	accent: Color3,
	sky: Color3,
	ground: Color3,
	far: string, -- "" = not uploaded yet, and the fight stays in the ordinary world
	near: string,
	farSpeed: number,
	nearTint: Color3?, -- the near layer is multiplied by this; leave it out for the plain picture
}

local Arenas = {}

-- The server world boss: a ruined temple above the clouds, under a ring of old portals.
Arenas.WorldBoss = {
	key = "WorldBoss",
	accent = rgb(214, 104, 60),
	sky = rgb(42, 33, 62),
	ground = rgb(117, 98, 84),
	far = "rbxassetid://78235337245638",
	near = "rbxassetid://86960669400437",
	farSpeed = 0.15,
} :: Look

-- Boss Rush: a stadium at night.
Arenas.BossRush = {
	key = "BossRush",
	accent = rgb(206, 62, 46),
	sky = rgb(18, 28, 58),
	ground = rgb(232, 202, 142),
	far = "rbxassetid://88126360956986",
	near = "rbxassetid://99838149589144",
	farSpeed = 0.15,
	nearTint = rgb(205, 180, 205), -- the sandstone was drawn too bright for a night sky
} :: Look

-- A secret boss darkens the world it appears in. The layers are multiplied by these.
Arenas.Secret = {
	key = "Secret", -- in Ambient.Worlds
	far = rgb(120, 70, 165),
	near = rgb(105, 90, 160),
	fade = 0.8, -- seconds
	-- How much of the near tint a world gets, by world key; 1 if it isn't listed. These are
	-- dark already, and a dark dragon would melt into them.
	nearShare = { Emberforge = 0.35, StormSpires = 0.75, VoidRift = 0.45 } :: { [string]: number },
}

-- 480 x 270 pictures for full-screen moments, shown with ScaleType Crop and
-- ResampleMode Pixelated. The middle is dark and calm, for text and dragons.
Arenas.Backdrops = {
	Altar = "rbxassetid://128966773071783", -- behind a summon
	RareHatch = "rbxassetid://138954263931786", -- behind a Legendary or better egg; nearly grey, so it can be tinted
}

-- Where a fight takes place: a name for Background.setArena, or nil for the ordinary world.
-- mode is the fight's mode ("rush" or "worldBoss"), bossTier a tier from Bosses.luau.
function Arenas.forFight(bossTier: string?, mode: string?): string?
	if mode == "worldBoss" then
		return "WorldBoss"
	elseif mode == "rush" then
		return "BossRush"
	elseif bossTier == "Secret" then
		return "Secret"
	end
	return nil
end

return Arenas
