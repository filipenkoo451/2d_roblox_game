-- Builds every screen with sample data and writes what is on screen as JSON for draw.py.
--   lune run assets/ui/preview/render OUT_DIR
-- Also taps every button once per screen and checks nothing errors or leaks.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local FakeUi = require("./FakeUi")

local Vector2, Rect = roblox.Vector2, roblox.Rect
local out = process.args[1] or "."
local names = {}

local ART = { "Ember", "Frostnip", "Sproutwing", "Mossling", "Cinderpup", "Clovertail", "Hearthscale", "Bramblefang", "Sunpetal", "Blazehorn" }
local overrides = {
	UiTheme = function(theme)
		theme.ATLAS_IMAGE = "atlas"
	end,
	SpriteSheets = function(sheets)
		for _, name in ART do
			sheets[name] = { image = "dragon:" .. string.lower(name), size = 128 }
		end
	end,
}

local function plain(value)
	local kind = typeof(value)
	if kind == "UDim2" then
		return { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
	elseif kind == "Vector2" then
		return { value.X, value.Y }
	elseif kind == "Color3" then
		return { math.round(value.R * 255), math.round(value.G * 255), math.round(value.B * 255) }
	elseif kind == "Rect" then
		return { value.Min.X, value.Min.Y, value.Max.X, value.Max.Y }
	elseif kind == "EnumItem" then
		return value.Name
	elseif kind == "number" or kind == "string" or kind == "boolean" then
		return value
	end
	return nil
end

local function dump(inst)
	local node = { class = inst.ClassName, children = {} }
	for key, value in inst.props do
		if key ~= "Parent" then
			node[key] = plain(value)
		end
	end
	for i, child in inst.children do
		node.children[i] = dump(child)
	end
	return node
end

local DEVICES = {
	{ name = "phone", size = Vector2.new(667, 375), bar = Rect.new(168, 0, 667, 58) },
	{ name = "notch", size = Vector2.new(724, 338), bar = Rect.new(168, 0, 724, 58) },
	{ name = "desktop", size = Vector2.new(1920, 1010), bar = Rect.new(168, 0, 1920, 58) },
	{ name = "tablet", size = Vector2.new(1024, 768), bar = Rect.new(168, 0, 1024, 58) },
}
local SCREENS = { "Dragons", "Gear", "Eggs", "Summon", "Pets", "Shop", "Worlds" }

local function mount(device)
	local world = FakeUi.new(".", device.size, device.bar, overrides)
	local ui = world.client.UI
	local Store, Sample, App = world.load(ui.Store), world.load(ui.Sample), world.load(ui.App)
	local store = Store.new(Sample.state(0))
	local app
	local actions = Sample.actions(store, function()
		return world.services.Players.LocalPlayer:GetServerTimeNow()
	end, function()
		return app
	end)
	app = App.mount(store, actions)
	for i, f in { { 0.82, 0.4 }, { 1, 1 }, { 0.24, 0.65 }, { 0, 0.1 } } do
		app.setFighter(i, { hp = math.floor(2400 * f[1]), maxHp = 2400, energy = f[2] })
	end
	world.advance(0.3)
	return world, app, store
end

local function save(world, device, name)
	local file = device.name .. "_" .. name
	table.insert(names, file)
	fs.writeFile(out .. "/" .. file .. ".json", serde.encode("json", { width = device.size.X, height = device.size.Y, topbar = device.bar.Min.X, root = dump(world.gui) }))
end

local function buttons(inst, list)
	if inst.props.Visible == false then
		return list
	end
	if inst.ClassName == "ImageButton" then
		table.insert(list, inst)
	end
	for _, child in inst.children do
		buttons(child, list)
	end
	return list
end

for _, device in DEVICES do
	local world, app = mount(device)
	save(world, device, "hud")
	app.showSkill("Lava Rend", "Blazehorn", "AOE", roblox.Color3.fromRGB(230, 110, 50), "Blazehorn", "Fire")
	app.showWave("Wave cleared! +120 gold")
	world.advance(0.6)
	save(world, device, "banner")
	world.advance(3)
	for _, screen in SCREENS do
		app.open(screen)
		world.advance(0.3)
		save(world, device, string.lower(screen))
	end
	app.open("Shop", "Passes")
	save(world, device, "passes")
	app.close()
	app.showHatch({ name = "Blazehorn", art = "Blazehorn", rarity = "Legendary", element = "Fire", isNew = true })
	world.advance(2.9)
	save(world, device, "hatch")
end

-- Smoke test: tap everything on every screen, then check closing gives every instance back.
do
	local world, app = mount(DEVICES[1])
	local before = world.instances()
	for _ = 1, 10 do
		for _, screen in SCREENS do
			app.open(screen)
			world.advance(0.05)
		end
		app.close()
	end
	assert(world.instances() == before, `opening and closing leaks {world.instances() - before} instances`)
	local taps = 0
	for _, screen in SCREENS do
		app.open(screen)
		local count = #buttons(world.gui, {})
		for i = 1, count do
			app.open(screen)
			local target = buttons(world.gui, {})[i]
			if target and target.events.Activated then
				target.events.Activated:Fire()
				taps += 1
				world.advance(0.1)
				local reveal = world.gui.GameUi:FindFirstChild("Reveal")
				if reveal then
					reveal:Destroy()
				end
			end
		end
	end
	app.close()
	world.advance(5)
	app.destroy()
	assert(#world.gui.children == 0, "destroy left something behind")
	print(taps .. " taps without an error, no leaks")
end

-- The live connection, with nothing but the server's attributes.
do
	local device = DEVICES[1]
	local world = FakeUi.new(".", device.size, device.bar, overrides)
	for key, value in { Level = 3, XP = 12, XPNeeded = 33, Gold = 999999, Gems = 0, Wave = 10, BestWave = 11 } do
		world.player:SetAttribute(key, value)
	end
	local Hud = world.load(world.client.UI.Hud)
	local sent = {}
	Hud.init(function(kind, value)
		table.insert(sent, { kind, value })
	end)
	Hud.updateCard(1, 200, 242, 40)
	Hud.setControls({ speed = 2, auto = true, paused = false })
	Hud.showSkillBanner(2)
	world.player:SetAttribute("Level", 4)
	world.advance(3)
	Hud.actions.setSpeed()
	assert(sent[1][1] == "SetSpeed" and sent[1][2] == 1, "speed should cycle back to 1")
	save(world, device, "live")
	for _, screen in SCREENS do
		Hud.app().open(screen)
		world.advance(0.3)
		save(world, device, "live_" .. string.lower(screen))
	end
end

-- Number formatting (BUG-009).
do
	local world = FakeUi.new(".", DEVICES[1].size, DEVICES[1].bar)
	local short = world.load(world.client.UI.Format).short
	for value, want in { [0] = "0", [999] = "999", [1000] = "1.00K", [12345] = "12.3K", [999999] = "999K", [1e6] = "1.00M", [1e9] = "1.00B", [2.5e12] = "2.50T", [1e15] = "1.00QA" } do
		assert(short(value) == want, `short({value}) gave {short(value)}, want {want}`)
	end
end
fs.writeFile(out .. "/index.json", serde.encode("json", names))
