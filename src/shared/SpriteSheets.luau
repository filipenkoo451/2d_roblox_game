--!strict
-- Real sprite art uploaded to Roblox. A name listed here replaces its code-drawn
-- placeholder; anything missing falls back to PixelSprites' text grids.
-- Sources live in assets/sprites/. `flash` is a white silhouette of the same
-- sprite, used for the hit flash. `aura` (Epic and up) is a glow ring drawn
-- behind the dragon and pulsed in code. `size` is 128, or 192 for Legendary and up.

export type Sheet = { image: string, flash: string?, aura: string?, size: number }

local SpriteSheets: { [string]: Sheet } = {
	Ember = {
		image = "rbxassetid://107351735440021",
		flash = "rbxassetid://136679504415735",
		size = 128, -- px, square frame
	},
	Frostnip = {
		image = "rbxassetid://79827137690831",
		flash = "rbxassetid://71357167461794",
		size = 128,
	},
	Sproutwing = {
		image = "rbxassetid://121165146840794",
		flash = "rbxassetid://124395365661688",
		size = 128,
	},
	Mossling = {
		image = "rbxassetid://102703510048387",
		flash = "rbxassetid://89414526499952",
		size = 128,
	},
	Cinderpup = {
		image = "rbxassetid://89835878907350",
		flash = "rbxassetid://71567885649155",
		size = 128,
	},
	Clovertail = {
		image = "rbxassetid://93833459974104",
		flash = "rbxassetid://125305444604371",
		size = 128,
	},
	Hearthscale = {
		image = "rbxassetid://114643554783572",
		flash = "rbxassetid://90405132905557",
		size = 128,
	},
	Bramblefang = {
		image = "rbxassetid://88376760746300",
		flash = "rbxassetid://135406255313060",
		size = 128,
	},
	Sunpetal = {
		image = "rbxassetid://108136239702460",
		flash = "rbxassetid://82393277042316",
		size = 128,
	},
	Blazehorn = {
		image = "rbxassetid://73986655917354",
		flash = "rbxassetid://132945255830933",
		size = 128,
	},
}

return SpriteSheets
