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
	Sootling = {
		image = "rbxassetid://106191126100827",
		flash = "rbxassetid://139311653639762",
		size = 128,
	},
	Rivetpup = {
		image = "rbxassetid://138317706895516",
		flash = "rbxassetid://84849199018855",
		size = 128,
	},
	Gloomwick = {
		image = "rbxassetid://71041721700353",
		flash = "rbxassetid://98914231373923",
		size = 128,
	},
	Hexhorn = {
		image = "rbxassetid://125436320885990",
		flash = "rbxassetid://110334337737766",
		size = 128,
	},
	Forgeling = {
		image = "rbxassetid://102915873108296",
		flash = "rbxassetid://122018975867587",
		size = 128,
	},
	Obsidrake = {
		image = "rbxassetid://77268559349836",
		flash = "rbxassetid://82428375052573",
		aura = "rbxassetid://103693578610920",
		size = 128,
	},
	Crucibrax = {
		image = "rbxassetid://114258967546180",
		flash = "rbxassetid://77200055941305",
		aura = "rbxassetid://78157279351985",
		size = 192,
	},
	Umbravex = {
		image = "rbxassetid://138170289131137",
		flash = "rbxassetid://101446369275933",
		aura = "rbxassetid://109157890767991",
		size = 192,
	},
	Vulkarra = {
		image = "rbxassetid://114209390483754",
		flash = "rbxassetid://102259445267179",
		aura = "rbxassetid://103018356332538",
		size = 192,
	},
	Foamfin = {
		image = "rbxassetid://87798217064327",
		flash = "rbxassetid://80957194414694",
		size = 128,
	},
	Clamcub = {
		image = "rbxassetid://82742141505944",
		flash = "rbxassetid://72965807607839",
		size = 128,
	},
	Sparkeel = {
		image = "rbxassetid://113014584130016",
		flash = "rbxassetid://77005826659285",
		size = 128,
	},
	Coralhorn = {
		image = "rbxassetid://133703173407971",
		flash = "rbxassetid://104909016018115",
		size = 128,
	},
	Pearlwhisk = {
		image = "rbxassetid://92411940505332",
		flash = "rbxassetid://91965558317843",
		size = 128,
	},
	Tidelash = {
		image = "rbxassetid://123478336462147",
		flash = "rbxassetid://111893973749537",
		aura = "rbxassetid://136042319411768",
		size = 128,
	},
	Reefwarden = {
		image = "rbxassetid://107731925283700",
		flash = "rbxassetid://85241758672467",
		aura = "rbxassetid://121965118121865",
		size = 192,
	},
	Maelstryx = {
		image = "rbxassetid://131494176585380",
		flash = "rbxassetid://140594562769383",
		aura = "rbxassetid://117143888270474",
		size = 192,
	},
	Thalassor = {
		image = "rbxassetid://111480262366837",
		flash = "rbxassetid://127909130069343",
		aura = "rbxassetid://75571911317491",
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
