-- Builds every screen with sample data and writes what is on screen as JSON for draw.py.
--   lune run assets/ui/preview/render OUT_DIR [LOOK]
-- Also taps every button once per screen and checks nothing errors or leaks.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local FakeUi = require("./FakeUi")

local Vector2, Rect = roblox.Vector2, roblox.Rect
local out = process.args[1] or "."
local names = {}

local ART = { "Ember", "Frostnip", "Sproutwing", "Mossling", "Cinderpup", "Clovertail", "Hearthscale", "Bramblefang", "Sunpetal", "Blazehorn", "Pyrecrest", "Goldenroot" }
local BIG = { Blazehorn = true, Pyrecrest = true, Goldenroot = true }
local overrides = {
	Ambient = function(ambient)
		ambient.SHEET = "ambient"
		return ambient
	end,
	CombatConfig = function(config)
		-- Until the evolution stages are in main.
		config.Evolution = config.Evolution or { { name = "Hatchling", level = 1 }, { name = "Juvenile", level = 20 }, { name = "Adult", level = 50 }, { name = "Elder", level = 100 } }
	end,
	UiTheme = function(theme)
		local look = process.args[2] or theme.LOOK
		theme.setLook(look)
		theme.ATLAS_IMAGE = "atlas:" .. look
		theme.CANE_IMAGE = "cane"
		theme.WINTER_IMAGE = if process.args[3] == "nowinter" then "" else "winter"
		theme.EGG_SHEET = "eggs"
		theme.GEAR_SHEET = "gear"
	end,
	Icons = function(icons)
		if fs.isFile("assets/sprites/icons/icons.png") then
			icons.SHEET = "icons"
		end
	end,
	Arenas = function(arenas)
		arenas.WorldBoss.far, arenas.WorldBoss.near = "arena_worldboss_far", "arena_worldboss_near"
		arenas.Backdrops = { Altar = "backdrop_altar", RareHatch = "backdrop_rarehatch" }
	end,
	Worlds = function(worlds) -- the config, not the screen of the same name
		if not worlds.List then
			return
		end
		for i, world in worlds.List do
			world.far, world.near = `world{i}_far`, `world{i}_near`
		end
	end,
	EnemySheets = function(sheets)
		for name, sheet in sheets do
			sheet.image, sheet.offset = "enemy:" .. name, Vector2.zero
		end
	end,
	Pets = function(pets) -- the config, not the screen
		if pets.List then
			pets.SHEET, pets.SHEET_GOLDEN = "pets", "pets_golden"
		end
	end,
	SpriteSheets = function(sheets)
		for name, sheet in sheets do
			local file = string.lower(name)
			if not fs.isFile(`assets/sprites/dragons/dragon_{file}.png`) then
				file = string.lower((string.gsub(name, "(%l)(%u)", "%1_%2"))) -- SugarmawBaby: sugarmaw_baby
			end
			if type(sheet) == "table" and sheet.image and fs.isFile(`assets/sprites/dragons/dragon_{file}.png`) then
				sheet.image = "dragon:" .. file
				sheet.flash = if fs.isFile(`assets/sprites/dragons/dragon_{file}_flash.png`) then sheet.image .. "_flash" else nil
				sheet.aura = if sheet.aura then sheet.image .. "_aura" else nil
			end
		end
		for _, name in ART do
			sheets[name] = { image = "dragon:" .. string.lower(name), flash = "dragon:" .. string.lower(name) .. "_flash", size = if BIG[name] then 192 else 128 }
			if BIG[name] or name == "Sunpetal" then
				sheets[name].aura = sheets[name].image .. "_aura"
			end
		end
		for _, sheet in sheets do
			local file = type(sheet) == "table" and string.sub(sheet.image or "", 8)
			if file and fs.isFile(`assets/sprites/dragons/merge/{file}.png`) then
				sheet.shades = "merge:" .. file
			end
		end
	end,
}

local plain
function plain(value)
	local kind = typeof(value)
	if kind == "UDim2" then
		return { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
	elseif kind == "UDim" then
		return { value.Scale, value.Offset }
	elseif kind == "Vector2" then
		return { value.X, value.Y }
	elseif kind == "Color3" then
		return { math.round(value.R * 255), math.round(value.G * 255), math.round(value.B * 255) }
	elseif kind == "Rect" then
		return { value.Min.X, value.Min.Y, value.Max.X, value.Max.Y }
	elseif kind == "ColorSequence" then
		local points = {}
		for i, point in value.Keypoints do
			points[i] = { point.Time, plain(point.Value) }
		end
		return points
	elseif kind == "NumberSequence" then
		local points = {}
		for i, point in value.Keypoints do
			points[i] = { point.Time, point.Value }
		end
		return points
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
	for _, child in inst.children do
		-- Pictures show a window at its full size, also right after it opened.
		if child.ClassName ~= "UIScale" then
			table.insert(node.children, dump(child))
		end
	end
	return node
end

local DEVICES = {
	{ name = "phone", size = Vector2.new(667, 375), bar = Rect.new(168, 0, 667, 58) },
	{ name = "notch", size = Vector2.new(724, 338), bar = Rect.new(168, 0, 724, 58) },
	{ name = "desktop", size = Vector2.new(1920, 1010), bar = Rect.new(168, 0, 1920, 58) },
	{ name = "tablet", size = Vector2.new(1024, 768), bar = Rect.new(168, 0, 1024, 58) },
}
local SCREENS = { "Dragons", "Gear", "Eggs", "Summon", "Pets", "Shop", "Worlds", "Bosses", "WorldBoss", "Codex", "Ranks", "Quests", "Season", "Settings" }

local NEWCOMER = { wave = { world = 1, worldName = "", wave = 1, best = 1, boss = false }, worlds = { { id = 1, name = "", element = "Nature", unlocked = true, best = 1 } }, eggs = {}, nests = { { unlocked = true } }, gear = {}, pets = {}, petSlots = 0, team = { "d1" }, fighting = { "d1" }, worldBoss = { here = false, endsAt = 0, nextAt = 2700, bossId = "Grumblemill", canFight = false, board = {} }, rush = { tickets = 1, lineup = 0, best = 0 }, tutorial = { step = 2, id = "Fight", done = false, altarOpen = false } }

-- `newcomer` starts on wave 1 with one dragon and nothing else.
local function mount(device, newcomer)
	local world = FakeUi.new(".", device.size, device.bar, overrides)
	local ui = world.client.UI
	local Store, Sample, App = world.load(ui.Store), world.load(ui.Sample), world.load(ui.App)
	local store = Store.new(Sample.state(0))
	if newcomer then
		for key, value in NEWCOMER do
			store.state[key] = value
		end
	end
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

-- Opens a dialog the way a player would: by tapping the button that shows `text`.
local function tap(world, text, wait)
	local function find(inst)
		if inst.props.Visible == false then
			return nil
		end
		for i = #inst.children, 1, -1 do
			local child = inst.children[i]
			if child.ClassName == "TextLabel" and child.props.Text == text then
				return child
			end
			local found = find(child)
			if found then
				return found
			end
		end
		return nil
	end
	local target = find(world.gui) or error("nothing on screen says " .. text)
	while target.ClassName ~= "ImageButton" do
		target = target.props.Parent
	end
	target.events.Activated:Fire()
	world.advance(wait or 0.6)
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
	local world, app, store = mount(device)
	save(world, device, "hud")
	-- Numbers far beyond World 8, and broken ones. draw.py checks that they stay in their boxes.
	for name, big in { big = 1.234e45, qa = 15.29e15, inf = math.huge, nan = 0 / 0 } do
		local bigWorld, bigApp, bigStore = mount(device)
		local player, dragons = table.clone(bigStore.state.player), table.clone(bigStore.state.dragons)
		player.gold, player.gems, player.xp, player.xpNeeded, player.level = big, 999999, big, big, 2000
		for i, dragon in dragons do
			dragons[i] = table.clone(dragon)
			dragons[i].power, dragons[i].hp, dragons[i].level, dragons[i].levelCost = big, big, 2000, big
		end
		bigStore:patch({ player = player, dragons = dragons })
		for i = 1, 4 do
			bigApp.setFighter(i, { hp = big, maxHp = big, energy = 0.5 })
		end
		save(bigWorld, device, "number_" .. name)
		if name == "big" then
			bigApp.open("Dragons")
			bigWorld.advance(0.3)
			save(bigWorld, device, "number_dragons")
		end
	end
	app.showSkill("Crownfire Inferno", "Blazehorn", "AOE", roblox.Color3.fromRGB(230, 110, 50), store.state.dragons[1].art, "Fire")
	app.showSkill("Piercing Bite", "Ember", "Single", roblox.Color3.fromRGB(80, 140, 230), store.state.dragons[2].art, "Frost")
	app.showWave("Wave cleared! +120 gold")
	world.advance(0.6)
	save(world, device, "banner")
	world.advance(3)
	app.open("Gear")
	app.showSkill("Lava Rend", "Blazehorn", "AOE", roblox.Color3.fromRGB(230, 110, 50), "Blazehorn", "Fire")
	world.advance(0.6)
	save(world, device, "banner_window")
	world.advance(3)
	for _, screen in SCREENS do
		app.open(screen)
		world.advance(0.3)
		save(world, device, string.lower(screen))
	end
	store:patch({ needsStarter = true })
	save(world, device, "starter")
	tap(world, "SPROUTWING")
	save(world, device, "starter_picked")
	if device == DEVICES[1] then
		tap(world, "START WITH SPROUTWING")
		assert(not world.gui.GameUi:FindFirstChild("StarterPick"), "picking a starter didn't close the screen")
		world.gui.GameUi.Reveal:Destroy()
		world.advance(0.5)
		assert(not world.gui.GameUi:FindFirstChild("Tour"), "the tour shouldn't start under the player's finger")
		world.advance(1)
		assert(world.gui.GameUi:FindFirstChild("Tour"), "the tour should follow the starter")
		assert(store.state.controls.paused, "the fight should wait for the tour")
		tap(world, "SKIP")
		assert(not world.gui.GameUi:FindFirstChild("Tour") and not store.state.controls.paused, "skipping should end the tour and the pause")
		world.advance(5)
	else
		store:patch({ needsStarter = false })
	end
	app.open("Shop", "Passes")
	save(world, device, "passes")
	app.open("Quests", "Daily")
	save(world, device, "quests_daily")
	app.open("Quests", "Weekly")
	save(world, device, "quests_weekly")
	-- A full egg bag doesn't lock the reward; only the server's "no" does.
	store:patch({ eggsFull = true })
	save(world, device, "quests_eggs_full")
	store:patch({ eggsRefused = { ["ClaimWeeklyQuest:WeekHatch"] = true } })
	save(world, device, "quests_eggs_refused")
	store:patch({ eggsRefused = {} })
	-- Both bags at their limit.
	local fewEggs, many = store.state.eggs, {}
	for i = 1, 40 do
		many[i] = { uid = "full" .. i, rarity = if i % 5 == 0 then "Rare" else "Common", name = "Egg", hatchTime = 30 }
	end
	store:patch({ eggs = many, gearFull = true })
	app.open("Eggs")
	save(world, device, "full_eggs")
	app.close()
	app.open("Gear")
	save(world, device, "full_gear")
	app.close()
	store:patch({ eggs = fewEggs, eggsFull = false, gearFull = false })
	app.close()
	app.showRewards("Day 7 gift!", { egg = "Epic", gems = 60 })
	world.advance(1)
	save(world, device, "gift")
	for _, child in table.clone(world.gui.children[1].children) do
		if child.Name == "Reveal" then
			child.events.Activated:Fire()
		end
	end
	-- The season without the pass, with it, at the end, and over.
	local free = store.state.season
	app.open("Season")
	tap(world, "GET THE PASS " .. utf8.char(0xE002) .. "499")
	save(world, device, "season_pass")
	app.open("Season", "Shop")
	save(world, device, "season_shop")
	local paid = table.clone(free)
	paid.ownsPass, paid.claimed = true, { free = free.claimed.free, pass = { ["1"] = true } }
	store:patch({ season = paid })
	app.open("Season")
	save(world, device, "season_owned")
	local done = table.clone(paid)
	done.level, done.look, done.progress, done.canes = 30, 4, 150, 123456
	store:patch({ season = done })
	app.open("Season")
	save(world, device, "season_done")
	tap(world, "CHOOSE FLAVOR")
	save(world, device, "season_flavor")
	store:patch({ season = false })
	save(world, device, "season_over")
	app.close()
	assert(not world.gui.GameUi.Hud:FindFirstChild("Season"), "the event button is in the side box")
	save(world, device, "hud_no_event")
	store:patch({ season = free })
	app.open("Codex")
	save(world, device, "codex")
	app.open("Codex", 3)
	save(world, device, "codex_new")
	app.open("Codex", 8)
	save(world, device, "codex_soon")
	app.open("Ranks")
	save(world, device, "ranks")
	store:patch({ leaderboard = { board = "Wave1", entries = {}, mine = { value = 41 }, enabled = false } })
	save(world, device, "ranks_down")
	app.close()
	local visit = store.state.worldBoss
	app.open("WorldBoss")
	save(world, device, "worldboss")
	store:patch({ worldBoss = { here = false, endsAt = -4500, nextAt = 2700, bossId = visit.bossId, canFight = false, rewardsLeft = 0, rewardsPerDay = 2, board = {} } })
	world.advance(0.3)
	save(world, device, "worldboss_away")
	app.close()
	store:patch({ worldBoss = visit })
	app.setFightTimer(30)
	world.advance(2)
	save(world, device, "worldboss_fight")
	app.showWorldBoss({ rank = "Diamond", damage = 1243000, share = 0.273, bossId = visit.bossId, rewards = { { icon = "gem", text = "+35 GEMS" }, { icon = "chest", text = "LEGENDARY GEAR" }, { icon = "egg_epic", text = "EPIC EGG" } } })
	world.advance(1)
	save(world, device, "worldboss_result")
	world.gui.GameUi.Reveal.events.Activated:Fire()
	app.open("Bosses", "Secret")
	save(world, device, "secret_bosses")
	tap(world, "USE KEY")
	save(world, device, "secret_too_strong")
	tap(world, "NOT YET")
	assert(world.gui.GameUi:FindFirstChild("Window"), "the warning should lead back to the boss")
	app.close()
	app.showBoss({ id = "Goldenroot", name = "Goldenroot", title = "The Gilded Wyrm", tier = "Secret", element = "Nature" })
	world.advance(1)
	save(world, device, "secret_warning")
	world.advance(3)
	-- Beating a world's boss, and the squad that has to repeat a wave after a loss.
	store:patch({ retry = { wave = 20, level = 7, boss = true } })
	save(world, device, "retry")
	store:patch({ retry = false })
	assert(world.gui.GameUi.Hud.Retry.props.Visible == false, "the retry button should go")
	save(world, device, "retry_over")
	-- At the level cap (BUG-067): no level to wait for, and the next world raises the cap.
	local old, oldWorlds = store.state.player, store.state.worlds
	local function atCap(level, opened, after)
		local p, w = table.clone(old), {}
		p.level, p.xp, p.xpNeeded = level, 0, 176000
		for i, item in oldWorlds do
			w[i] = table.clone(item)
			w[i].unlocked = i <= opened
		end
		store:patch({ player = p, worlds = w, retry = { wave = 50, after = after, boss = true } })
	end
	atCap(50, 1, 10)
	save(world, device, "cap")
	app.open("Dragons")
	world.advance(1)
	save(world, device, "cap_dragons")
	app.close()
	-- The map: a world is cleared once its boss is beaten, not when the boss is reached (BUG-068).
	local function mapSays(id, opened, best, cleared)
		local worlds = {}
		for i, item in oldWorlds do
			worlds[i] = table.clone(item)
			worlds[i].unlocked = i <= opened
			worlds[i].best = if i == id then best else 0
		end
		store:patch({ worlds = worlds })
		app.open("Worlds")
		world.advance(1)
		local found = false
		local function look(inst)
			found = found or inst.props.Text == "CLEARED!" and inst.props.Visible ~= false
			for _, child in inst.children do
				look(child)
			end
		end
		look(world.gui)
		save(world, device, `map_{id}_{best}_{opened}`)
		app.close()
		assert(found == cleared, `world {id} at wave {best} with {opened} open: cleared should be {cleared}`)
	end
	mapSays(1, 1, 50, false)
	mapSays(1, 2, 50, true)
	-- (With all 8 open, worlds 1 to 7 say it too, so World 8 is checked by eye.)
	mapSays(8, 8, 50, true)
	mapSays(8, 8, 51, true)
	atCap(50, 1, 10)
	-- A dragon at the player's level: words instead of a price, so no coin.
	local dragons, equal = store.state.dragons, table.clone(store.state.dragons)
	for i, dragon in equal do
		if table.find(store.state.team, dragon.uid) then
			equal[i] = table.clone(dragon)
			equal[i].level, equal[i].maxLevel = 50, 60
		end
	end
	local all = store.state.levelAll
	store:patch({ dragons = equal, levelAll = { levels = 0, gold = 0 } })
	app.open("Dragons")
	world.advance(1)
	save(world, device, "cap_dragons_equal")
	app.close()
	store:patch({ dragons = dragons, levelAll = all })
	atCap(400, 8, 1)
	save(world, device, "cap_last")
	app.open("Dragons")
	world.advance(1)
	save(world, device, "cap_last_dragons")
	app.close()
	store:patch({ player = old, worlds = oldWorlds, retry = false })
	app.showVictory(1, { gold = 48200, gems = 100, egg = "Epic" })
	world.advance(2)
	save(world, device, "victory")
	world.gui.GameUi.Reveal.events.Activated:Fire()
	world.advance(1.2)
	app.showVictory(8, { gold = 9.1e18, gems = 500 })
	world.advance(3)
	save(world, device, "victory_last")
	world.gui.GameUi.Reveal.events.Activated:Fire()
	world.advance(1.2)
	app.showVictory(6, { gold = 48200 })
	world.advance(2)
	save(world, device, "victory_long")
	world.gui.GameUi.Reveal.events.Activated:Fire()
	world.advance(1.2)
	app.open("Worlds")
	app.showWorld(2)
	assert(not world.gui.GameUi:FindFirstChild("Window"), "arriving should close the map")
	world.advance(1)
	save(world, device, "world_intro")
	-- Losing right after arriving: the button must not cover the tip.
	store:patch({ retry = { wave = 1, level = 60 } })
	save(world, device, "world_intro_lost")
	local strip, button = world.gui.GameUi.WorldIntro, world.gui.GameUi.Hud.Retry
	assert(button.props.Visible and strip.Position.Y.Offset >= button.Position.Y.Offset + button.Size.Y.Offset, "the button covers the world tip")
	store:patch({ retry = false })
	assert(strip.Position.Y.Offset < button.Position.Y.Offset + button.Size.Y.Offset, "the world tip should go back up")
	world.advance(5)
	assert(not world.gui.GameUi:FindFirstChild("WorldIntro"), "the world intro should go away by itself")
	app.showBoss({ id = "ForgemasterKragmaul", name = "Forgemaster Kragmaul", title = "Smith of the Pit", tier = "World", element = "Fire" })
	world.advance(1)
	save(world, device, "boss_warning")
	world.advance(3)
	app.showRush(3, 8, { { icon = "coin", text = "+12.4K gold" }, { icon = "essence", text = "+120 essence" }, { icon = "helmet", text = "Rare Helm" } })
	world.advance(1)
	save(world, device, "rush_over")
	for _, child in table.clone(world.gui.children[1].children) do
		if child.Name == "Reveal" then
			child.events.Activated:Fire()
		end
	end
	app.showRush(4, 5, { { icon = "coin", text = "+166419 GOLD" }, { icon = "chest", text = "COMMON GEAR" }, { icon = "egg_rare", text = "RARE EGG" }, { icon = "chest", text = "COMMON GEAR" }, { icon = "orb", text = "+2 FRAGMENTS" }, { icon = "chest", text = "EPIC GEAR" }, { icon = "chest", text = "UNCOMMON GEAR" }, { icon = "chest", text = "RARE GEAR" }, { icon = "egg_common", text = "COMMON EGG" }, { icon = "egg_uncommon", text = "UNCOMMON EGG" } })
	world.advance(1)
	save(world, device, "rush_many")
	for _, child in table.clone(world.gui.children[1].children) do
		if child.Name == "Reveal" then
			child.events.Activated:Fire()
		end
	end
	local before = store.state
	local dragons, player = table.clone(before.dragons), table.clone(before.player)
	player.level = 24
	for i, dragon in dragons do
		if table.find(before.team, dragon.uid) then
			dragons[i] = table.clone(dragon)
			dragons[i].level = 24
		end
	end
	local levelAll = before.levelAll
	local oldDragons, oldPlayer = before.dragons, before.player
	app.open("Dragons", "d1")
	store:patch({ dragons = dragons, player = player, levelAll = { levels = 0, gold = 0 } })
	save(world, device, "dragons_capped")
	for _, dragon in store.state.dragons do
		if not table.find(store.state.team, dragon.uid) then
			app.open("Dragons", dragon.uid)
			break
		end
	end
	tap(world, "JOIN SQUAD")
	save(world, device, "dragons_swap")
	app.close()
	-- Merging: a dragon that can become Golden, its window, the scene, and every tier in the list.
	local herd = table.clone(store.state.dragons)
	for i, dragon in herd do
		herd[i] = table.clone(dragon)
		herd[i].tier, herd[i].copies = i % 4, ({ [0] = 5, 12, 80, 130 })[i % 4]
	end
	herd[1].tier, herd[1].copies = 0, 5
	store:patch({ dragons = herd })
	save(world, device, "merge_hud")
	app.open("Dragons", herd[1].uid)
	save(world, device, "merge_ready")
	tap(world, "MERGE: GOLDEN!")
	save(world, device, "merge_window")
	tap(world, "MERGE INTO GOLDEN!", 0.2)
	save(world, device, "merge_fly")
	world.advance(1.2)
	save(world, device, "merge_scene")
	world.gui.GameUi.Reveal.events.Activated:Fire()
	app.open("Dragons", herd[1].uid)
	save(world, device, "merge_done")
	-- A starter has no source of copies, and an event dragon with six stops at Golden.
	local lone = table.clone(store.state.dragons)
	lone[1] = table.clone(lone[1])
	lone[1].tier, lone[1].copies, lone[1].copyLimit = 0, 1, 1
	store:patch({ dragons = lone })
	app.open("Dragons", lone[1].uid)
	local function find(inst: any, name: string): any
		for _, child in inst.children do
			local hit = if child.props.Name == name then child else find(child, name)
			if hit then
				return hit
			end
		end
		return nil
	end
	local mergeButton = find(world.gui.GameUi, "Merge")
	assert(mergeButton and mergeButton.props.Visible ~= false, "merging should show on every dragon")
	tap(world, "MERGE: 5 SAME = GOLDEN")
	save(world, device, "merge_starter")
	app.close()
	-- A brand new player: one starter, then two dragons of which one can be merged.
	for count, uids in { { 1 }, { 1, 2 } } do
		local few = {}
		for i in uids do
			few[i] = table.clone(lone[i])
			few[i].level, few[i].tier, few[i].copies = 1, 0, 1
		end
		few[1].name, few[1].art, few[1].rarity, few[1].element, few[1].stars = "Emberling", "Ember", "Common", "Fire", 0
		local team = store.state.team
		store:patch({ dragons = few, team = { few[1].uid } })
		app.open("Dragons")
		save(world, device, `new_player_{count}`)
		tap(world, "EQUIP BEST")
		save(world, device, `new_player_{count}_tapped`)
		app.close()
		store:patch({ dragons = lone, team = team })
	end
	app.open("Dragons", lone[1].uid)
	lone = table.clone(lone)
	lone[1] = table.clone(lone[1])
	lone[1].copies, lone[1].copyLimit = 3, 6
	store:patch({ dragons = lone })
	tap(world, "MERGE 3/5 FOR GOLDEN")
	save(world, device, "merge_limited")
	app.close()
	app.showMerge({ name = "Blazehorn", art = "Blazehorn", element = "Fire", tier = 3 })
	world.advance(2)
	save(world, device, "merge_rainbow")
	world.gui.GameUi.Reveal.events.Activated:Fire()
	app.open("Dragons")
	app.showEvolved({ { name = "Emberling", art = "Ember", element = "Fire", stage = "Juvenile", from = "Hatchling", gain = 10 } })
	world.advance(0.5)
	save(world, device, "evolved_one")
	app.showEvolved({ { name = "Emberling", art = "Ember", element = "Fire", tier = 1, stage = "Adult", from = "Juvenile", gain = 14 }, { name = "Blazehorn", art = "Blazehorn", element = "Fire", stage = "Elder", from = "Adult", gain = 16 }, { name = "Frostnip", art = "Frostnip", element = "Frost", stage = "Juvenile", from = "Hatchling", gain = 10 }, { name = "Mossling", art = "Mossling", element = "Nature", stage = "Adult", from = "Juvenile", gain = 14 } })
	world.advance(0.5)
	save(world, device, "evolved_four")
	world.advance(3)
	assert(not world.gui.GameUi:FindFirstChild("Evolved"), "the evolution band should leave by itself")
	app.showSummon({ { name = "Mossling", art = "Mossling", rarity = "Common", element = "Nature", isNew = false, stars = 4, copies = 5 }, { name = "Mossling", art = "Mossling", rarity = "Common", element = "Nature", isNew = false, copies = 7 } })
	world.advance(3)
	save(world, device, "summon_copies")
	world.gui.GameUi.Reveal.events.Activated:Fire()
	app.showSummon({ { name = "Goldenroot", art = "Goldenroot", rarity = "Secret", element = "Nature", isNew = false, stars = 4, copies = 5 } })
	world.advance(4)
	save(world, device, "copy_reveal")
	world.gui.GameUi.Reveal:Destroy()
	world.advance(1.2)
	app.close()
	-- The longest dragon names, on every screen that shows them.
	local longNames = table.clone(store.state.dragons)
	for i, id in { "SugarmawCinnamon", "SugarmawLicorice", "SugarmawMint", "Glimmerfrost" } do
		local full = { SugarmawCinnamon = "Cinnamon Sugarmaw", SugarmawLicorice = "Licorice Sugarmaw", SugarmawMint = "Mint Sugarmaw" }
		longNames[i] = table.clone(longNames[i])
		longNames[i].name, longNames[i].art, longNames[i].rarity = full[id] or id, id, "Mythic"
	end
	store:patch({ dragons = longNames })
	save(world, device, "names_hud")
	app.open("Dragons")
	save(world, device, "names_team")
	app.close()
	app.open("Gear")
	save(world, device, "names_gear")
	app.close()
	app.showSummon({ { name = "Cinnamon Sugarmaw", art = "SugarmawCinnamon", rarity = "Mythic", element = "Fire", isNew = true } })
	world.advance(4)
	save(world, device, "names_reveal")
	world.gui.GameUi.Reveal:Destroy()
	store:patch({ dragons = oldDragons, player = oldPlayer, levelAll = levelAll })
	app.close()
	-- "Equip best": one tap, then there is nothing better left to put in.
	local oldTeam = store.state.team
	store:patch({ team = { store.state.dragons[#store.state.dragons].uid } })
	app.open("Dragons")
	save(world, device, "equip_best_before")
	tap(world, "EQUIP BEST")
	save(world, device, "equip_best")
	world.advance(2)
	assert(#store.state.team == store.state.teamSize, "Equip best left a place in the squad empty")
	tap(world, "EQUIP BEST")
	tap(world, "ALREADY BEST")
	store:patch({ team = oldTeam })
	app.close()
	app.open("Pets")
	tap(world, "SHOW CHANCES")
	save(world, device, "pet_odds")
	app.close()
	app.showPet("StormWyvern", true)
	world.advance(1.5)
	save(world, device, "pet_hatch")
	for _, child in table.clone(world.gui.children[1].children) do
		if child.Name == "Reveal" then
			child.events.Activated:Fire()
		end
	end
	app.addEffect(1, "Slow", 2)
	app.addEffect(1, "Burn", 9)
	for _, kind in { "Slow", "Weaken", "Stun", "Burn" } do
		app.addEffect(2, kind, 9)
	end
	app.showWarning({ name = "Reaping Sails", target = "All", seconds = 3 })
	world.advance(0.65)
	save(world, device, "boss_skill")
	app.showWarning(nil)
	app.clearEffects()

	-- The guided first ten minutes.
	local function guide(id, hint)
		store:patch({ tutorial = { step = 2, id = id, hint = hint, done = false, altarOpen = id == "NestThief" } })
		world.advance(0.6)
		save(world, device, "guide_" .. string.lower(id))
	end
	guide("Fight")
	guide("FirstEgg")
	guide("FirstGear")
	app.open("Gear")
	world.advance(0.6)
	save(world, device, "guide_equip")
	app.close()
	world.load(world.client.SoundPlayer).setMusicVolume(0.6)
	app.open("Settings")
	save(world, device, "settings")
	tap(world, "ON")
	assert(world.load(world.client.Background).getAmbient() == false, "the world effects switch does nothing")
	save(world, device, "settings_still")
	tap(world, "OFF")
	app.close()
	guide("LevelUp")
	save(world, device, "guide_egg_first") -- an egg still waits, so that comes first
	local eggs = store.state.eggs
	store:patch({ eggs = {} })
	guide("LevelUp")
	app.open("Dragons")
	world.advance(0.6)
	save(world, device, "guide_level")
	app.open("Quests", "Daily")
	save(world, device, "guide_window")
	app.close()
	guide("MiniBoss", "Beat the boss at wave 10 to open the Summon Altar.")
	guide("NestThief")
	app.open("Summon")
	app.close()
	guide("NestThief", "A thief stole an egg! Beat it at wave 15 to get it back.")
	save(world, device, "guide_thief")
	local function hintShows(inst)
		for _, child in (inst or world.gui).children do
			if child.props.Name == "Guide" then
				return child.props.Visible
			end
			local found = hintShows(child)
			if found ~= nil then
				return found
			end
		end
		return nil
	end
	app.showSkill("Quake", "Ember", "ALL", roblox.Color3.fromRGB(230, 60, 60))
	world.advance(0.6)
	assert(not hintShows(), "the hint should make way for a skill banner")
	save(world, device, "guide_banner")
	world.advance(1.2)
	assert(hintShows(), "the hint should come back after the banner")
	store:patch({ eggs = eggs, tutorial = { step = 7, done = true, altarOpen = true } })
	local function reveal()
		return world.gui.GameUi:FindFirstChild("Reveal")
	end
	app.showGift("Your first gear!", "COMMON SADDLE", { icon = "Saddle", rarity = "Common", text = "" })
	app.showGift("The stolen egg is yours!", "MYTHIC EGG: PYRECREST", { icon = "egg", rarity = "Mythic", text = "" })
	world.advance(0.5)
	save(world, device, "present")
	reveal().events.Activated:Fire()
	world.advance(1.2)
	save(world, device, "present_open")
	reveal().events.Activated:Fire()
	world.advance(1.5)
	reveal().events.Activated:Fire()
	world.advance(1.15)
	save(world, device, "present_burst")
	world.advance(1.5)
	save(world, device, "present_mythic")
	reveal().events.Activated:Fire()
	world.advance(1.1)
	app.showWelcome("+12.4K", "7H 32M", "+3.10K XP", 4)
	world.advance(0.5)
	save(world, device, "welcome_xp")
	reveal().events.Activated:Fire()
	world.advance(0.1)
	app.open("Shop", "Gems")
	save(world, device, "gems")
	app.open("Summon")
	tap(world, "ALL ODDS")
	save(world, device, "odds")
	app.open("Summon")
	local player = table.clone(store.state.player)
	player.starDust = 610
	store:patch({ player = player })
	tap(world, "CHOOSE A")
	save(world, device, "mythic")
	app.open("Eggs")
	tap(world, "SKIP")
	save(world, device, "skip")
	app.close()
	local pull = {}
	for i, name in ART do
		pull[i] = if i <= 10 then { name = name, art = name, rarity = ({ "Rare", "Epic", "Legendary" })[i % 3 + 1], element = "Fire", isNew = i == 3, stars = if i > 3 and i < 9 then i - 3 else nil, essence = if i >= 9 then 1 else nil } else nil
	end
	app.showSummon(pull)
	world.advance(1.5)
	save(world, device, "summon_ten")
	world.gui.GameUi.Reveal.events.Activated:Fire()
	app.close()
	app.showSummon({ { name = "Mossling", art = "Mossling", rarity = "Common", element = "Nature", stars = 2 } })
	world.advance(4)
	save(world, device, "summon_copy")
	world.gui.GameUi.Reveal:Destroy()
	world.advance(1.1)
	app.showHatch({ name = "Blazehorn", art = "Blazehorn", rarity = "Legendary", element = "Fire", isNew = true })
	world.advance(1.95)
	save(world, device, "peek")
	world.advance(1.6)
	save(world, device, "hatch")
end

-- A newcomer: the starter, its egg and the tour, on every screen size.
for _, device in DEVICES do
	local world, app, store = mount(device, true)
	store:patch({ needsStarter = true })
	tap(world, "EMBERLING")
	tap(world, "START WITH EMBERLING")
	assert(not app.isSurprise("Ember"), "the player knows the starter, so it may stand on the field")
	app.showGift("Your first egg!", "COMMON EGG", { icon = "egg", rarity = "Common", text = "" })
	world.gui.GameUi.Reveal:Destroy()
	app.setFighter(1, { hp = 100, maxHp = 100, energy = 1 }) -- the guide points at a ready card
	world.advance(1.5)
	local function arrows(inst)
		local count = if inst.props.Name == "Pointer" and inst.props.Visible ~= false then 1 else 0
		for _, child in inst.children do
			count += arrows(child)
		end
		return count
	end
	for i = 1, 5 do
		local tour = world.gui.GameUi:FindFirstChild("Tour")
		assert(tour, "the tour ended early")
		save(world, device, "tour_" .. i)
		assert(arrows(world.gui) == 1, "one arrow at a time")
		if i == 2 then
			-- Turning the screen keeps the step.
			world.gui.GameUi.changed.AbsoluteSize:Fire()
			world.advance(0.5)
			assert(tour.Parent and tour.Step, "the tour should survive a new screen size")
		end
		if i == 3 then
			tour.Step.Frame.Target.events.Activated:Fire()
			world.advance(0.6)
		else
			tap(world, if i == 5 then "LET'S GO!" else "NEXT")
		end
	end
	assert(not world.gui.GameUi:FindFirstChild("Tour") and not store.state.controls.paused, "the fight should go on after the tour")
	world.advance(1.2)
	assert(world.gui.GameUi:FindFirstChild("Reveal"), "the gift should wait for the tour")
	assert(arrows(world.gui) == 1, "the guide's arrow should be back after the tour")
	world.gui.GameUi.Reveal:Destroy()

	-- The altar is open already.
	local richWorld, _, richStore = mount(device)
	richStore:patch({ needsStarter = true })
	tap(richWorld, "SPROUTWING")
	tap(richWorld, "START WITH SPROUTWING")
	richWorld.gui.GameUi.Reveal:Destroy()
	richWorld.advance(1.5)
	save(richWorld, device, "tour_longest_name")
	for _ = 1, 4 do
		tap(richWorld, "NEXT")
	end
	save(richWorld, device, "tour_altar_open")

	-- The winter event's news: after the first menus, once per visit, until its gift is taken.
	local newWorld, newApp, newStore = mount(device)
	local season = table.clone(newStore.state.season)
	local function news()
		newApp.waveCleared(false)
		newWorld.advance(1)
		return newWorld.gui.GameUi:FindFirstChild("EventNews")
	end
	newStore.state.daily.login.canClaim = false
	assert(not news(), "who took the event's gift knows about it")
	season.claimed = { free = {}, pass = {} }
	newStore:patch({ season = season })
	assert(news(), "the event's news never came")
	save(newWorld, device, "event_news")
	tap(newWorld, "TAKE A LOOK")
	assert(newWorld.gui.GameUi:FindFirstChild("Window"), "the news should lead to the event")
	newApp.close()
	newWorld.advance(1.5)
	assert(not news(), "the news should come once per visit")
end

-- Smoke test: tap everything on every screen, then check closing gives every instance back.
do
	local world, app, store = mount(DEVICES[1])
	local function shown(name)
		return world.gui.GameUi:FindFirstChild(name)
	end
	-- The login gift opens by itself once, after a wave and when nothing else is going on.
	app.setSpecialFight(true)
	app.waveCleared(false)
	world.advance(1)
	assert(not shown("Window"), "the login gift should wait for a special boss fight")
	app.setSpecialFight(false)
	app.waveCleared(true)
	world.advance(1)
	assert(not shown("Window"), "the login gift shouldn't open right before a boss")
	app.waveCleared(false)
	app.showGift("Your first egg!", "COMMON EGG", { icon = "egg", rarity = "Common", text = "" })
	world.advance(1)
	assert(not shown("Window"), "the login gift should wait for a scene, too")
	world.gui.GameUi.Reveal:Destroy()
	world.advance(1.2)
	app.waveCleared(false)
	world.advance(1)
	assert(shown("Window"), "a waiting login gift should open by itself")
	shown("Window").children[1].events.Activated:Fire()
	assert(shown("Window"), "a tap beside the login gift shouldn't close it")
	-- Scenes wait for an open window, and for each other.
	app.showGift("Your first egg!", "COMMON EGG", { icon = "egg", rarity = "Common", text = "" })
	app.showGift("Your first gear!", "COMMON SADDLE", { icon = "Saddle", rarity = "Common", text = "" })
	world.advance(3)
	assert(not shown("Reveal"), "a gift shouldn't open on top of a window")
	app.showPet("StormWyvern", true)
	assert(shown("Reveal"), "what the player asked for shows right away")
	world.gui.GameUi.Reveal:Destroy()
	app.close()
	world.advance(1.2)
	assert(shown("Reveal"), "the gift should come once the window is closed")
	world.gui.GameUi.Reveal:Destroy()
	world.advance(0.5)
	assert(not shown("Reveal"), "there should be a pause between two scenes")
	world.advance(0.7)
	assert(shown("Reveal"), "the second gift never came")
	world.gui.GameUi.Reveal:Destroy()
	world.advance(1.2)
	app.waveCleared(false)
	world.advance(1)
	assert(not shown("Window"), "the login gift should open only once")
	-- A new dragon has no card, and no message names it, until its egg opened.
	local function cardOf(name)
		for _, button in buttons(world.gui, {}) do
			for _, child in button.children do
				if child.props.Text == name then
					return true
				end
			end
		end
		return false
	end
	local newest = store.state.dragons[1]
	assert(cardOf(string.upper(newest.name)), "the squad has cards")
	app.showHatch({ name = newest.name, art = newest.art, rarity = newest.rarity, element = newest.element, isNew = true })
	app.toast(newest.name .. " joins your squad")
	store:patch({ dragons = store.state.dragons })
	assert(not cardOf(string.upper(newest.name)), "the card gives the new dragon away")
	world.gui.GameUi.Reveal:Destroy()
	assert(cardOf(string.upper(newest.name)), "the card should come back after the scene")
	world.advance(3)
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
	assert((world.sounds.Tap or 0) > 50 and world.sounds.Upgrade, "taps should be heard")
	print(taps .. " taps without an error, no leaks")
end

do
	-- A brand new player sees only the menus that have something to do.
	local world, _, store = mount(DEVICES[1], true)
	local _, _, rich = mount(DEVICES[1])
	local old = rich.state
	world.advance(0.3)
	save(world, DEVICES[1], "first_minute")
	local hudFrame = world.gui.GameUi.Hud
	assert(not hudFrame.Pets.props.Visible and hudFrame.Dragons.props.Visible, "menus should open one by one")
	store:patch({ gear = old.gear })
	world.advance(0.3)
	assert(hudFrame.Gear.props.Visible, "the first gear should open the gear menu")
	save(world, DEVICES[1], "first_gear")
	world.advance(1)
	-- Shown again twice at once: it still ends at its full size, and stays when the gear is gone.
	local full = hudFrame.Dragons.props.Size
	store:patch({ gear = {}, eggs = old.eggs })
	store:patch({ eggs = {} })
	world.advance(1)
	for _, id in { "Gear", "Eggs" } do
		assert(hudFrame[id].props.Visible, "a menu that opened should stay open")
		assert(hudFrame[id].props.Size == full, `the {id} button stayed small`)
	end
	local kit = world.load(world.client.UI.Kit).new(1)
	kit:pop(hudFrame.Gear, 0.4)
	kit:pop(hudFrame.Gear, 0.4)
	world.advance(1)
	assert(hudFrame.Gear.props.Size == full, "two pops at once left the button small")
	store:patch({ tutorial = { step = 6, id = "NestThief", done = false, altarOpen = true } })
	world.advance(0.3)
	save(world, DEVICES[1], "altar_opens")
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
	-- Roblox's chat starts closed and stays away from our windows, unless the player is typing.
	do
		local core, chat = world.services.StarterGui, world.services.TextChatService
		local chatWindow, chatBar = chat:FindFirstChild("ChatWindowConfiguration"), chat:FindFirstChild("ChatInputBarConfiguration")
		world.advance(2)
		assert(core.ChatActive == false, "the chat should start closed")
		assert(core[tostring(roblox.Enum.CoreGuiType.PlayerList)] == false, "the player list should be off")
		assert(chatWindow.Enabled and chatBar.Enabled, "the chat should work during the fight")
		Hud.app().open("Shop")
		assert(not chatWindow.Enabled and not chatBar.Enabled, "the chat covers a window")
		chatBar.IsFocused = true
		assert(chatWindow.Enabled and chatBar.Enabled, "the chat vanished while typing")
		chatBar.IsFocused = false
		Hud.app().close()
		assert(chatWindow.Enabled and chatBar.Enabled, "the chat didn't come back")
	end
	Hud.updateCard(1, 200, 242, 40)
	Hud.showSkill({ name = "Quake", by = "BOSS", target = "AOE", color = roblox.Color3.fromRGB(230, 60, 60) })
	Hud.setControls({ speed = 2, auto = true, paused = false })
	Hud.showSkillBanner(2)
	world.player:SetAttribute("Level", 4)
	world.advance(3)
	Hud.actions.setSpeed()
	-- Volumes: saved once after a row of taps.
	local saved = {}
	Hud.actions.setVolumes = function(music, effects)
		table.insert(saved, { music = music, effects = effects })
	end
	Hud.app().open("Settings")
	tap(world, "-")
	Hud.app().close()
	world.advance(2)
	assert(#saved == 1 and saved[1].music == 1 and saved[1].effects == 0.9, "a volume change should be saved once")
	assert(sent[1][1] == "SetSpeed" and sent[1][2] == 3, "2x should ask for 3x (the server wraps to 1x while 3x is locked)")
	save(world, device, "live")

	-- Gifts and offline earnings, pushed the way the server sends them.
	local pushes = {}
	for _, name in { "CollectionEvent", "CombatEvent" } do
		table.insert(world.services.ReplicatedStorage.children, {
			ClassName = "RemoteEvent",
			props = { Name = name },
			OnClientEvent = { Connect = function(_, run)
				pushes[name] = run
			end },
		})
	end
	world.advance(0.5)
	local function reveal()
		return world.gui.GameUi:FindFirstChild("Reveal")
	end
	local function push(name, kind, data)
		world.spawn(pushes[name], kind, data)
	end
	push("CombatEvent", "WaveStart", { wave = 34, world = 1, team = { { uid = "d1" }, { uid = "d2" }, { uid = "d3" }, { uid = "d4" } }, enemies = { { id = 1, name = "Grumblemill", tier = "World", element = "Nature" } } })
	push("CombatEvent", "Hit", { id = 1, dragon = 1, hp = 90, maxHp = 100 })
	push("CombatEvent", "Ultimate", { dragon = 1, hits = { { id = 1, hp = 62, maxHp = 100 } } })
	push("CombatEvent", "DragonHit", { id = 1, dragon = 1, hp = 200, maxHp = 200 }) -- the boss hits back
	local function shows(inst, text)
		for _, child in inst.children do
			if child.props.Text == text or shows(child, text) then
				return true
			end
		end
		return false
	end
	assert(shows(world.gui, "62%"), "the boss bar should keep the boss's own health")
	world.advance(5)
	push("CombatEvent", "BossWarn", { id = 1, name = "Quake", target = "Front", seconds = 2 })
	push("CombatEvent", "Effect", { dragon = 1, kind = "Stun", seconds = 2 }) -- one second at 2x
	world.advance(0.3)
	save(world, device, "live_boss_skill")
	local warning = world.gui.GameUi.Hud.Warning
	assert(warning.Visible, "a boss warning should show")
	push("CombatEvent", "EnemyDied", { id = 1 })
	assert(not warning.Visible, "a beaten boss can't land its skill")
	world.advance(2)
	save(world, device, "live_after_effect")
	-- Evolutions, as the server sends them: "Level up all" takes two dragons up at once.
	push("CombatEvent", "Evolved", { uid = "squad1", stage = "Juvenile", from = "Hatchling", size = 1.08, level = 20 })
	push("CombatEvent", "Evolved", { uid = "squad2", stage = "Elder", from = "Juvenile", size = 1.25, level = 100 })
	world.advance(0.8)
	assert(world.gui.GameUi:FindFirstChild("Evolved"), "the evolution band should show in the running game")
	save(world, device, "live_evolved")
	world.advance(4)
	assert(not world.gui.GameUi:FindFirstChild("Evolved"), "the evolution band should leave by itself")
	push("CombatEvent", "OfflineEarnings", { gold = 12400, xp = 3100, levels = 1, seconds = 27120 })
	world.advance(0.5)
	save(world, device, "live_offline")
	reveal():Destroy()
	-- At the level cap the XP is lost, so the window leaves it out (BUG-067).
	local level = world.player:GetAttribute("Level")
	world.player:SetAttribute("Level", 50 * (world.player:GetAttribute("WorldsOpened") or 1))
	world.advance(2)
	push("CombatEvent", "OfflineEarnings", { gold = 12400, xp = 543000, levels = 0, seconds = 27120 })
	world.advance(0.5)
	assert(not shows(reveal(), "+543K XP"), "no XP arrives at the level cap")
	save(world, device, "live_offline_cap")
	reveal():Destroy()
	world.player:SetAttribute("Level", level)
	-- The window says how long was paid, not how long the player was away (BUG-060).
	for _, case in { { "8H (MAX)", false }, { "10H (MAX)", true }, { "8H (MAX)", true, 28800 } } do
		world.player:SetAttribute("Pass_VIP", case[2])
		world.advance(2)
		push("CombatEvent", "OfflineEarnings", { gold = 12400, seconds = 163320, paidSeconds = case[3] })
		world.advance(0.5)
		assert(shows(reveal(), "YOUR DRAGONS FOUGHT FOR " .. case[1]), "the welcome window should say " .. case[1])
		save(world, device, "live_offline_max")
		reveal():Destroy()
	end
	world.advance(2)
	push("CollectionEvent", "EggDropped", { uid = "e1", rarity = "Mythic", source = "Tutorial", gift = true })
	push("CollectionEvent", "Gift", { title = "The stolen egg is yours!", item = "MYTHIC EGG: PYRECREST" })
	push("CollectionEvent", "EggHatched", { eggUid = "e1", dragonId = "Pyrecrest", outcome = "new" })
	Hud.app().showHatch({ name = "Pyrecrest", art = "Pyrecrest", rarity = "Mythic", element = "Fire", isNew = true })
	world.advance(7) -- opens by itself
	save(world, device, "live_gift")
	reveal().events.Activated:Fire()
	world.advance(5.5)
	save(world, device, "live_gift_hatch")
	reveal():Destroy()
	world.advance(1)
	assert(not reveal(), "a gift should show once")

	-- The season: claims, a full egg bag, the shop, a purchase while playing, snow, and the end.
	local season = { id = "Season1", endsAt = 9e5, canes = 500, level = 10, progress = 0, perLevel = 150, ownsPass = false, claimed = { free = {}, pass = {} }, bought = {}, look = 2 }
	local asked, last = {}, -1
	table.insert(world.services.ReplicatedStorage.children, {
		ClassName = "RemoteFunction",
		props = { Name = "CollectionRequest" },
		InvokeServer = function(_, action, payload)
			local now = world.player:GetServerTimeNow()
			if now - last < 0.2 then
				return { ok = false, error = "TooFast" }
			end
			last = now
			table.insert(asked, { action, payload })
			if action == "ClaimSeason" then
				if payload.track == "free" and payload.level == 10 then
					return { ok = false, error = "EggsFull" }
				end
				season.claimed[payload.track][tostring(payload.level)] = true
				push("CollectionEvent", "State", { season = season })
			elseif action == "ClaimAllSeason" then
				local given, waiting = 0, nil
				season = table.clone(season)
				season.claimed = { free = table.clone(season.claimed.free), pass = table.clone(season.claimed.pass) }
				for _, track in if season.ownsPass then { "free", "pass" } else { "free" } do
					for level = 1, season.level do
						if track == "free" and level == 10 then
							waiting = "EggsFull"
						elseif not season.claimed[track][tostring(level)] then
							season.claimed[track][tostring(level)] = true
							given += 1
						end
					end
				end
				push("CollectionEvent", "State", { season = season })
				return { ok = given > 0, given = given, waiting = waiting, error = waiting }
			elseif action == "BuySeasonItem" then
				return { ok = false, error = "NotEnoughCanes" }
			end
			return { ok = true, state = { season = season } }
		end,
	})
	assert(not world.gui:FindFirstChild("Snow"), "no snow without the event")
	world.advance(8)
	assert(world.gui:FindFirstChild("Snow"), "the event should bring snow, also when no push came")
	save(world, device, "live_snow")
	local function count(action)
		local n = 0
		for _, entry in asked do
			n += if entry[1] == action then 1 else 0
		end
		return n
	end
	Hud.app().open("Season")
	tap(world, "CLAIM ALL (10)", 0.2)
	save(world, device, "live_season_burst")
	world.advance(0.7)
	assert(count("ClaimAllSeason") == 1 and count("ClaimSeason") == 0, "claim all should be one request")
	save(world, device, "live_season_claimed")
	assert(shows(world.gui, "CLAIM ALL (1)"), "the egg that didn't fit should stay")
	season = table.clone(season)
	season.ownsPass = true
	push("CollectionEvent", "State", { season = season })
	world.advance(2)
	assert(season.claimed.pass["1"] and reveal(), "buying the pass should bring the dragon right away")
	save(world, device, "live_season_dragon")
	reveal():Destroy()
	season = table.clone(season)
	season.level, season.look = 30, 4
	push("CollectionEvent", "State", { season = season })
	Hud.app().close()
	Hud.app().open("Season")
	for _, one in { "free", "pass" } do
		for level = 1, 29 do
			season.claimed[one][tostring(level)] = true
		end
	end
	push("CollectionEvent", "State", { season = season })
	Hud.app().open("Season")
	-- Roblox puts a list without a layout back to its start.
	local row = nil
	local function find(node)
		for _, one in node.children do
			if one.ClassName == "ScrollingFrame" then
				row = one
			end
			find(one)
		end
	end
	find(world.gui.GameUi.Window)
	local at = row.CanvasPosition.X
	row.CanvasPosition = Vector2.new(0, 0)
	world.advance(0.2)
	assert(at > 0 and row.CanvasPosition.X == at, "the levels should open at the first reward to claim")
	save(world, device, "live_season_last")
	world.load(world.client.Background).setAmbient(false)
	world.advance(1.1)
	assert(not world.gui:FindFirstChild("Snow"), "the world effects switch should stop the snow")
	world.load(world.client.Background).setAmbient(true)
	push("CollectionEvent", "State", {})
	world.advance(1.1)
	assert(not world.gui:FindFirstChild("Snow"), "the snow should end with the event")
	save(world, device, "live_season_over")
	Hud.app().close()

	for _, screen in SCREENS do
		Hud.app().open(screen)
		world.advance(0.3)
		save(world, device, "live_" .. string.lower(screen))
	end
end

-- The purchase connection, against a server that answers like MonetizationService.
do
	local device = DEVICES[1]
	local packs
	local world = FakeUi.new(".", device.size, device.bar, {
		UiTheme = overrides.UiTheme,
		Icons = overrides.Icons,
		Arenas = overrides.Arenas,
		SpriteSheets = overrides.SpriteSheets,
		Products = function(products)
			packs = products.Packs
			for _, group in { products.DeveloperProducts, products.Passes } do
				local id = 100
				for _, item in group do
					id += 1
					item.id = id
				end
			end
		end,
	})
	world.services.MarketplaceService.GetProductInfoAsync = function(_, id)
		return { PriceInRobux = id }
	end
	local log, last = {}, -1
	local open, allowed, free = false, true, 1
	local banner = {
		name = "Summon Altar",
		rarityOdds = { Common = 50, Uncommon = 28, Rare = 15, Epic = 5.5, Legendary = 1.3, Mythic = 0.18, Secret = 0.02 },
		tenthRarityOdds = { Common = 0, Uncommon = 0, Rare = 93, Epic = 5.5, Legendary = 1.3, Mythic = 0.18, Secret = 0.02 },
		dragonOdds = { { dragonId = "Ember", rarity = "Rare", percent = 15 }, { dragonId = "Voltwhisk", rarity = "Mythic", percent = 0.18 } },
		tenthDragonOdds = { { dragonId = "Ember", rarity = "Rare", percent = 93 }, { dragonId = "Voltwhisk", rarity = "Mythic", percent = 0.18 } },
		pityLeft = { Mythic = 300, Legendary = 80 },
	}
	local remote = {
		ClassName = "RemoteFunction",
		props = { Name = "MonetizationRequest" },
		InvokeServer = function(_, action, payload)
			local now = world.player:GetServerTimeNow()
			if now - last < 0.2 then
				return { ok = false, error = "TooFast" }
			end
			last = now
			table.insert(log, { action, payload })
			if action == "GetState" then
				return { ok = true, summonGems = 70, paidRandomAllowed = allowed, starDust = 0, freeSummons = free, hatchSkips = {}, passes = {}, ownedPasses = { VIP = true }, packsReady = true, banners = { Standard = if open then banner else nil } }
			elseif action == "Summon" then
				if payload.free then
					free -= 1
				end
				local changed = table.clone(banner)
				changed.pityLeft = { Mythic = 299, Legendary = 79 }
				banner = changed
				return { ok = true, results = table.create(payload.count, { rarity = "Rare", dragonId = "Ember", lifted = false }), banner = banner, starDust = 1 }
			elseif action == "QuoteHatchSkip" then
				return { ok = true, gems = 60, productKey = "Hatch2h", dragonId = "Blazehorn" }
			elseif action == "SkipHatch" then
				return { ok = false, error = "NotEnoughGems" }
			end
			return { ok = true }
		end,
	}
	world.player:SetAttribute("Gems", 5000)
	local Hud = world.load(world.client.UI.Hud)
	Hud.init(function() end)
	local function asked(action)
		local n = 0
		for _, entry in log do
			n += if entry[1] == action then 1 else 0
		end
		return n
	end

	Hud.app().showWelcome("+12.3K", "7H 12M")
	Hud.app().showHatch({ name = "Ember", art = "Ember", rarity = "Rare", element = "Fire", isNew = true })
	Hud.app().showHatch({ name = "Mossling", art = "Mossling", rarity = "Common", element = "Nature", isNew = false })
	world.advance(0.5)
	save(world, device, "welcome")
	world.gui.GameUi.Reveal:Destroy()
	world.advance(1.1)
	assert(world.gui.GameUi:FindFirstChild("Reveal"), "the second reveal never came")
	world.advance(14)
	assert(not world.gui.GameUi:FindFirstChild("Reveal"), "an unwatched hatch should close itself, and a common copy shouldn't show")

	Hud.app().open("Summon")
	world.advance(1)
	save(world, device, "altar_soon") -- no server answer yet
	table.insert(world.services.ReplicatedStorage.children, remote)
	world.advance(1)
	assert(asked("GetState") > 0, "never asked for the state")
	open = true
	world.player:SetAttribute("Gems", 4000)
	world.advance(1)
	save(world, device, "altar_open") -- opened while the player was looking

	tap(world, "FREE SUMMON")
	assert(log[#log][1] == "GetState" and asked("Summon") == 1, "the free summon wasn't sent once")
	world.advance(3)
	save(world, device, "altar_result")
	world.gui.GameUi.Reveal:Destroy()
	allowed = false
	world.player:SetAttribute("Gems", 3000)
	world.advance(1)
	save(world, device, "altar_restricted")

	-- Two taps before the answer arrives must buy once.
	allowed = true
	world.player:SetAttribute("Gems", 2000)
	world.advance(1)
	for _ = 1, 2 do
		world.spawn(function()
			Hud.actions.summon(10, false)
		end)
	end
	world.advance(3)
	assert(asked("Summon") == 2, `a double tap sent {asked("Summon") - 1} summons`)
	world.gui.GameUi.Reveal:Destroy()

	Hud.app().open("Shop", "Gems")
	world.advance(0.3)
	save(world, device, "shop_live")
	tap(world, utf8.char(0xE002) .. "101")
	assert(asked("BuyGems") == 1, "buying gems wasn't sent")

	-- The limited pack: on the main screen and in the shop until it ends, then in neither.
	Hud.app().close()
	Hud.patch({ wave = { world = 1, worldName = "", wave = 12, best = 12, boss = false } })
	packs.LaunchPack.endsAt = world.player:GetServerTimeNow() + 20
	world.player:SetAttribute("HatchSkips", 5)
	world.advance(1.5)
	local offer = world.gui.GameUi.Hud.Offer
	assert(offer.props.Visible, "the limited pack isn't on the main screen")
	save(world, device, "offer_live")
	offer.events.Activated:Fire()
	world.advance(0.3)
	save(world, device, "packs_live")
	for _, key in { "LaunchPack", "HatcheryPack" } do
		world.spawn(function()
			Hud.actions.buyProduct(key)
		end)
		world.advance(1)
	end
	assert(asked("BuyPass") == 1 and asked("BuyGems") == 2, "the packs weren't asked for in the right way")
	assert(offer.props.Visible == false, "the offer should hide behind a window")
	local function onShelf()
		local found = false
		local function look(inst)
			if inst.props.Visible == false then
				return
			end
			found = found or inst.props.Text == "LAUNCH PACK"
			for _, child in inst.children do
				look(child)
			end
		end
		look(world.gui.GameUi.Window)
		return found
	end
	assert(onShelf(), "the limited pack isn't in the shop")
	world.advance(20)
	assert(not onShelf(), "the limited pack is still in the shop after its end")
	Hud.app().close()
	world.advance(1.5)
	assert(offer.props.Visible == false, "the limited pack is still on the main screen after its end")

	Hud.patch({ nests = { { unlocked = true, egg = { uid = "e1", rarity = "Legendary", name = "Egg", hatchTime = 7200 }, readyAt = 5000 } } })
	Hud.app().open("Eggs")
	tap(world, "SKIP")
	save(world, device, "skip_known")
	tap(world, "60")
	assert(log[#log - 1][1] == "SkipHatch" and log[#log - 1][2].with == "Gems", "the skip wasn't sent")
	save(world, device, "skip_refused")
end

-- Number formatting (BUG-009), and countdowns before the clock is synced (BUG-066).
do
	local world = FakeUi.new(".", DEVICES[1].size, DEVICES[1].bar)
	local time = world.load(world.client.UI.Format).time
	assert(time(1798200000) == "..." and time(35) == "0:35" and time(51 * 86400) == "51D 0H", "a countdown without a clock should show ...")
	local short = world.load(world.client.UI.Format).short
	for value, want in { [0] = "0", [999] = "999", [1000] = "1.00K", [12345] = "12.3K", [999999] = "999K", [1e6] = "1.00M", [1e9] = "1.00B", [2.5e12] = "2.50T", [1e15] = "1.00QA" } do
		assert(short(value) == want, `short({value}) gave {short(value)}, want {want}`)
	end
end
fs.writeFile(out .. "/index.json", serde.encode("json", names))
