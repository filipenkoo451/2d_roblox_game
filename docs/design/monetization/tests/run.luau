--!nolint
-- Tests for src/server/Monetization. Run from the repo root:
--   lune run docs/design/monetization/tests/run.luau
-- The service is loaded with stand-ins for Roblox's services, so receipts, passes and
-- requests run through the real code. Studio still has to confirm the real services.

local task = require("@lune/task")

local load = require("./load")
local Products = require("../../../../src/shared/Config/Products")
local Summons = require("../../../../src/shared/Config/Summons")
local Season = require("../../../../src/shared/Config/Season")
local Wallet = load("Wallet")
local Summon = load("Summon")
local Receipts = load("Receipts")
local HatchSkip = load("HatchSkip")

local passed, failed = 0, 0
local function test(name, body)
	local ok, err = pcall(body)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual, expected, what)
	if actual ~= expected then
		error(`{what or "value"}: got {actual}, expected {expected}`, 2)
	end
end
local function near(actual, expected, tolerance, what)
	if math.abs(actual - expected) > tolerance then
		error(`{what}: got {actual}, expected {expected} +/- {tolerance}`, 2)
	end
end

math.randomseed(20261221)
local random = math.random
local function pool()
	local result = {}
	for _, rarity in Summons.RARITIES do
		result[rarity] = { rarity .. "A", rarity .. "B", rarity .. "C" }
	end
	return result
end
local standard = Summons.Banners.Standard
local function fresh()
	return Wallet.of({})
end
-- A random source that always rolls the lowest rarity.
local function unlucky(low, _high)
	return low
end

-- Odds -------------------------------------------------------------------------------

test("shown odds add up to exactly 100 for every guarantee", function()
	for _, floor in { false, "Rare", "Legendary", "Mythic" } do
		local sum = 0
		for _, percent in Summon.rarityOdds(Summons, standard, floor or nil) do
			sum += percent
		end
		near(sum, 100, 1e-9, "sum")
		local each = 0
		for _, entry in Summon.dragonOdds(Summons, "Standard", standard, pool(), fresh(), floor or nil) do
			each += entry.percent
		end
		near(each, 100, 1e-9, "dragon sum")
	end
end)

test("shown odds match the design doc", function()
	local odds = Summon.rarityOdds(Summons, standard, nil)
	eq(odds.Common, 50)
	eq(odds.Legendary, 1.3)
	near(odds.Mythic, 0.18, 1e-12, "Mythic")
	near(odds.Secret, 0.02, 1e-12, "Secret")
end)

test("real rolls match the shown odds (400,000 rolls, pity held off)", function()
	local n, counts = 400000, {}
	local data = fresh()
	for _ = 1, n do
		data.pity = {}
		local r = Summon.roll(Summons, "Standard", standard, pool(), data, 1, random)[1]
		counts[r.rarity] = (counts[r.rarity] or 0) + 1
	end
	for rarity, percent in Summon.rarityOdds(Summons, standard, nil) do
		local p = percent / 100
		near((counts[rarity] or 0) / n, p, 5 * math.sqrt(p * (1 - p) / n), rarity)
	end
end)

test("the lifted 10th roll matches its shown odds", function()
	local n, counts = 100000, {}
	for _ = 1, n do
		local data = fresh()
		local i = 0
		local r = Summon.roll(Summons, "Standard", standard, pool(), data, 10, function(low, high)
			i += 1
			-- two random calls per summon (rarity, dragon): force the first nine to Common
			return if i <= 18 then low else random(low, high)
		end)[10]
		counts[r.rarity] = (counts[r.rarity] or 0) + 1
	end
	for rarity, percent in Summon.rarityOdds(Summons, standard, "Rare") do
		local p = percent / 100
		near((counts[rarity] or 0) / n, p, 5 * math.sqrt(p * (1 - p) / n) + 1e-9, rarity)
	end
end)

-- Pity -------------------------------------------------------------------------------

test("the worst luck still gives a Legendary at 80 and a Mythic at 300", function()
	local data = fresh()
	local legendary, mythic = {}, {}
	for i = 1, 600 do
		eq(Summon.pityLeft(Summons, standard, data).Mythic, 300 - (i - 1) % 300, "mythic left")
		local r = Summon.roll(Summons, "Standard", standard, pool(), data, 1, unlucky)[1]
		if r.rarity == "Legendary" then
			table.insert(legendary, i)
		elseif r.rarity == "Mythic" then
			table.insert(mythic, i)
		end
	end
	eq(table.concat(legendary, ","), "80,160,240,380,460,540")
	eq(table.concat(mythic, ","), "300,600")
	eq(data.starDust, 600, "dust")
end)

test("a 10-summon with bad luck gives a Rare on the 10th", function()
	local results = Summon.roll(Summons, "Standard", standard, pool(), fresh(), 10, unlucky)
	eq(results[10].rarity, "Rare")
	eq(results[9].rarity, "Common")
end)

test("featured dragon: half the share, then owed", function()
	local banner = table.clone(standard)
	banner.featured = { Legendary = "LegendaryB" }
	eq(Summon.problem(Summons, banner, pool()), nil)
	local data = fresh()
	data.pity = { Standard = { Legendary = 79 } }
	local miss = Summon.roll(Summons, "L", banner, pool(), data, 1, function(low, high)
		return if high == 1000 then high else low
	end)[1]
	assert(miss.dragonId ~= "LegendaryB", "should have missed")
	for _, entry in Summon.dragonOdds(Summons, "L", banner, pool(), data, "Legendary") do
		if entry.dragonId == "LegendaryB" then
			near(entry.percent, 99.8, 1e-9, "owed odds")
		end
	end
	data.pity.Standard.Legendary = 79
	local hit = Summon.roll(Summons, "L", banner, pool(), data, 1, function(low, high)
		return if high == 1000 then high else low
	end)[1]
	eq(hit.dragonId, "LegendaryB")
	eq(next(data.featuredOwed), nil, "owed flag cleared")
end)

test("a banner that can't keep its odds stays closed", function()
	local missing = pool()
	missing.Secret = {}
	assert(Summon.problem(Summons, standard, missing), "missing Secret")
	local wrong = table.clone(standard)
	wrong.weights = table.clone(standard.weights)
	wrong.weights.Common += 1
	assert(Summon.problem(Summons, wrong, pool()), "wrong total")
end)

-- Wallet, receipts, skips ------------------------------------------------------------

test("wallet spends the right Gems first, all or nothing", function()
	local data = fresh()
	Wallet.addEarned(data, 100)
	Wallet.addBought(data, 100)
	eq(Wallet.trySpend(data, 150, "earnedOnly"), false)
	eq(Wallet.trySpend(data, 201, "earnedFirst"), false)
	eq(Wallet.total(data), 200)
	eq(Wallet.trySpend(data, 150, "boughtFirst"), true)
	eq(data.boughtGems, 0)
	eq(data.earnedGems, 50)
	for _, bad in { 0, -5, 1.5, 0 / 0, math.huge, "5" } do
		eq(Wallet.trySpend(data, bad, "earnedFirst"), false, "bad amount")
	end
end)

test("a failed change puts the wallet back", function()
	local data = fresh()
	Wallet.addEarned(data, 100)
	local ok = pcall(Wallet.atomically, data, function()
		Wallet.trySpend(data, 100, "earnedFirst")
		data.pity.x = { Mythic = 5 }
		error("boom")
	end)
	eq(ok, false)
	eq(data.earnedGems, 100)
	eq(data.pity.x, nil)
end)

test("receipt: failed save is retried without granting twice", function()
	local data = fresh()
	local product = { gems = 400 }
	eq(Receipts.process(data, product, "p1", function() return false end), "retry")
	eq(data.boughtGems, 400)
	eq(Receipts.process(data, product, "p1", function() return true end), "granted")
	eq(data.boughtGems, 400)
	for i = 1, 500 do
		Receipts.apply(data, product, "x" .. i)
	end
	eq(#data.receipts, Receipts.KEEP)
end)

test("placeholder ids never match a receipt", function()
	eq((Receipts.findProduct(Products, 0)), nil)
end)

test("hatch tiers", function()
	eq(HatchSkip.tierFor(Products, 0), nil)
	eq(HatchSkip.tierFor(Products, 1800).key, "Up30m")
	eq(HatchSkip.tierFor(Products, 1801).key, "Up2h")
	eq(HatchSkip.tierFor(Products, 43200).key, "Up12h")
	eq(HatchSkip.tierFor(Products, 43201), nil)
end)

test("every product and pass is consistent", function()
	local gemsPerRobux = 0
	for _, key in { "Gems400", "Gems900", "Gems2000", "Gems5500", "Gems12000" } do
		local product = Products.DeveloperProducts[key]
		assert(product.gems / product.robux > gemsPerRobux, key .. " must be better value than the smaller pack")
		gemsPerRobux = product.gems / product.robux
	end
	for _, tier in Products.HatchTiers do
		eq(Products.DeveloperProducts[tier.product].hatchTier, tier.key)
	end
	for passKey in Products.PassEffects do
		assert(Products.Passes[passKey], passKey)
	end
end)

-- The service, with stand-in Roblox services -----------------------------------------

local function signal()
	local handlers = {}
	return {
		Connect = function(_, f) table.insert(handlers, f) end,
		Fire = function(_, ...) for _, f in handlers do f(...) end end,
	}
end

local function world(options)
	options = options or {}
	local w = { saves = {}, dragons = {}, skipped = {}, saveOk = true, restricted = false, policyFails = false, prompts = {} }
	local products = table.clone(Products)
	products.DeveloperProducts = {}
	local n = 100
	for key, product in Products.DeveloperProducts do
		local copy = table.clone(product)
		n += 1
		copy.id = if options.placeholders then 0 else n
		products.DeveloperProducts[key] = copy
	end
	products.Passes = {}
	for key, pass in Products.Passes do
		local copy = table.clone(pass)
		n += 1
		copy.id = if options.placeholders then 0 else n
		products.Passes[key] = copy
	end
	products.Packs = table.clone(Products.Packs)
	products.Packs.StarterPack = { dragonId = "EpicA", gems = 500 }
	w.products = products
	-- The real season dates, switched on, with a clock the test can move.
	w.season = table.clone(Season)
	w.season.ENABLED = true
	w.now = Season.List.Season1.startsAt
	w.season.current = function(now)
		for id, info in w.season.List do
			if w.season.ENABLED and now >= info.startsAt and now < info.endsAt then return id end
		end
		return nil
	end
	w.owned = {}

	local player = { UserId = 7, Parent = true, attributes = {} }
	function player:SetAttribute(k, v) self.attributes[k] = v end
	w.player = player

	local players = {
		PlayerAdded = signal(),
		PlayerRemoving = signal(),
		GetPlayers = function() return { player } end,
		GetPlayerByUserId = function(_, id) return if id == 7 and player.Parent then player else nil end,
	}
	w.players = players
	w.market = {
		PromptGamePassPurchaseFinished = signal(),
		PromptProductPurchaseFinished = signal(),
		PromptProductPurchase = function(_, _, id) table.insert(w.prompts, id) end,
		PromptGamePassPurchase = function(_, _, id) table.insert(w.prompts, id) end,
		GetPassOwnershipAsync = function(_, _, id)
			if w.passFails then error("offline") end
			return w.owned[id] or { Owned = false, Active = false }
		end,
	}
	local node = {}
	function node:WaitForChild(name) return if name == "Products" then "P" elseif name == "Summons" then "S" elseif name == "Season" then "Season" else node end
	local services = {
		Players = players,
		MarketplaceService = w.market,
		AnalyticsService = { LogEconomyEvent = function() end },
		PolicyService = {
			GetPolicyInfoForPlayerAsync = function()
				if w.onPolicy then w.onPolicy() end
				if w.policyFails then error("offline") end
				return { ArePaidRandomItemsRestricted = w.restricted }
			end,
		},
		ReplicatedStorage = node,
	}
	local modules = {
		P = products,
		S = Summons,
		Season = w.season,
		Wallet = Wallet,
		Summon = Summon,
		Receipts = Receipts,
		HatchSkip = HatchSkip,
	}
	w.clock = 0
	local env = {
		game = { GetService = function(_, name) return services[name] end },
		require = function(what) return modules[what] end,
		Enum = {
			ProductPurchaseDecision = { PurchaseGranted = "Granted", NotProcessedYet = "NotYet" },
			AnalyticsEconomyFlowType = { Source = "Source", Sink = "Sink" },
		},
		Random = { new = function() return { NextInteger = function(_, low, high) return random(low, high) end } end },
		Instance = { new = function() w.remote = {} return w.remote end },
		os = setmetatable({ clock = function() w.clock += 1 return w.clock end, time = function() return w.now end }, { __index = os }),
		task = { wait = function() task.wait() end, spawn = task.spawn },
		warn = function() end,
	}
	w.service = load("MonetizationService", env)
	w.eggs = { egg1 = { secondsLeft = 7000, dragonId = "RareB", pool = { "RareA", "RareB" } } }
	w.deps = {
		getData = function(p) return w.saves[p] end,
		saveNow = function() return w.saveOk end,
		getPool = pool,
		grantDragons = function(_, ids)
			if w.grantFails then error("bag exploded") end
			if w.bagFull then return false end
			for _, id in ids do table.insert(w.dragons, id) end
			return true
		end,
		getEgg = function(_, uid) return w.eggs[uid] end,
		skipHatch = function(_, uid)
			if not w.eggs[uid] then return false end
			w.eggs[uid] = nil
			table.insert(w.skipped, uid)
			return true
		end,
	}
	function w.boot()
		w.saves[player] = w.saves[player] or {}
		w.service.start(w.deps)
	end
	function w.ask(action, payload) return w.remote.OnServerInvoke(player, action, payload) end
	function w.buy(key, purchaseId)
		return w.market.ProcessReceipt({ PlayerId = 7, ProductId = products.DeveloperProducts[key].id, PurchaseId = purchaseId })
	end
	function w.data() return Wallet.of(w.saves[player]) end
	return w
end

test("service: a purchase grants once, even when repeated or when a save fails", function()
	local w = world()
	w.boot()
	w.saveOk = false
	eq(w.buy("Gems400", "a"), "NotYet")
	w.saveOk = true
	eq(w.buy("Gems400", "a"), "Granted")
	eq(w.buy("Gems400", "a"), "Granted")
	eq(w.data().boughtGems, 400)
	eq(w.player.attributes.Gems, 400)
end)

test("service: receipts wait when the save never loads or the product is unknown", function()
	local w = world()
	w.service.install()
	local early
	task.spawn(function() early = w.buy("Gems400", "a") end)
	eq(early, nil, "still waiting")
	w.boot()
	task.wait(0.1)
	eq(early, "Granted", "granted once the save loads")
	local left = world()
	left.service.install()
	local result
	task.spawn(function() result = left.buy("Gems400", "a") end)
	left.player.Parent = nil
	task.wait(0.1)
	eq(result, "NotYet", "player left")
	eq(w.market.ProcessReceipt({ PlayerId = 7, ProductId = 999999, PurchaseId = "b" }), "NotYet")
	eq(w.market.ProcessReceipt({ PlayerId = 8, ProductId = 101, PurchaseId = "c" }), "NotYet")
end)

test("service: nothing can be bought with placeholder ids", function()
	local w = world({ placeholders = true })
	w.boot()
	eq(w.ask("BuyGems", { key = "Gems400" }).error, "NotForSale")
	eq(w.ask("BuyPass", { key = "VIP" }).error, "NotForSale")
	w.ask("QuoteHatchSkip", { eggUid = "egg1" })
	eq(w.ask("SkipHatch", { eggUid = "egg1", with = "Robux" }).error, "NotForSale")
	eq(#w.prompts, 0)
end)

test("service: restricted players summon with earned Gems only", function()
	local w = world()
	w.restricted = true
	w.boot()
	w.buy("Gems2000", "a")
	eq(w.ask("Summon", { bannerId = "Standard", count = 1 }).error, "EarnedGemsOnly")
	w.service.addEarnedGems(w.player, 100, "Quest")
	eq(w.ask("Summon", { bannerId = "Standard", count = 1 }).ok, true)
	eq(w.data().boughtGems, 2000)
	eq(w.data().earnedGems, 0)
end)

test("service: a failed policy lookup counts as restricted, then recovers", function()
	local w = world()
	w.policyFails = true
	w.boot()
	w.buy("Gems400", "a")
	eq(w.ask("Summon", { bannerId = "Standard", count = 1 }).error, "EarnedGemsOnly")
	w.policyFails = false
	eq(w.ask("Summon", { bannerId = "Standard", count = 1 }).ok, true)
end)

test("service: free summon once per day, and bad requests are refused", function()
	local w = world()
	w.boot()
	eq(w.ask("Summon", { bannerId = "Standard", count = 1, free = true }).ok, true)
	eq(w.ask("Summon", { bannerId = "Standard", count = 1, free = true }).error, "NoFreeSummon")
	eq(w.ask("Summon", { bannerId = "Standard", count = 10, free = true }).error, "NoFreeSummon")
	for _, count in { 0, -1, 2, 1000, 0 / 0, "10" } do
		eq(w.ask("Summon", { bannerId = "Standard", count = count }).error, "BadRequest")
	end
	eq(w.ask("Summon", { bannerId = "Nope", count = 1 }).error, "BannerClosed")
	eq(w.ask("Hack", {}).error, "BadRequest")
	eq(w.ask("Summon", "x").error, "BadRequest")
	eq(#w.dragons, 1)
end)

test("service: a closed altar refuses every summon and charges nothing", function()
	local w = world()
	w.deps.canSummon = function(p) return w.saves[p].altarOpen == true end
	w.boot()
	w.service.addEarnedGems(w.player, 900, "Quest")
	for _, payload in {
		{ bannerId = "Standard", count = 1 },
		{ bannerId = "Standard", count = 10 },
		{ bannerId = "Standard", count = 1, free = true },
	} do
		eq(w.ask("Summon", payload).error, "AltarClosed")
	end
	eq(w.data().earnedGems, 900)
	eq(w.ask("GetState").freeSummons, Summons.FREE_PER_DAY)
	eq(#w.dragons, 0)

	-- The boss is beaten: the same requests work, and the free summon is still there.
	w.saves[w.player].altarOpen = true
	eq(w.ask("Summon", { bannerId = "Standard", count = 1, free = true }).ok, true)
	eq(w.data().earnedGems, 900)
	eq(w.ask("Summon", { bannerId = "Standard", count = 10 }).ok, true)
	eq(w.data().earnedGems, 900 - Summons.COST_TEN)
	eq(#w.dragons, 11)
end)

test("service: no Gems are lost when giving the dragons fails", function()
	local w = world()
	w.boot()
	w.service.addEarnedGems(w.player, 900, "Quest")
	w.grantFails = true
	eq(pcall(w.ask, "Summon", { bannerId = "Standard", count = 10 }), false)
	eq(w.data().earnedGems, 900)
	eq(w.data().starDust, 0)
end)

test("service: Star Dust exchange", function()
	local w = world()
	w.boot()
	eq(w.ask("ExchangeDust", { bannerId = "Standard", dragonId = "MythicB" }).error, "NotEnoughDust")
	w.data().starDust = 600
	eq(w.ask("ExchangeDust", { bannerId = "Standard", dragonId = "SecretA" }).error, "BadRequest")
	eq(w.ask("ExchangeDust", { bannerId = "Standard", dragonId = "MythicB" }).ok, true)
	eq(w.data().starDust, 0)
	eq(w.dragons[1], "MythicB")
end)

test("service: Robux hatch skip opens the egg, or is kept if the egg already hatched", function()
	local w = world()
	w.boot()
	eq(w.ask("SkipHatch", { eggUid = "egg1", with = "Robux" }).error, "QuoteFirst")
	w.ask("QuoteHatchSkip", { eggUid = "egg1" })
	eq(w.ask("SkipHatch", { eggUid = "egg1", with = "Robux" }).ok, true)
	eq(w.prompts[1], w.products.DeveloperProducts.Hatch2h.id)
	eq(w.buy("Hatch2h", "a"), "Granted")
	eq(w.skipped[1], "egg1")
	eq(w.data().hatchSkips.Up2h, 0)

	w.eggs.egg2 = { secondsLeft = 60, dragonId = "RareA" }
	w.ask("QuoteHatchSkip", { eggUid = "egg2" })
	w.ask("SkipHatch", { eggUid = "egg2", with = "Robux" })
	w.eggs.egg2 = nil
	eq(w.buy("Hatch30m", "b"), "Granted")
	eq(w.data().hatchSkips.Up30m, 1)
	w.eggs.egg3 = { secondsLeft = 60, dragonId = "RareA" }
	w.ask("QuoteHatchSkip", { eggUid = "egg3" })
	eq(w.ask("SkipHatch", { eggUid = "egg3", with = "Skip" }).ok, true)
	eq(w.data().hatchSkips.Up30m, 0)
end)

test("service: restricted players see the dragon before paying for a skip", function()
	local w = world()
	w.restricted = true
	w.boot()
	w.buy("Gems400", "a")
	eq(w.ask("SkipHatch", { eggUid = "egg1", with = "Gems" }).error, "QuoteFirst")
	eq(w.ask("QuoteHatchSkip", { eggUid = "egg1" }).dragonId, "RareB")
	eq(w.ask("SkipHatch", { eggUid = "egg1", with = "Gems" }).ok, true)
	eq(w.data().boughtGems, 340)

	local open = world()
	open.boot()
	local quote = open.ask("QuoteHatchSkip", { eggUid = "egg1" })
	eq(quote.dragonId, nil)
	eq(#quote.odds, 2)
	eq(quote.odds[1].percent, 50)
end)

test("service: a free trial gives the perk but never the Starter Pack gifts", function()
	local w = world()
	local starter, vip = w.products.Passes.StarterPack.id, w.products.Passes.VIP.id
	w.owned[starter] = { Owned = false, Active = true }
	w.owned[vip] = { Owned = false, Active = true }
	w.boot()
	task.wait()
	eq(w.service.passEffect(w.player, "offlineCapHours", 8), 10)
	eq(#w.dragons, 0)
	w.owned[starter] = { Owned = true, Active = true }
	w.market.PromptGamePassPurchaseFinished:Fire(w.player, starter, true)
	w.market.PromptGamePassPurchaseFinished:Fire(w.player, starter, true)
	task.wait()
	eq(#w.dragons, 1)
	eq(w.data().boughtGems, 500)
end)

test("service: every pack gives exactly its contents once, also after a rejoin", function()
	for key, pack in Products.Packs do
		local w = world()
		local id = w.products.Passes[key].id
		w.owned[id] = { Owned = true, Active = true }
		w.boot()
		task.wait()
		w.market.PromptGamePassPurchaseFinished:Fire(w.player, id, true)
		w.players.PlayerAdded:Fire(w.player)
		task.wait()
		eq(#w.dragons, 1, key .. " dragons")
		eq(w.dragons[1], w.products.Packs[key].dragonId, key)
		eq(w.data().boughtGems, pack.gems, key .. " gems")
		eq(w.data().earnedGems, 0)
		for tier, count in pack.skips or {} do
			eq(w.data().hatchSkips[tier], count, key .. " " .. tier)
		end
	end
end)

test("service: a pack that could not be given is tried again and gives nothing by halves", function()
	local w = world()
	w.owned[w.products.Passes.LaunchPack.id] = { Owned = true, Active = true }
	w.bagFull = true
	w.boot()
	task.wait()
	eq(w.data().boughtGems, 0)
	eq(next(w.data().hatchSkips), nil)
	w.bagFull = false
	w.players.PlayerAdded:Fire(w.player)
	task.wait()
	eq(#w.dragons, 1)
	eq(w.data().boughtGems, 2500)
end)

test("service: the limited pack stops selling at its end, but whoever paid still gets it", function()
	local w = world()
	w.boot()
	task.wait()
	local ends = Products.Packs.LaunchPack.endsAt
	w.now = ends - 1
	eq(w.ask("BuyPass", { key = "LaunchPack" }).ok, true)
	w.now = ends
	eq(w.ask("BuyPass", { key = "LaunchPack" }).error, "NotForSale")
	eq(w.ask("BuyPass", { key = "FrostPack" }).ok, true)
	local id = w.products.Passes.LaunchPack.id
	w.owned[id] = { Owned = true, Active = true }
	w.market.PromptGamePassPurchaseFinished:Fire(w.player, id, true)
	task.wait()
	eq(#w.dragons, 1)
	eq(w.ask("BuyPass", { key = "LaunchPack" }).error, "NotForSale")
end)

test("service: the Hatchery Pack adds its skips per purchase, never twice for one", function()
	local w = world()
	w.boot()
	eq(w.ask("BuyGems", { key = "HatcheryPack" }).ok, true)
	eq(w.ask("BuyGems", { key = "Hatch2h" }).error, "BadRequest")
	eq(w.buy("HatcheryPack", "a"), "Granted")
	eq(w.buy("HatcheryPack", "a"), "Granted")
	eq(w.player.attributes.HatchSkips, 6)
	eq(w.buy("HatcheryPack", "b"), "Granted")
	eq(w.data().hatchSkips.Up2h, 6)
	eq(w.data().hatchSkips.Up12h, 2)
	w.ask("QuoteHatchSkip", { eggUid = "egg1" })
	eq(w.ask("SkipHatch", { eggUid = "egg1", with = "Skip" }).ok, true)
	eq(w.player.attributes.HatchSkips, 11)
end)

test("service: a full bag refunds the summon", function()
	local w = world()
	w.boot()
	w.service.addEarnedGems(w.player, 100, "Quest")
	w.bagFull = true
	eq(pcall(w.ask, "Summon", { bannerId = "Standard", count = 1 }), false)
	eq(w.data().earnedGems, 100)
end)

test("service: a player on a trial can still buy the pass", function()
	local w = world()
	local vip = w.products.Passes.VIP.id
	w.owned[vip] = { Owned = false, Active = true }
	w.boot()
	task.wait(0.1)
	eq(w.service.hasPass(w.player, "VIP"), true)
	eq(w.ask("BuyPass", { key = "VIP" }).ok, true)
	w.owned[vip] = { Owned = true, Active = true }
	w.market.PromptGamePassPurchaseFinished:Fire(w.player, vip, true)
	eq(w.ask("BuyPass", { key = "VIP" }).error, "AlreadyOwned")
end)

test("service: the season pass is sold only while its season runs", function()
	local w = world()
	w.boot()
	task.wait()
	local info = w.season.List.Season1
	local function buy(at)
		w.now = at
		return w.ask("BuyPass", { key = "Season1" })
	end
	eq(buy(info.startsAt - 1).error, "NotForSale")
	eq(buy(info.endsAt).error, "NotForSale")
	w.season.ENABLED = false
	eq(buy(info.startsAt).error, "NotForSale")
	eq(#w.prompts, 0)
	eq(w.ask("BuyPass", { key = "VIP" }).ok, true) -- the others don't care about seasons
	w.season.ENABLED = true
	eq(buy(info.startsAt).ok, true)
	eq(buy(info.endsAt - 1).ok, true)
	eq(w.prompts[3], w.products.Passes.Season1.id)
end)

test("service: season rewards need a real purchase, and the answer is unknown until Roblox gives it", function()
	local w = world()
	local id = w.products.Passes.Season1.id
	w.passFails = true
	w.boot()
	eq(w.service.ownsPass(w.player, "Season1"), nil)
	w.owned[id] = { Owned = false, Active = true }
	w.passFails = false
	task.wait(0.2)
	eq(w.service.hasPass(w.player, "Season1"), true)
	eq(w.service.ownsPass(w.player, "Season1"), false)
	w.owned[id] = { Owned = true, Active = true }
	w.market.PromptGamePassPurchaseFinished:Fire(w.player, id, true)
	eq(w.service.ownsPass(w.player, "Season1"), true)
	eq(w.service.addBoughtGems(w.player, 200, "Season1_pass"), true)
	eq(w.data().boughtGems, 200)
	eq(w.data().earnedGems, 0)
end)

test("service: waitForPasses holds until ownership is really known", function()
	local w = world()
	w.passFails = true
	w.owned[w.products.Passes.VIP.id] = { Owned = true, Active = true }
	w.boot()
	local cap
	task.spawn(function()
		w.service.waitForPasses(w.player)
		cap = w.service.passEffect(w.player, "offlineCapHours", 8)
	end)
	eq(cap, nil)
	w.passFails = false
	task.wait(0.2)
	eq(cap, 10)
end)

test("service: a summon does nothing if the player left during the policy lookup", function()
	local w = world()
	w.policyFails = true
	w.boot()
	w.service.addEarnedGems(w.player, 100, "Quest")
	w.policyFails = false
	local old = w.data()
	w.onPolicy = function() w.saves[w.player] = nil end
	eq(w.ask("Summon", { bannerId = "Standard", count = 1 }).error, "NotReady")
	eq(old.earnedGems, 100)
end)

test("service: a cancelled skip prompt forgets the egg", function()
	local w = world()
	w.boot()
	w.ask("QuoteHatchSkip", { eggUid = "egg1" })
	w.ask("SkipHatch", { eggUid = "egg1", with = "Robux" })
	w.market.PromptProductPurchaseFinished:Fire(7, w.prompts[1], false)
	w.buy("Hatch2h", "a")
	eq(#w.skipped, 0)
	eq(w.data().hatchSkips.Up2h, 1)
end)

test("service: the summon reply carries the next odds, and 10th-roll odds include pity", function()
	local w = world()
	w.boot()
	w.service.addEarnedGems(w.player, 1000, "Quest")
	w.data().pity.Standard = { Legendary = 70, Mythic = 0 }
	near(w.ask("GetState").banners.Standard.tenthRarityOdds.Legendary, 99.8, 1e-9, "tenth")
	w.data().pity.Standard = { Legendary = 78, Mythic = 0 }
	local reply = w.ask("Summon", { bannerId = "Standard", count = 1 })
	local expected = Summon.rarityOdds(Summons, standard, Summon.dueFloor(Summons, standard, w.data()))
	eq(reply.banner.rarityOdds.Legendary, expected.Legendary)
end)

test("the real World 1 pool opens the altar, and the Starter Pack dragon is Epic", function()
	local shared = require("../../../../tests/lib/FakeRoblox").start()
	local Dragons = shared.module("ReplicatedStorage", "Shared", "Config", "Dragons")
	local real = {}
	for _, rarity in Summons.RARITIES do
		real[rarity] = Dragons.pool(1, rarity)
	end
	eq(Summon.problem(Summons, standard, real), nil)
	-- Every pack names its dragon and rarity in its description, and holds nothing random and no Gold.
	for key, pack in Products.Packs do
		local info = Dragons.List[pack.dragonId]
		assert(string.find(Products.Passes[key].description, `The {info.rarity} dragon {info.displayName}`, 1, true), key)
		for field in pack do
			assert(table.find({ "dragonId", "gems", "skips", "endsAt" }, field), `{key} has an unknown {field}`)
		end
	end
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	require("@lune/process").exit(1)
end
