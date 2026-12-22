--!strict
-- Real sprite art uploaded to Roblox. A name listed here replaces its code-drawn
-- placeholder; anything missing falls back to PixelSprites' text grids.
-- Sources live in assets/sprites/. `flash` is a white silhouette of the same
-- sprite, used for the hit flash. `aura` (Epic and up) is a glow ring drawn
-- behind the dragon and pulsed in code. `size` is 128, or 192 for Legendary and up.
-- `offset` and `flashOffset` pick one frame out of an image that holds many sprites.

local EnemySheets = require(script.Parent:WaitForChild("EnemySheets"))

export type Sheet = { image: string, flash: string?, aura: string?, size: number, offset: Vector2?, flashOffset: Vector2? }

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
		image = "rbxassetid://98748524153650",
		flash = "rbxassetid://113163462116868",
		aura = "rbxassetid://115330018561029",
		size = 128,
	},
	Blazehorn = {
		image = "rbxassetid://135414138328658",
		flash = "rbxassetid://76202272254913",
		aura = "rbxassetid://74124761590258",
		size = 192,
	},
	Goldenroot = {
		image = "rbxassetid://70879873256142",
		flash = "rbxassetid://94092956780931",
		aura = "rbxassetid://72691825502743",
		size = 192,
	},
	Pyrecrest = {
		image = "rbxassetid://97409975279476",
		flash = "rbxassetid://127398740002858",
		aura = "rbxassetid://133457675406578",
		size = 192,
	},
	Glimmerfrost = {
		image = "rbxassetid://128862194282509",
		flash = "rbxassetid://114693685070750",
		size = 128,
	},
	Pinebrace = {
		image = "rbxassetid://108301514813862",
		flash = "rbxassetid://96321204782093",
		size = 128,
	},
	Crystalmane = {
		image = "rbxassetid://104711176633283",
		flash = "rbxassetid://104251134942414",
		aura = "rbxassetid://126498614865726",
		size = 128,
	},
	Glaciarch = {
		image = "rbxassetid://125446585414038",
		flash = "rbxassetid://107323421475684",
		aura = "rbxassetid://111556584070102",
		size = 192,
	},
	Tempestfang = {
		image = "rbxassetid://95775376011669",
		flash = "rbxassetid://117391969987172",
		aura = "rbxassetid://73805552833684",
		size = 192,
	},
	Borealyx = {
		image = "rbxassetid://120023193403679",
		flash = "rbxassetid://112378037469374",
		aura = "rbxassetid://122413615804158",
		size = 192,
	},
	Rimeclaw = {
		image = "rbxassetid://93934954910409",
		flash = "rbxassetid://70926640414122",
		size = 128,
	},
	Shardling = {
		image = "rbxassetid://126648613469794",
		flash = "rbxassetid://91543379374463",
		size = 128,
	},
	Snowpuff = {
		image = "rbxassetid://119506603976403",
		flash = "rbxassetid://108388648478073",
		size = 128,
	},
}

-- Enemies and bosses, by the `sprite` name in Config/Enemies and Config/Bosses.
for name, sheet in EnemySheets do
	SpriteSheets[name] = sheet
end

return SpriteSheets
