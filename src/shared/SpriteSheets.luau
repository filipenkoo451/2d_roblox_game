--!strict
-- Real sprite art uploaded to Roblox. A name listed here replaces its code-drawn
-- placeholder; anything missing falls back to PixelSprites' text grids.
-- Sources live in assets/sprites/. `flash` is a white silhouette of the same
-- sprite, used for the hit flash. `aura` (Epic and up) is a glow ring drawn
-- behind the dragon and pulsed in code. `size` is 128, or 192 for Legendary and up.
-- `shades` is the colourless picture merged dragons are coloured from (MergeLook).
-- `offset` and `flashOffset` pick one frame out of an image that holds many sprites.
-- `bust` (some 192 px dragons) is where the head sits in the frame, for close-up
-- portraits of dragons that don't carry their head in the top right corner.

local EnemySheets = require(script.Parent:WaitForChild("EnemySheets"))

export type Sheet = { image: string, flash: string?, shades: string?, aura: string?, size: number, offset: Vector2?, flashOffset: Vector2?, bust: Vector2?, flies: boolean?, frames: { [string]: { Vector2 } }?, fps: number? }

-- flies = true: the picture shows the dragon in the air (no feet on the ground), so the
-- squad layout can raise it above the ground dragons. Left out = stands on the ground.
-- bust = head centre in frame px, for portraits and for keeping heads uncovered.
-- frames (animated dragons): lists of cells in the sheet, e.g. idle = { (0,0), (1,0), ... } and
-- walk = { (0,1), (1,1), (0,1), (2,1) }. A cell's ImageRectOffset is cell * size; the flash sheet
-- uses the same grid. Left out = a still dragon. fps = frames per second (default 8).
local SpriteSheets: { [string]: Sheet } = {
	Ember = {
		image = "rbxassetid://81474341392016", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://77800431369664",
		shades = "rbxassetid://119315561285954", -- merge/ember.png
		size = 128, -- px, square frame
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(108, 67), -- open-mouth frame: where the shot starts, in frame px
	},
	Frostnip = {
		image = "rbxassetid://76844170705816", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://94866780041595",
		shades = "rbxassetid://137597848178051", -- merge/frostnip.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(92, 90), -- open-mouth frame: where the shot starts, in frame px
	},
	Sproutwing = {
		image = "rbxassetid://132872517963715", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://78417320034175",
		shades = "rbxassetid://107300189241899", -- merge/sproutwing.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(91, 88), -- open-mouth frame: where the shot starts, in frame px
	},
	Mossling = {
		image = "rbxassetid://131652170715517", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://110696560696350",
		shades = "rbxassetid://92731777419833", -- merge/mossling.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(96, 92), -- open-mouth frame: where the shot starts, in frame px
	},
	Cinderpup = {
		image = "rbxassetid://106681036462885", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://96640368402046",
		shades = "rbxassetid://86004033561960", -- merge/cinderpup.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(92, 90), -- open-mouth frame: where the shot starts, in frame px
	},
	Clovertail = {
		image = "rbxassetid://97566258409964", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://82325361789742",
		shades = "rbxassetid://82219330955527", -- merge/clovertail.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(100, 79), -- open-mouth frame: where the shot starts, in frame px
	},
	Hearthscale = {
		image = "rbxassetid://120938459197868", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://126277668502066",
		shades = "rbxassetid://90227673852472", -- merge/hearthscale.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(97, 88), -- open-mouth frame: where the shot starts, in frame px
	},
	Bramblefang = {
		image = "rbxassetid://98100967954299", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://129748696782515",
		shades = "rbxassetid://130031731107212", -- merge/bramblefang.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(101, 90), -- open-mouth frame: where the shot starts, in frame px
	},
	Sunpetal = {
		image = "rbxassetid://91648186490007", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://115433068651544",
		shades = "rbxassetid://91075335085202", -- merge/sunpetal.png
		aura = "rbxassetid://115330018561029",
		size = 128,
		bust = Vector2.new(103, 62), -- head centre in the frame, for close-up portraits
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(112, 65), -- open-mouth frame: where the shot starts, in frame px
	},
	Blazehorn = {
		image = "rbxassetid://118104386249826", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://117920425510790",
		shades = "rbxassetid://96817887980468", -- merge/blazehorn.png
		aura = "rbxassetid://74124761590258",
		size = 192,
		bust = Vector2.new(157, 55), -- head centre in the frame, for close-up portraits
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(176, 66), -- open-mouth frame: where the shot starts, in frame px
	},
	Goldenroot = {
		image = "rbxassetid://72048271359675", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://87583688967687",
		shades = "rbxassetid://79244635510281", -- merge/goldenroot.png
		aura = "rbxassetid://72691825502743",
		size = 192,
		bust = Vector2.new(160, 75), -- head centre in the frame, for close-up portraits
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(175, 75), -- open-mouth frame: where the shot starts, in frame px
	},
	Pyrecrest = {
		image = "rbxassetid://121545892213857", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://118976736911080",
		shades = "rbxassetid://126337609986905", -- merge/pyrecrest.png
		aura = "rbxassetid://133457675406578",
		size = 192,
		bust = Vector2.new(167, 67), -- head centre in the frame, for close-up portraits
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(180, 63), -- open-mouth frame: where the shot starts, in frame px
	},
	Glimmerfrost = {
		image = "rbxassetid://118358141515253", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://113960102929637",
		shades = "rbxassetid://116484403066697", -- merge/glimmerfrost.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(94, 85), -- open-mouth frame: where the shot starts, in frame px
	},
	Pinebrace = {
		image = "rbxassetid://104567146054270", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://124337698091518",
		shades = "rbxassetid://86250241764001", -- merge/pinebrace.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(94, 90), -- open-mouth frame: where the shot starts, in frame px
	},
	Crystalmane = {
		image = "rbxassetid://108543282151218", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://100520627032747",
		shades = "rbxassetid://73734470134127", -- merge/crystalmane.png
		aura = "rbxassetid://126498614865726",
		size = 128,
		bust = Vector2.new(83, 50), -- head centre in the frame, for close-up portraits
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(101, 58), -- open-mouth frame: where the shot starts, in frame px
	},
	Glaciarch = {
		image = "rbxassetid://126835998631787", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://120779824787483",
		shades = "rbxassetid://78819000592186", -- merge/glaciarch.png
		aura = "rbxassetid://111556584070102",
		size = 192,
		bust = Vector2.new(100, 50), -- head centre in the frame, for close-up portraits
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(113, 62), -- open-mouth frame: where the shot starts, in frame px
	},
	Tempestfang = {
		image = "rbxassetid://90237950805422", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://75049707370608",
		shades = "rbxassetid://86441268010387", -- merge/tempestfang.png
		aura = "rbxassetid://73805552833684",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(150, 122), -- head centre in the frame, for close-up portraits
		flies = true, -- Filip 2026-12-23: wings spread, it flies
		mouth = Vector2.new(154, 130), -- open-mouth frame: where the shot starts, in frame px
	},
	Borealyx = {
		image = "rbxassetid://132949486056021", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://117296073225727",
		shades = "rbxassetid://135909177218680", -- merge/borealyx.png
		aura = "rbxassetid://122413615804158",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(158, 78), -- head centre in the frame, for close-up portraits
		flies = true, -- wings spread or floating: stands above the squad in battle
		mouth = Vector2.new(165, 92), -- open-mouth frame: where the shot starts, in frame px
	},
	Sootling = {
		image = "rbxassetid://120749043595584", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://92280994091287",
		shades = "rbxassetid://110244227433671", -- merge/sootling.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(93, 88), -- open-mouth frame: where the shot starts, in frame px
	},
	Rivetpup = {
		image = "rbxassetid://83863070094989", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://103765052968065",
		shades = "rbxassetid://123690036567078", -- merge/rivetpup.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(88, 86), -- open-mouth frame: where the shot starts, in frame px
	},
	Gloomwick = {
		image = "rbxassetid://140124567624208", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://72799158324577",
		shades = "rbxassetid://102292566959928", -- merge/gloomwick.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(88, 93), -- open-mouth frame: where the shot starts, in frame px
	},
	Hexhorn = {
		image = "rbxassetid://117661260810039", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://117042565012704",
		shades = "rbxassetid://138548677525750", -- merge/hexhorn.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(92, 102), -- open-mouth frame: where the shot starts, in frame px
	},
	Forgeling = {
		image = "rbxassetid://95218344989661", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://71425229570174",
		shades = "rbxassetid://96046488063886", -- merge/forgeling.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(97, 84), -- open-mouth frame: where the shot starts, in frame px
	},
	Obsidrake = {
		image = "rbxassetid://102320926953727", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://124316292282130",
		shades = "rbxassetid://97113610861301", -- merge/obsidrake.png
		aura = "rbxassetid://103693578610920",
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(110, 72), -- head centre in the frame, for close-up portraits
		mouth = Vector2.new(114, 73), -- open-mouth frame: where the shot starts, in frame px
	},
	Crucibrax = {
		image = "rbxassetid://80303826647697", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://119299792245225",
		shades = "rbxassetid://87405743689198", -- merge/crucibrax.png
		aura = "rbxassetid://78157279351985",
		size = 192,
		bust = Vector2.new(150, 115), -- head centre in the frame, for close-up portraits
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(170, 114), -- open-mouth frame: where the shot starts, in frame px
	},
	Umbravex = {
		image = "rbxassetid://105239777005226", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://102097324514276",
		shades = "rbxassetid://100156069777672", -- merge/umbravex.png
		aura = "rbxassetid://109157890767991",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(150, 140), -- head centre in the frame, for close-up portraits
		flies = true, -- Filip 2026-12-23: wings spread, it flies
		mouth = Vector2.new(153, 174), -- open-mouth frame: where the shot starts, in frame px
	},
	Vulkarra = {
		image = "rbxassetid://118414278707074", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://100937595371362",
		shades = "rbxassetid://104921529951121", -- merge/vulkarra.png
		aura = "rbxassetid://103018356332538",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(132, 48), -- head centre in the frame, for close-up portraits
		mouth = Vector2.new(140, 67), -- open-mouth frame: where the shot starts, in frame px
	},
	Foamfin = {
		image = "rbxassetid://89596196011424", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://139198630065226",
		shades = "rbxassetid://126554326750695", -- merge/foamfin.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(91, 85), -- open-mouth frame: where the shot starts, in frame px
	},
	Clamcub = {
		image = "rbxassetid://123989520006987", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://88524046324388",
		shades = "rbxassetid://84736755609745", -- merge/clamcub.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(97, 79), -- open-mouth frame: where the shot starts, in frame px
	},
	Sparkeel = {
		image = "rbxassetid://121243338456531", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://92445741925125",
		shades = "rbxassetid://89035313194914", -- merge/sparkeel.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(99, 91), -- open-mouth frame: where the shot starts, in frame px
	},
	Coralhorn = {
		image = "rbxassetid://95241798488569", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://84911749622615",
		shades = "rbxassetid://75635444073657", -- merge/coralhorn.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(101, 103), -- open-mouth frame: where the shot starts, in frame px
	},
	Pearlwhisk = {
		image = "rbxassetid://123905858029176", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://116553881637967",
		shades = "rbxassetid://115422203353103", -- merge/pearlwhisk.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(99, 65), -- open-mouth frame: where the shot starts, in frame px
	},
	Tidelash = {
		image = "rbxassetid://83428314236904", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://83038429732563",
		shades = "rbxassetid://125050852004475", -- merge/tidelash.png
		aura = "rbxassetid://136042319411768",
		size = 128,
		bust = Vector2.new(97, 49), -- head centre in the frame, for close-up portraits
		flies = true, -- wings spread or floating: stands above the squad in battle
		frames = { idle = { Vector2.new(0, 0), Vector2.new(1, 0) }, walk = { Vector2.new(0, 0), Vector2.new(1, 0) }, attack = { Vector2.new(3, 1) } },
		fps = 6, -- two-drawing wing beat, slower so it reads as a flap
		mouth = Vector2.new(108, 51), -- open-mouth frame: where the shot starts, in frame px
	},
	Reefwarden = {
		image = "rbxassetid://82228810895319", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://86776146709284",
		shades = "rbxassetid://121577709235394", -- merge/reefwarden.png
		aura = "rbxassetid://121965118121865",
		size = 192,
		bust = Vector2.new(150, 130), -- head centre in the frame, for close-up portraits
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(178, 132), -- open-mouth frame: where the shot starts, in frame px
	},
	Maelstryx = {
		image = "rbxassetid://85763665857156", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://121893219032281",
		shades = "rbxassetid://90681979207102", -- merge/maelstryx.png
		aura = "rbxassetid://117143888270474",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(112, 60), -- head centre in the frame, for close-up portraits
		mouth = Vector2.new(145, 64), -- open-mouth frame: where the shot starts, in frame px
	},
	Thalassor = {
		image = "rbxassetid://116746633295606", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://129685438463076",
		shades = "rbxassetid://115586508238966", -- merge/thalassor.png
		aura = "rbxassetid://75571911317491",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(150, 112), -- head centre in the frame, for close-up portraits
		flies = true, -- wings spread or floating: stands above the squad in battle
		mouth = Vector2.new(164, 133), -- open-mouth frame: where the shot starts, in frame px
	},
	Mosspip = {
		image = "rbxassetid://137793979092450", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://139536813756856",
		shades = "rbxassetid://114914805234005", -- merge/mosspip.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(97, 75), -- open-mouth frame: where the shot starts, in frame px
	},
	Glintkit = {
		image = "rbxassetid://104320129446731", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://95720168154010",
		shades = "rbxassetid://106205363833949", -- merge/glintkit.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(97, 91), -- open-mouth frame: where the shot starts, in frame px
	},
	Dewwing = {
		image = "rbxassetid://104918233027389", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://88258307334935",
		shades = "rbxassetid://137230199405598", -- merge/dewwing.png
		size = 128,
		flies = true, -- wings spread or floating: stands above the squad in battle
		frames = { idle = { Vector2.new(0, 0), Vector2.new(1, 0) }, walk = { Vector2.new(0, 0), Vector2.new(1, 0) }, attack = { Vector2.new(3, 1) } },
		fps = 6, -- two-drawing wing beat, slower so it reads as a flap
		mouth = Vector2.new(95, 76), -- open-mouth frame: where the shot starts, in frame px
	},
	Bloomhorn = {
		image = "rbxassetid://121557866596451", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://90127143605914",
		shades = "rbxassetid://107382843979276", -- merge/bloomhorn.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(100, 88), -- open-mouth frame: where the shot starts, in frame px
	},
	Lumiwing = {
		image = "rbxassetid://111093939283003", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://76019806008245",
		shades = "rbxassetid://134142776071076", -- merge/lumiwing.png
		size = 128,
		flies = true, -- wings spread or floating: stands above the squad in battle
		frames = { idle = { Vector2.new(0, 0), Vector2.new(1, 0) }, walk = { Vector2.new(0, 0), Vector2.new(1, 0) }, attack = { Vector2.new(3, 1) } },
		fps = 6, -- two-drawing wing beat, slower so it reads as a flap
		mouth = Vector2.new(99, 85), -- open-mouth frame: where the shot starts, in frame px
	},
	Prismoth = {
		image = "rbxassetid://126216739185713", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://121884903600313",
		shades = "rbxassetid://81044210820694", -- merge/prismoth.png
		aura = "rbxassetid://139705956168369",
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(80, 45), -- head centre in the frame, for close-up portraits
		flies = true, -- wings spread or floating: stands above the squad in battle
		mouth = Vector2.new(87, 57), -- open-mouth frame: where the shot starts, in frame px
	},
	Elderbark = {
		image = "rbxassetid://83965594766414", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://98464131847476",
		shades = "rbxassetid://99456660174769", -- merge/elderbark.png
		aura = "rbxassetid://80597379051605",
		size = 192,
		bust = Vector2.new(135, 38), -- head centre in the frame, for close-up portraits
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(142, 62), -- open-mouth frame: where the shot starts, in frame px
	},
	Aurelith = {
		image = "rbxassetid://134283792363653", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://95766050894770",
		shades = "rbxassetid://101998795540392", -- merge/aurelith.png
		aura = "rbxassetid://76545660196461",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(118, 52), -- head centre in the frame, for close-up portraits
		flies = true, -- wings spread or floating: stands above the squad in battle
		mouth = Vector2.new(135, 58), -- open-mouth frame: where the shot starts, in frame px
	},
	Prismara = {
		image = "rbxassetid://79617677780177", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://111876939153647",
		shades = "rbxassetid://75695540615355", -- merge/prismara.png
		aura = "rbxassetid://83097429393462",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(125, 45), -- head centre in the frame, for close-up portraits
		mouth = Vector2.new(121, 61), -- open-mouth frame: where the shot starts, in frame px
	},
	Zapling = {
		image = "rbxassetid://78801270348300", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://79058615872748",
		shades = "rbxassetid://96538242131079", -- merge/zapling.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(95, 83), -- open-mouth frame: where the shot starts, in frame px
	},
	Puffcloud = {
		image = "rbxassetid://80297781953698", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://98520021602033",
		shades = "rbxassetid://72901508002958", -- merge/puffcloud.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(97, 75), -- open-mouth frame: where the shot starts, in frame px
	},
	Gustlet = {
		image = "rbxassetid://99323587407038", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://127871457283291",
		shades = "rbxassetid://73232873746447", -- merge/gustlet.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		flies = true, -- wings spread or floating: stands above the squad in battle
		mouth = Vector2.new(93, 73), -- open-mouth frame: where the shot starts, in frame px
	},
	Rockvolt = {
		image = "rbxassetid://133949541187899", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://98091089054555",
		shades = "rbxassetid://78993454467580", -- merge/rockvolt.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(96, 89), -- open-mouth frame: where the shot starts, in frame px
	},
	Stormpaw = {
		image = "rbxassetid://122998299687793", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://120323318940018",
		shades = "rbxassetid://81480549183471", -- merge/stormpaw.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(92, 86), -- open-mouth frame: where the shot starts, in frame px
	},
	Galeharrow = {
		image = "rbxassetid://109403659664873", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://99364747380877",
		shades = "rbxassetid://108062140927749", -- merge/galeharrow.png
		aura = "rbxassetid://127920810061339",
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(112, 93), -- head centre in the frame, for close-up portraits
		mouth = Vector2.new(114, 98), -- open-mouth frame: where the shot starts, in frame px
	},
	Spirecrag = {
		image = "rbxassetid://125546658447605", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://117545397030327",
		shades = "rbxassetid://128181032643754", -- merge/spirecrag.png
		aura = "rbxassetid://128161542225518",
		size = 192,
		bust = Vector2.new(150, 125), -- head centre in the frame, for close-up portraits
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(177, 149), -- open-mouth frame: where the shot starts, in frame px
	},
	Cyclorax = {
		image = "rbxassetid://127542592057998", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://88183631925836",
		shades = "rbxassetid://94316482241872", -- merge/cyclorax.png
		aura = "rbxassetid://111241405871933",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(102, 45), -- head centre in the frame, for close-up portraits
		flies = true, -- wings spread or floating: stands above the squad in battle
		mouth = Vector2.new(113, 43), -- open-mouth frame: where the shot starts, in frame px
	},
	Voltharion = {
		image = "rbxassetid://134166682326214", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://114499099120981",
		shades = "rbxassetid://113931181022020", -- merge/voltharion.png
		aura = "rbxassetid://112939019684199",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(168, 100), -- head centre in the frame, for close-up portraits
		flies = true, -- wings spread or floating: stands above the squad in battle
		mouth = Vector2.new(177, 114), -- open-mouth frame: where the shot starts, in frame px
	},
	Halopup = {
		image = "rbxassetid://113762001323778", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://84217482631372",
		shades = "rbxassetid://86580378603035", -- merge/halopup.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(90, 90), -- open-mouth frame: where the shot starts, in frame px
	},
	Featherkin = {
		image = "rbxassetid://134372323531125", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://88670906832166",
		shades = "rbxassetid://81670937141648", -- merge/featherkin.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(89, 78), -- open-mouth frame: where the shot starts, in frame px
	},
	Chimeling = {
		image = "rbxassetid://89974164141387", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://110098349021292",
		shades = "rbxassetid://82189501593435", -- merge/chimeling.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(94, 87), -- open-mouth frame: where the shot starts, in frame px
	},
	Sunspark = {
		image = "rbxassetid://101123714245450", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://92597141164824",
		shades = "rbxassetid://129446979741625", -- merge/sunspark.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(91, 87), -- open-mouth frame: where the shot starts, in frame px
	},
	Dawnfeather = {
		image = "rbxassetid://136351704957956", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://103650405481701",
		shades = "rbxassetid://102230789997448", -- merge/dawnfeather.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(100, 77), -- open-mouth frame: where the shot starts, in frame px
	},
	Pegasyr = {
		image = "rbxassetid://128016791133181", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://92590929598253",
		shades = "rbxassetid://86626459910915", -- merge/pegasyr.png
		aura = "rbxassetid://78455396012982",
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(114, 62), -- head centre in the frame, for close-up portraits
		flies = true, -- wings spread or floating: stands above the squad in battle
		mouth = Vector2.new(115, 68), -- open-mouth frame: where the shot starts, in frame px
	},
	Solmane = {
		image = "rbxassetid://104914815391091", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://124551315577791",
		shades = "rbxassetid://88742906955199", -- merge/solmane.png
		aura = "rbxassetid://127154689075550",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(143, 90), -- head centre in the frame, for close-up portraits
		mouth = Vector2.new(151, 102), -- open-mouth frame: where the shot starts, in frame px
	},
	Empyrix = {
		image = "rbxassetid://126722366397278", -- sheet: 4 x 2 cells, 6-step wing beat (5 drawings), open mouth in (3, 1)
		flash = "rbxassetid://135301810215125",
		shades = "rbxassetid://72189375373128", -- merge/empyrix.png
		aura = "rbxassetid://101699555833129",
		size = 192,
		bust = Vector2.new(133, 59), -- head centre in the frame, for close-up portraits
		flies = true, -- wings spread or floating: stands above the squad in battle
		frames = { idle = { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(2, 0), Vector2.new(3, 0), Vector2.new(2, 0), Vector2.new(0, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(142, 63), -- open-mouth frame: where the shot starts, in frame px
	},
	Lumenara = {
		image = "rbxassetid://110757466242515", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://140378611445040",
		shades = "rbxassetid://124462334347088", -- merge/lumenara.png
		aura = "rbxassetid://75096076051099",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(128, 77), -- head centre in the frame, for close-up portraits
		flies = true, -- wings spread or floating: stands above the squad in battle
		mouth = Vector2.new(133, 84), -- open-mouth frame: where the shot starts, in frame px
	},
	Gloomlet = {
		image = "rbxassetid://125088595053643", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://124859678362042",
		shades = "rbxassetid://133641896760946", -- merge/gloomlet.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(93, 86), -- open-mouth frame: where the shot starts, in frame px
	},
	Shellbit = {
		image = "rbxassetid://126355477168757", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://76591939304046",
		shades = "rbxassetid://94753730528857", -- merge/shellbit.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(92, 71), -- open-mouth frame: where the shot starts, in frame px
	},
	Wispling = {
		image = "rbxassetid://132187245372076", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://101666064522958",
		shades = "rbxassetid://74704692854080", -- merge/wispling.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		flies = true, -- wings spread or floating: stands above the squad in battle
		mouth = Vector2.new(93, 86), -- open-mouth frame: where the shot starts, in frame px
	},
	Riftpup = {
		image = "rbxassetid://102708625917098", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://77975337187670",
		shades = "rbxassetid://103270366995965", -- merge/riftpup.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(102, 89), -- open-mouth frame: where the shot starts, in frame px
	},
	Starveil = {
		image = "rbxassetid://122784189331658", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://119665035151627",
		shades = "rbxassetid://94973799506400", -- merge/starveil.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		flies = true, -- wings spread or floating: stands above the squad in battle
		mouth = Vector2.new(102, 76), -- open-mouth frame: where the shot starts, in frame px
	},
	Nullhound = {
		image = "rbxassetid://82874817043404", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://127431138544557",
		shades = "rbxassetid://88792104998227", -- merge/nullhound.png
		aura = "rbxassetid://95310962819638",
		size = 128,
		bust = Vector2.new(117, 82), -- head centre in the frame, for close-up portraits
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(119, 84), -- open-mouth frame: where the shot starts, in frame px
	},
	Eclipsarch = {
		image = "rbxassetid://113486384363521", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://120282963511579",
		shades = "rbxassetid://80510542415773", -- merge/eclipsarch.png
		aura = "rbxassetid://95213060873363",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(137, 78), -- head centre in the frame, for close-up portraits
		flies = true, -- wings spread or floating: stands above the squad in battle
		mouth = Vector2.new(133, 77), -- open-mouth frame: where the shot starts, in frame px
	},
	Constellith = {
		image = "rbxassetid://114488939657738", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://127037759456753",
		shades = "rbxassetid://133868494082119", -- merge/constellith.png
		aura = "rbxassetid://102048040023441",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(128, 67), -- head centre in the frame, for close-up portraits
		mouth = Vector2.new(129, 75), -- open-mouth frame: where the shot starts, in frame px
	},
	Oblivyx = {
		image = "rbxassetid://128686302780442", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://85587246419310",
		shades = "rbxassetid://90356396866986", -- merge/oblivyx.png
		aura = "rbxassetid://138370771138901",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		bust = Vector2.new(132, 80), -- head centre in the frame, for close-up portraits
		mouth = Vector2.new(138, 80), -- open-mouth frame: where the shot starts, in frame px
	},
	Rimeclaw = {
		image = "rbxassetid://103511453920812", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://89444042218201",
		shades = "rbxassetid://126780723691366", -- merge/rimeclaw.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(96, 89), -- open-mouth frame: where the shot starts, in frame px
	},
	Shardling = {
		image = "rbxassetid://93475402890828", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://132398424744964",
		shades = "rbxassetid://108094573769411", -- merge/shardling.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(97, 88), -- open-mouth frame: where the shot starts, in frame px
	},
	Snowpuff = {
		image = "rbxassetid://90755261689215", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://126747904430997",
		shades = "rbxassetid://138986571686960", -- merge/snowpuff.png
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) }, attack = { Vector2.new(3, 1) } },
		fps = 8,
		mouth = Vector2.new(95, 82), -- open-mouth frame: where the shot starts, in frame px
	},
	-- Winter event dragons (docs/design/dragons/winter-event.md). SugarmawBaby and SugarmawYoung are
	-- Sugarmaw's growth stages, each its own dragon id.
	SugarmawBaby = {
		bust = Vector2.new(94, 62),
		image = "rbxassetid://121090134735919", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://98607878289880",
		shades = "rbxassetid://132993303231902", -- merge/sugarmaw_baby.png
		aura = "rbxassetid://70821050775617",
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(95, 86), -- open-mouth frame: where the shot starts, in frame px
	},
	SugarmawYoung = {
		bust = Vector2.new(135, 117),
		image = "rbxassetid://102770134221830", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://117061418730511",
		shades = "rbxassetid://136307665474903", -- merge/sugarmaw_young.png
		aura = "rbxassetid://91538025687463",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(144, 136), -- open-mouth frame: where the shot starts, in frame px
	},
	Sugarmaw = { -- adult
		bust = Vector2.new(152, 96),
		image = "rbxassetid://127270911978128", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://103723449008825",
		shades = "rbxassetid://101815792675111", -- merge/sugarmaw.png
		aura = "rbxassetid://127921605063892",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(164, 112), -- open-mouth frame: where the shot starts, in frame px
	},
	SugarmawMint = { -- same outline as Sugarmaw, so its flash and aura
		bust = Vector2.new(152, 96),
		image = "rbxassetid://90291634058661", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://100508215730262",
		shades = "rbxassetid://123656289448088", -- merge/sugarmawmint.png
		aura = "rbxassetid://127921605063892",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(164, 112), -- open-mouth frame: where the shot starts, in frame px
	},
	SugarmawCinnamon = {
		bust = Vector2.new(152, 96),
		image = "rbxassetid://81552171318765", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://88145051017235",
		shades = "rbxassetid://129598776133189", -- merge/sugarmawcinnamon.png
		aura = "rbxassetid://127921605063892",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(164, 112), -- open-mouth frame: where the shot starts, in frame px
	},
	SugarmawLicorice = {
		bust = Vector2.new(152, 96),
		image = "rbxassetid://72263184376849", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://96561543398748",
		shades = "rbxassetid://85955043391003", -- merge/sugarmawlicorice.png
		aura = "rbxassetid://127921605063892",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(164, 112), -- open-mouth frame: where the shot starts, in frame px
	},
	Gingerscale = {
		bust = Vector2.new(100, 55),
		image = "rbxassetid://74597889007774", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://130292226391185",
		shades = "rbxassetid://86382604670984", -- merge/gingerscale.png
		aura = "rbxassetid://105621019714400",
		size = 128,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(114, 63), -- open-mouth frame: where the shot starts, in frame px
	},
	Hollyhorn = {
		bust = Vector2.new(142, 56),
		image = "rbxassetid://106317171855286", -- sheet: 4 x 2 frames (anim/build_sheets.py)
		flash = "rbxassetid://81455210535305",
		shades = "rbxassetid://87686409641589", -- merge/hollyhorn.png
		aura = "rbxassetid://88166908430827",
		size = 192,
		frames = { idle = { Vector2.new(0, 0) }, walk = { Vector2.new(0, 0) }, attack = { Vector2.new(3, 1) } },
		mouth = Vector2.new(168, 78), -- open-mouth frame: where the shot starts, in frame px
	},
}

-- Enemies and bosses, by the `sprite` name in Config/Enemies and Config/Bosses.
for name, sheet in EnemySheets do
	SpriteSheets[name] = sheet :: any
end

return SpriteSheets
