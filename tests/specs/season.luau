--!strict
-- The winter event and season pass: every cane, level and reward counted once, and pass
-- owners always get what they paid for.

local FakeRoblox = require("../lib/FakeRoblox")
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors
local ask = Player.ask

-- The real service and config, with simple stand-ins for the systems that hold the goods.
local function setup()
	local world = FakeRoblox.start()
	local Season = world.module("ReplicatedStorage", "Shared", "Config", "Season")
	local Service = world.module("ServerScriptService", "Server", "Season", "SeasonService")
	Season.ENABLED = true
	local info = Season.List.Season1
	local t = {
		Season = Season, Service = Service, info = info, player = {} :: any, data = {} :: any,
		now = info.startsAt, pass = false :: boolean?, eggRoom = true, pushes = 0,
		earned = 0, bought = 0, gold = 0, eggs = {} :: { string }, keys = 0, dragons = {} :: { [string]: number },
	}
	Service.start({
		getData = function() return t.data end,
		now = function() return t.now end,
		ownsPass = function() return t.pass end,
		giveGems = function(_, n, bought)
			if bought then t.bought += n else t.earned += n end
			return true
		end,
		giveGoldMinutes = function(_, n) t.gold += n return true end,
		giveEgg = function(_, rarity) table.insert(t.eggs, rarity) return true end,
		hasEggRoom = function() return t.eggRoom end,
		giveSecretKeys = function(_, n) t.keys += n return true end,
		giveDragon = function(_, id)
			if t.dragons[id] then return false end
			t.dragons[id] = 0
			return true
		end,
		giveStar = function(_, id)
			if not t.dragons[id] then return false end
			t.dragons[id] += 1
			return true
		end,
		hasDragon = function(_, id) return t.dragons[id] ~= nil end,
		changeDragon = function(_, from, to)
			if not t.dragons[from] then return false end
			t.dragons[to], t.dragons[from] = t.dragons[from], nil
			return true
		end,
		push = function() t.pushes += 1 end,
	})
	return t
end

local function record(t): any
	t.Service.snapshot(t.player, t.data) -- creates it
	return t.data.seasons.Season1
end

local function reach(t, level: number)
	record(t).earned = (level - 1) * t.Season.CANES_PER_LEVEL
end

return function()
	test("the pass and the shop hold nothing random, and no Gold, which buys random pet eggs", function()
		local t = setup()
		for level = 1, t.Season.LEVELS do
			equal(t.Season.reward(t.info, "pass", level).egg, nil, `an egg in the pass at level {level}`)
			equal(t.Season.reward(t.info, "pass", level).goldMinutes, nil, `Gold in the pass at level {level}`)
		end
		for _, item in t.info.shop do
			equal(item.reward.egg, nil, `an egg in the shop item {item.id}`)
			equal(item.reward.goldMinutes, nil, `Gold in the shop item {item.id}`)
		end
	end)

	-- Fails as soon as Season.ENABLED is set to true with something still missing.
	test("a switched-on season has all its dragons and its pass", function()
		local world = FakeRoblox.start()
		local function config(name) return world.module("ReplicatedStorage", "Shared", "Config", name) end
		local Season, Dragons, Products = config("Season"), config("Dragons"), config("Products")
		for id, info in Season.List do
			local forms = table.clone(info.forms)
			for _, form in info.flavors do table.insert(forms, form) end
			local all = table.clone(forms)
			for _, item in info.shop do
				if item.reward.dragon then table.insert(all, item.reward.dragon) end
			end
			for _, dragonId in all do
				local dragon = Dragons.List[dragonId]
				assert(dragon or not Season.ENABLED, `{id}: the dragon {dragonId} doesn't exist`)
				if dragon then equal(dragon.world, 0, `{dragonId}'s world, so no egg or summon gives it`) end
			end
			-- Another rarity would mean another number of gear slots, with gear left in them.
			local first = Dragons.List[info.forms[1]]
			for _, form in forms do
				local dragon = Dragons.List[form]
				if first and dragon then equal(dragon.rarity, first.rarity, `{form}'s rarity`) end
				if first and dragon and table.find(info.forms, form) then
					for _, stat in { "displayName", "element", "role", "baseHp", "basePower", "attackInterval" } do
						equal(dragon[stat], first[stat], `{form}'s {stat}: growing only changes the look`)
					end
				end
			end
			local pass = Products.Passes[info.passKey]
			assert((pass and pass.id ~= 0) or not Season.ENABLED, `{id}: the pass {info.passKey} isn't on Roblox`)
		end
	end)

	test("while the season is switched off, or over, nothing is earned or sold", function()
		local t = setup()
		t.Season.ENABLED = false
		t.Service.questClaimed(t.player, false)
		equal(t.data.seasons, nil, "a record while off")
		equal(t.Service.snapshot(t.player, t.data), nil, "a snapshot while off")
		t.Season.ENABLED = true
		t.now = t.info.endsAt
		equal(select(2, t.Service.claim(t.player, "free", 1)), "NoSeason", "a claim after the end")
		equal(select(2, t.Service.buy(t.player, "Gems")), "NoSeason", "a purchase after the end")
	end)

	test("canes from play raise the level and can be spent; spending never lowers it", function()
		local t = setup()
		for _ = 1, 250 do t.Service.killed(t.player) end
		equal(record(t).canes, 2, "canes from 250 kills")
		for _ = 1, 3 do t.Service.questClaimed(t.player, false) end
		t.Service.questClaimed(t.player, true)
		equal(record(t).earned, 102, "canes after a day of quests")
		reach(t, 3)
		record(t).canes = 300
		equal(t.Service.buy(t.player, "Gems"), true, "100 Gems")
		equal(record(t).canes, 100, "canes left")
		equal(t.bought, 100, "Gems, counted as bought")
		equal(t.Service.snapshot(t.player, t.data).level, 3, "the level after spending")
	end)

	test("each level pays once, and only when it is reached", function()
		local t = setup()
		equal(t.Service.claim(t.player, "free", 1), true, "level 1")
		equal(record(t).canes, 50, "canes to spend")
		equal(record(t).earned, 0, "reward canes don't raise the level")
		equal(select(2, t.Service.claim(t.player, "free", 1)), "AlreadyClaimed", "level 1 twice")
		equal(select(2, t.Service.claim(t.player, "free", 5)), "NotReached", "level 5 too early")
		equal(select(2, t.Service.claim(t.player, "pass", 1)), "NeedsPass", "a pass reward without the pass")
		t.pass = nil
		equal(select(2, t.Service.claim(t.player, "pass", 1)), "Loading", "a pass reward before Roblox answers")
		for _, bad in { 0, -1, 31, 1.5, 0 / 0, math.huge, "1", {} } :: { any } do
			equal(select(2, t.Service.claim(t.player, "free", bad)), "BadRequest", `level {tostring(bad)}`)
		end
		equal(select(2, t.Service.claim(t.player, "vip", 1)), "BadRequest", "an unknown column")
	end)

	test("buying the pass late gives every level reached so far", function()
		local t = setup()
		reach(t, 30)
		t.pass = true
		equal(select(2, t.Service.claim(t.player, "pass", 30)), "ClaimDragonFirst", "the star before the dragon")
		equal(t.bought, 0, "Gems from the refused level")
		for level = 1, 30 do
			equal(t.Service.claim(t.player, "pass", level), true, `pass level {level}`)
		end
		equal(t.dragons.Sugarmaw, 1, "Sugarmaw's stars")
		equal(t.bought, 1000, "Gems from the pass")
		equal(t.earned, 0, "none of them count as earned")
	end)

	test("claim all gives everything ready once, with one push, and leaves waiting eggs", function()
		local t = setup()
		reach(t, 30)
		t.eggRoom = false
		local pushes = t.pushes
		local given, waiting = t.Service.claimAll(t.player)
		equal(given, 28, "free rewards without the two eggs")
		equal(waiting, "EggsFull", "why the eggs wait")
		equal(t.pushes - pushes, 1, "pushes")
		equal(t.dragons.SugarmawBaby or t.dragons.Sugarmaw, nil, "the pass dragon without the pass")
		t.pass, t.eggRoom = true, true
		equal(t.Service.claimAll(t.player), 32, "the pass column and the eggs")
		equal(t.dragons.Sugarmaw, 1, "Sugarmaw's stars")
		equal(t.bought, 1000, "Gems from the pass")
		equal(t.Service.claimAll(t.player), 0, "a second tap")
	end)

	test("cheaper levels: an old save keeps its canes and claims, and only the new levels pay", function()
		local t = setup()
		t.pass = true
		t.Season.CANES_PER_LEVEL = 150 -- the cost until 2026-12-25
		local r = record(t)
		r.earned, r.canes = 1000, 40 -- level 7, most canes spent
		local function claimed(): number
			local n = 0
			for _, track in r.claimed do
				for _ in track do
					n += 1
				end
			end
			return n
		end
		for _, track in { "free", "pass" } do
			for level = 1, 7 do
				t.Service.claim(t.player, track, level)
			end
		end
		t.dragons.SugarmawBaby = t.dragons.SugarmawBaby or 0
		local before, canes = claimed(), r.canes
		t.Season.CANES_PER_LEVEL = 100
		equal(t.Season.levelFor(r.earned), 11, "the level now")
		for _, track in { "free", "pass" } do
			for level = 1, 7 do
				equal(select(2, t.Service.claim(t.player, track, level)), "AlreadyClaimed", `{track} {level} again`)
			end
		end
		equal(r.canes, canes, "canes")
		equal(claimed(), before, "claims kept")
		equal(select(2, t.Service.claim(t.player, "free", 12)), "NotReached", "level 12")
		equal((t.Service.claimAll(t.player)), 8, "levels 8 to 11 on both tracks")
		equal(select(2, t.Service.claim(t.player, "free", 11)), "AlreadyClaimed", "level 11 again")
		equal((t.Service.claimAll(t.player)), 0, "claim all again")
		t.Service.questClaimed(t.player, false) -- the next levels bring the grown look
		t.Service.questClaimed(t.player, true)
		t.Service.questClaimed(t.player, true)
		t.Service.questClaimed(t.player, true)
		equal(t.dragons.SugarmawYoung ~= nil, true, "the young look past level 10")
	end)

	test("the pass dragon grows at levels 10 and 20 and keeps its stars", function()
		local t = setup()
		t.pass = true
		t.Service.claim(t.player, "pass", 1)
		equal(t.dragons.SugarmawBaby, 0, "the baby")
		t.dragons.SugarmawBaby = 1
		reach(t, 9)
		record(t).earned += t.Season.CANES_PER_LEVEL - 20
		t.Service.questClaimed(t.player, false)
		equal(t.dragons.SugarmawYoung, 1, "the young one at level 10")
		equal(t.dragons.SugarmawBaby, nil, "the baby at level 10")
		reach(t, 19)
		record(t).earned += t.Season.CANES_PER_LEVEL - 40
		t.Service.questClaimed(t.player, true)
		equal(t.dragons.Sugarmaw, 1, "the adult at level 20")
		equal(t.dragons.SugarmawYoung, nil, "the young one at level 20")
	end)

	test("the final flavor needs level 30, keeps the dragon and can be changed", function()
		local t = setup()
		t.pass = true
		equal(t.Service.claim(t.player, "pass", 1), true, "the dragon")
		equal(select(2, t.Service.chooseFlavor(t.player, "Mint")), "NotReached", "too early")
		reach(t, 30)
		equal(t.Service.chooseFlavor(t.player, "Mint"), true, "Mint")
		equal(t.Service.claim(t.player, "pass", 30), true, "the star after choosing")
		equal(t.dragons.SugarmawMint, 1, "stars on the Mint form")
		equal(t.Service.chooseFlavor(t.player, "Cinnamon"), true, "Cinnamon instead")
		equal(t.dragons.SugarmawCinnamon, 1, "stars kept")
		equal(t.dragons.SugarmawMint, nil, "the old form")
		equal(select(2, t.Service.chooseFlavor(t.player, "Bacon")), "BadRequest", "an unknown flavor")
	end)

	test("the shop respects prices, limits and stars without a dragon", function()
		local t = setup()
		record(t).canes = 799
		equal(select(2, t.Service.buy(t.player, "Gingerscale")), "NotEnoughCanes", "too poor")
		record(t).canes = 10000
		equal(select(2, t.Service.buy(t.player, "GingerscaleStar")), "NeedsDragon", "a star first")
		equal(t.Service.buy(t.player, "Gingerscale"), true, "the dragon")
		equal(select(2, t.Service.buy(t.player, "Gingerscale")), "SoldOut", "the dragon twice")
		for _ = 1, 5 do equal(t.Service.buy(t.player, "GingerscaleStar"), true, "a star") end
		equal(select(2, t.Service.buy(t.player, "GingerscaleStar")), "SoldOut", "a sixth star")
		equal(record(t).canes, 10000 - 800 - 1500, "canes left")
		for _, bad in { 5, {}, "Nope", 0 / 0 } :: { any } do
			equal(select(2, t.Service.buy(t.player, bad)), "BadRequest", "a bad item")
		end
	end)

	test("canes from the pass never become Gold: they are spent last and end as bought Gems", function()
		local t = setup()
		local r = record(t)
		t.pass = true
		equal(t.Service.claim(t.player, "pass", 1), true, "the dragon")
		reach(t, 3)
		equal(t.Service.claim(t.player, "pass", 2), true, "20 canes")
		equal(t.Service.claim(t.player, "pass", 3), true, "20 more")
		equal(r.passCanes, 40, "canes from the pass")
		r.canes += 190
		equal(t.Service.buy(t.player, "Gems"), true, "a purchase of 200")
		equal(r.canes, 30, "canes left")
		equal(r.passCanes, 30, "all of them from the pass, as 190 free ones went first")
		for _, track in { "free", "pass" } do
			for level = 1, 3 do r.claimed[track][tostring(level)] = true end
		end
		r.canes += 60
		local gems = t.bought
		t.now = t.info.endsAt
		t.Service.settle(t.player)
		equal(t.gold, 60 * t.Season.LEFTOVER_GOLD_MINUTES, "Gold, for the 60 free canes only")
		equal(t.bought - gems, 15, "bought Gems for the 30 from the pass")
	end)

	test("a full egg bag keeps the egg claimable", function()
		local t = setup()
		reach(t, 10)
		t.eggRoom = false
		equal(select(2, t.Service.claim(t.player, "free", 10)), "EggsFull", "no room")
		t.eggRoom = true
		equal(t.Service.claim(t.player, "free", 10), true, "with room")
		equal(#t.eggs, 1, "eggs")
	end)

	test("when the season ends, unclaimed rewards arrive once and canes become Gold", function()
		local t = setup()
		reach(t, 30)
		record(t).canes = 100
		t.now = t.info.endsAt
		t.pass = nil
		t.Service.settle(t.player)
		equal(#t.eggs, 0, "eggs while Roblox hasn't answered about the pass")
		t.pass, t.eggRoom = true, false
		t.Service.settle(t.player)
		equal(#t.eggs, 0, "eggs with a full bag")
		equal(t.dragons.Sugarmaw, 1, "the dragon and its star don't wait for the eggs")
		t.eggRoom = true
		t.Service.settle(t.player)
		equal(#t.eggs, 2, "eggs with room")
		equal(t.data.seasons.Season1.canes, 0, "canes left")
		local gold, gems, keys = t.gold, t.bought, t.keys
		t.Service.settle(t.player)
		equal(t.gold == gold and t.bought == gems and t.keys == keys and #t.eggs == 2, true, "nothing is paid again")
	end)

	test("a pass owner who never played still gets the dragon; a stranger gets nothing", function()
		local t = setup()
		t.now = t.info.endsAt + 86400
		t.Service.settle(t.player)
		equal(t.data.seasons, nil, "a record for someone without the pass")
		t.pass = true
		t.Service.settle(t.player)
		equal(t.dragons.SugarmawBaby, 0, "Sugarmaw")
	end)

	test("a pass that Roblox confirms after the payout is still paid in full", function()
		local t = setup()
		reach(t, 30)
		t.now = t.info.endsAt
		t.Service.settle(t.player)
		equal(#t.eggs, 2, "the free eggs")
		equal(t.dragons.Sugarmaw, nil, "no dragon without the pass")
		t.pass = true
		t.Service.settle(t.player)
		equal(t.dragons.Sugarmaw, 1, "the dragon with its star")
		equal(#t.eggs, 2, "the free eggs aren't paid again")
	end)

	-- From here on: the whole real server.
	local START = 0 -- the test clock starts on 2027-01-15, inside Season 1

	-- The season's dragons don't exist yet, so these stand in for them.
	local function open(world): any
		local Season = world.module("ReplicatedStorage", "Shared", "Config", "Season")
		local Dragons = world.module("ReplicatedStorage", "Shared", "Config", "Dragons")
		Season.ENABLED = true
		for _, id in { "SugarmawBaby", "SugarmawYoung", "Sugarmaw", "SugarmawMint" } do
			local d = table.clone(Dragons.List.Umbravex)
			d.id, d.world = id, 0
			Dragons.List[id] = d
		end
		return Season
	end

	test("while off, players see nothing and an old save loads and stays playable", function()
		local cloud = FakeRoblox.newCloud()
		local world, m = Player.server(cloud, "A", START)
		world.module("ReplicatedStorage", "Shared", "Config", "Season").ENABLED = false
		local player = Player.join(world, "Old")
		m.Data.getData(player).seasons = nil -- a save from before seasons
		world.leave(player)
		world.advance(10)
		local world2, m2 = Player.server(cloud, "B", world.now + 60)
		world2.module("ReplicatedStorage", "Shared", "Config", "Season").ENABLED = false
		local again = Player.join(world2, "Old")
		equal(type(m2.Data.getData(again).seasons), "table", "the new field")
		world2.advance(120)
		equal(next(m2.Data.getData(again).seasons), nil, "a season record while off")
		equal(ask(world2, again, "GetState").state.season, nil, "the season in the state")
		equal(ask(world2, again, "ClaimSeason", { track = "free", level = 1 }).error, "NoSeason", "a claim")
		noErrors(world)
		noErrors(world2)
	end)

	test("on the real server: quests and kills pay canes, claims survive a rejoin", function()
		local cloud = FakeRoblox.newCloud()
		local world, m = Player.server(cloud, "A", START)
		local Season = open(world)
		Season.Earn.killsPerCane = 1
		local player = Player.join(world, "Player")
		ask(world, player, "ChooseStarter", { dragonId = "Ember" })
		local data = m.Data.getData(player)
		world.advance(60)
		world.send(player, "CombatEvent", "SetPaused", true)
		world.advance(1)
		local record1 = data.seasons.Season1
		assert(record1 and record1.earned > 0, "no canes from fighting")
		local before = record1.earned
		local quest = data.daily.quests[1]
		quest.progress = quest.goal
		equal(ask(world, player, "ClaimQuest", { questId = quest.id }).ok, true, "a quest")
		equal(record1.earned, before + 20, "canes after a quest")
		for _, bad in { false, 5, {}, { track = {}, level = {} }, { itemId = {} }, { flavor = 1 } } :: { any } do
			for _, action in { "ClaimSeason", "BuySeasonItem", "ChooseFlavor" } do
				equal(ask(world, player, action, bad).ok, false, `a bad {action}`)
			end
		end
		equal(ask(world, player, "ClaimSeason", { track = "free", level = 1 }).ok, true, "level 1")
		equal(ask(world, player, "ClaimSeason", { track = "pass", level = 1 }).error, "NeedsPass", "the pass column")
		local canes = record1.canes
		world.leave(player)
		world.advance(10)
		local world2, m2 = Player.server(cloud, "B", world.now + 60)
		open(world2)
		local again = Player.join(world2, "Player")
		equal(ask(world2, again, "ClaimSeason", { track = "free", level = 1 }).error, "AlreadyClaimed", "level 1 after a rejoin")
		assert(m2.Data.getData(again).seasons.Season1.canes >= canes, "canes were lost")
		noErrors(world)
		noErrors(world2)
	end)

	test("a pass dragon costs half the Gold on every button, others the full price", function()
		local world, m = Player.server(nil, nil, START)
		open(world)
		local Config = world.module("ReplicatedStorage", "Shared", "CombatConfig")
		local player = Player.join(world, "Player")
		world.send(player, "CombatEvent", "SetPaused", true)
		local data = m.Data.getData(player)
		data.level = 40
		assert(m.Roster.grantDragons(player, { "Sugarmaw", "Mossling" }, "test"))
		local uids = {}
		for uid, d in data.dragons do uids[d.id] = uid d.level = 39 end
		local full = Config.dragonLevelCost(39)
		local state = ask(world, player, "GetState").state
		equal(state.dragons[uids.Sugarmaw].levelCost, math.ceil(full / 2), "the shown price")
		equal(state.dragons[uids.Mossling].levelCost, full, "another dragon's price")
		data.team = { uids.Sugarmaw }
		data.gold = full
		equal(m.Roster.levelAllPreview(data).gold, math.ceil(full / 2), "the level-all price")
		equal(m.Roster.levelAll(player), 1, "levels bought")
		equal(data.gold, full - math.ceil(full / 2), "Gold left after level all")
		data.dragons[uids.Sugarmaw].level = 39
		data.gold = math.ceil(full / 2)
		equal(m.Roster.levelDragon(player, uids.Sugarmaw), true, "one level")
		equal(data.gold, 0, "Gold left")
		equal(m.Roster.changeDragon(player, "Sugarmaw", "SugarmawMint"), true, "the final flavor")
		equal(data.dragons[uids.Sugarmaw].level, 40, "its level is kept")
		equal(ask(world, player, "GetState").state.dragons[uids.Sugarmaw].id, "SugarmawMint", "the new form")
		noErrors(world)
	end)
end
