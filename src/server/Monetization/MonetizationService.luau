--!strict
-- Gems, summons, passes and Robux purchases, tied to Roblox services.
-- Boot.server.luau calls install() so receipts always have a handler. The game's main
-- server script calls start(deps) once the save system is ready; until then every
-- request is refused and every receipt waits.
-- How other areas use this: docs/design/monetization/integration.md.

local AnalyticsService = game:GetService("AnalyticsService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Products = require(ConfigFolder:WaitForChild("Products")) :: any
local Season = require(ConfigFolder:WaitForChild("Season")) :: any
local Summons = require(ConfigFolder:WaitForChild("Summons")) :: any

local HatchSkip = require(script.Parent:WaitForChild("HatchSkip"))
local Receipts = require(script.Parent:WaitForChild("Receipts"))
local Summon = require(script.Parent:WaitForChild("Summon"))
local Wallet = require(script.Parent:WaitForChild("Wallet"))

export type Deps = {
	getData: (player: Player) -> { [string]: any }?, -- live save table, nil until loaded
	saveNow: (player: Player) -> boolean, -- yields until the save is durable
	-- The rest may be missing until those systems exist. None of them may yield.
	-- grantDragons and skipHatch do all of their work or none, and return whether they did.
	getPool: ((bannerId: string) -> { [string]: { string } })?, -- rarity -> dragon ids
	grantDragons: ((player: Player, dragonIds: { string }, source: string) -> boolean)?,
	-- pool = every dragon this egg could have held, each equally likely
	getEgg: ((player: Player, eggUid: string) -> { secondsLeft: number, dragonId: string, pool: { string }? }?)?,
	skipHatch: ((player: Player, eggUid: string) -> boolean)?,
	-- False until the player has opened the altar in the tutorial. Must stay true for anyone who paid.
	canSummon: ((player: Player) -> boolean)?,
}

type Session = {
	paidRandomAllowed: boolean?, -- nil = not known yet, treated as not allowed
	passes: { [string]: boolean }, -- bought or on a free trial: gives the perks
	owned: { [string]: boolean }, -- really bought
	checked: { [string]: boolean }, -- ownership is known, whatever the answer
	pendingEgg: string?, -- egg the player was looking at when a Robux skip was prompted
	quotedEggs: { [string]: boolean }, -- eggs whose contents or odds were sent to the player
	lastRequest: number,
}

type Reply = { ok: boolean, error: string?, [string]: any }

local REQUEST_COOLDOWN = 0.2
local PASS_RETRY_MAX = 60 -- longest pause in seconds between ownership checks that fail
local PASS_CONFIRM_TRIES = 5 -- checks after a purchase, in case Roblox still gives the old answer

local MonetizationService = {}

local deps: Deps? = nil
local sessions: { [Player]: Session } = {}
local installed = false
local rng = Random.new()

local function nextInteger(low: number, high: number): number
	return rng:NextInteger(low, high)
end

local function sessionOf(player: Player): Session
	local found = sessions[player]
	if found then
		return found
	end
	local session: Session = { passes = {}, owned = {}, checked = {}, quotedEggs = {}, lastRequest = -math.huge }
	if player.Parent then
		sessions[player] = session
	end
	return session
end

local function dataOf(player: Player): Wallet.Data?
	local save = deps and deps.getData(player)
	return if save then Wallet.of(save) else nil
end

-- Waits for as long as the player stays. An unconfirmed receipt only comes back on the
-- next purchase or join, so giving up early would leave a paid player with nothing.
local function waitForData(player: Player): Wallet.Data?
	while player.Parent do
		local data = dataOf(player)
		if data then
			return data
		end
		task.wait(0.25)
	end
	return nil
end

local function publish(player: Player, data: Wallet.Data)
	player:SetAttribute("Gems", Wallet.total(data))
	player:SetAttribute("StarDust", data.starDust)
	player:SetAttribute("HatchSkips", Wallet.totalSkips(data))
end

local function logGems(player: Player, flow: Enum.AnalyticsEconomyFlowType, amount: number, kind: string, sku: string)
	local data = dataOf(player)
	if data then
		pcall(function()
			AnalyticsService:LogEconomyEvent(player, flow, "Gems", amount, Wallet.total(data), kind, sku)
		end)
	end
end

-- Gems for the rest of the game ------------------------------------------------------

-- Gems won in play (quests, bosses, login). Returns false if the save isn't loaded.
function MonetizationService.addEarnedGems(player: Player, amount: number, source: string): boolean
	local data = dataOf(player)
	if not data or not Wallet.isAmount(amount) then
		return false
	end
	Wallet.addEarned(data, amount)
	publish(player, data)
	logGems(player, Enum.AnalyticsEconomyFlowType.Source, amount, "Gameplay", source)
	return true
end

-- Gems that came with something paid for (the season pass). They count as bought, so the
-- rules for paid random items apply to them.
function MonetizationService.addBoughtGems(player: Player, amount: number, source: string): boolean
	local data = dataOf(player)
	if not data or not Wallet.isAmount(amount) then
		return false
	end
	Wallet.addBought(data, amount)
	publish(player, data)
	logGems(player, Enum.AnalyticsEconomyFlowType.Source, amount, "IAP", source)
	return true
end

-- For things that are not random. Uses bought Gems first, so earned Gems stay free for summons.
function MonetizationService.trySpendGems(player: Player, amount: number, sink: string): boolean
	local data = dataOf(player)
	if not data or not Wallet.trySpend(data, amount, "boughtFirst") then
		return false
	end
	publish(player, data)
	logGems(player, Enum.AnalyticsEconomyFlowType.Sink, amount, "Gameplay", sink)
	return true
end

-- Passes -----------------------------------------------------------------------------

function MonetizationService.hasPass(player: Player, passKey: string): boolean
	local session = sessions[player]
	return session ~= nil and session.passes[passKey] == true
end

-- Really bought, not a free trial. nil until Roblox has answered.
function MonetizationService.ownsPass(player: Player, passKey: string): boolean?
	local pass = Products.Passes[passKey]
	if not pass or pass.id == 0 then
		return false
	end
	local session = sessions[player]
	if not session or not session.checked[passKey] then
		return nil
	end
	return session.owned[passKey] == true
end

-- Yields until every pass has been checked. Call this before a one-time payout that
-- depends on a pass, such as offline earnings. Returns false if the player left first.
function MonetizationService.waitForPasses(player: Player): boolean
	while player.Parent do
		local session = sessionOf(player)
		local ready = deps ~= nil
		for passKey, pass in Products.Passes do
			ready = ready and (pass.id == 0 or session.checked[passKey] == true)
		end
		if ready then
			return true
		end
		task.wait(0.25)
	end
	return false
end

-- The best value of one pass effect ("maxSpeed", "extraNests"...), or the default.
function MonetizationService.passEffect(player: Player, effect: string, default: any): any
	local value = default
	for passKey, effects in Products.PassEffects do
		local found = effects[effect]
		if found ~= nil and MonetizationService.hasPass(player, passKey) then
			value = if type(found) == "number" and type(value) == "number" then math.max(value, found) else found
		end
	end
	return value
end

-- Whether a pack could be handed over right now.
local function packReady(passKey: string): boolean
	return Products.Packs[passKey].dragonId ~= "" and deps ~= nil and deps.grantDragons ~= nil
end

-- Whoever owns the pass gets the pack, also when a limited one has ended since: they paid for it.
local function grantPack(player: Player, passKey: string)
	local pack = Products.Packs[passKey]
	local data = waitForData(player)
	if not data or data.claimed[passKey] or not packReady(passKey) then
		return
	end
	local grantDragons = (deps :: Deps).grantDragons :: any
	-- The claim and the gifts land in the same save, so a crash keeps both or neither.
	if grantDragons(player, { pack.dragonId }, passKey) ~= true then
		warn(`{passKey} could not be given; it is tried again on the next join`)
		return
	end
	Wallet.addBought(data, pack.gems)
	if pack.skips then
		Wallet.addSkips(data, pack.skips)
	end
	data.claimed[passKey] = true
	publish(player, data)
	logGems(player, Enum.AnalyticsEconomyFlowType.Source, pack.gems, "IAP", passKey)
	;(deps :: Deps).saveNow(player)
end

-- justBought: Roblox has just reported a purchase or a trial, so a plain "no" is stale.
local function refreshPass(player: Player, passKey: string, justBought: boolean)
	local pass = Products.Passes[passKey]
	if pass.id == 0 then
		return
	end
	local failures, confirms = 0, 0
	while player.Parent do
		local ok, info = pcall(function()
			return (MarketplaceService :: any):GetPassOwnershipAsync(player, pass.id)
		end)
		if not player.Parent then
			return
		end
		if ok then
			local session = sessionOf(player)
			-- Active covers a real purchase and a free trial; a trial lasts the whole session.
			session.passes[passKey] = info.Active == true
			session.owned[passKey] = info.Owned == true
			session.checked[passKey] = true
			player:SetAttribute("Pass_" .. passKey, info.Active == true)
			if Products.Packs[passKey] and info.Owned == true then
				grantPack(player, passKey)
			end
			confirms += 1
			if not justBought or info.Owned == true or confirms >= PASS_CONFIRM_TRIES then
				return
			end
			task.wait(2)
		else
			failures += 1
			warn(`Pass check {passKey} failed ({failures}): {info}`)
			task.wait(math.min(2 ^ failures, PASS_RETRY_MAX))
		end
	end
end

-- Regional rules ---------------------------------------------------------------------

-- True only when Roblox says this player may use paid random items. A failed lookup
-- counts as no, and is tried again on the next request.
local function paidRandomAllowed(player: Player): boolean
	local session = sessionOf(player)
	if session.paidRandomAllowed == nil then
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if ok and type(info) == "table" and type(info.ArePaidRandomItemsRestricted) == "boolean" then
			session.paidRandomAllowed = not info.ArePaidRandomItemsRestricted
		end
	end
	return session.paidRandomAllowed == true
end

-- Receipts ---------------------------------------------------------------------------

local function useOwnedSkip(player: Player, data: Wallet.Data, eggUid: string): boolean
	local getEgg, skipHatch = deps and deps.getEgg, deps and deps.skipHatch
	local egg = getEgg and getEgg(player, eggUid)
	if not egg or not skipHatch then
		return false
	end
	local tier = HatchSkip.ownedTier(Products, data, egg.secondsLeft)
	if not tier or not skipHatch(player, eggUid) then
		return false
	end
	data.hatchSkips[tier.key] -= 1
	publish(player, data)
	return true
end

local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local retry = Enum.ProductPurchaseDecision.NotProcessedYet
	local key, product = Receipts.findProduct(Products, receipt.ProductId)
	if not key then
		warn(`Receipt for unknown product {receipt.ProductId}; leaving it unconfirmed`)
		return retry
	end
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local data = player and waitForData(player)
	if not player or not data then
		return retry
	end

	local outcome = Receipts.process(data, product, tostring(receipt.PurchaseId), function()
		return (deps :: Deps).saveNow(player) == true
	end, function()
		publish(player, data)
		if product.gems then
			logGems(player, Enum.AnalyticsEconomyFlowType.Source, product.gems, "IAP", key)
		end
		local session = sessions[player]
		if product.hatchTier and session and session.pendingEgg then
			-- If the egg hatched meanwhile, the player simply keeps the skip for another egg.
			local eggUid = session.pendingEgg
			session.pendingEgg = nil
			local ok, err = pcall(useOwnedSkip, player, data, eggUid)
			if not ok then
				warn(`Hatch skip kept unused after an error: {err}`)
			end
		end
	end)
	return if outcome == "granted" then Enum.ProductPurchaseDecision.PurchaseGranted else retry
end

-- Requests from the client -----------------------------------------------------------

local function fail(reason: string): Reply
	return { ok = false, error = reason }
end

local function openBanner(bannerId: unknown): (any, any)
	local banner = if type(bannerId) == "string" then Summons.Banners[bannerId] else nil
	local getPool = deps and deps.getPool
	if not banner or not getPool or not (deps :: Deps).grantDragons then
		return nil, nil
	end
	local pool = getPool(bannerId :: string)
	if not pool or not Summon.isOpen(banner, os.time()) then
		return nil, nil
	end
	local problem = Summon.problem(Summons, banner, pool)
	if problem then
		warn(`Banner {bannerId} is closed: {problem}`)
		return nil, nil
	end
	return banner, pool
end

local function today(): number
	return os.time() // 86400
end

local function freeSummonsLeft(data: Wallet.Data): number
	return if data.freeDay == today() then math.max(0, Summons.FREE_PER_DAY - data.freeUsed) else Summons.FREE_PER_DAY
end

local actions: { [string]: (player: Player, data: Wallet.Data, payload: any, allowed: boolean) -> Reply } = {}

-- Handlers never yield before they use data.

-- Everything the altar shows for one banner. The odds are those of the very next summon.
local function describeBanner(bannerId: string, banner: any, pool: any, data: Wallet.Data): { [string]: any }
	local floor = Summon.dueFloor(Summons, banner, data)
	local tenthFloor = Summon.tenthFloor(Summons, banner, data)
	return {
		name = banner.name,
		endsAt = banner.endsAt,
		featured = banner.featured,
		normalWeights = banner.normalWeights,
		rarityOdds = Summon.rarityOdds(Summons, banner, floor),
		dragonOdds = Summon.dragonOdds(Summons, bannerId, banner, pool, data, floor),
		-- The last roll of a 10-summon when the nine before it were all low
		tenthRarityOdds = Summon.rarityOdds(Summons, banner, tenthFloor),
		tenthDragonOdds = Summon.dragonOdds(Summons, bannerId, banner, pool, data, tenthFloor),
		pityLeft = Summon.pityLeft(Summons, banner, data),
	}
end

function actions.GetState(player, data, _payload, allowed)
	local banners = {}
	for bannerId in Summons.Banners do
		local banner, pool = openBanner(bannerId)
		if banner then
			banners[bannerId] = describeBanner(bannerId, banner, pool, data)
		end
	end
	return {
		ok = true,
		earnedGems = data.earnedGems,
		boughtGems = data.boughtGems,
		summonGems = Wallet.available(data, if allowed then "earnedFirst" else "earnedOnly"),
		paidRandomAllowed = allowed,
		starDust = data.starDust,
		freeSummons = freeSummonsLeft(data),
		hatchSkips = table.clone(data.hatchSkips),
		passes = table.clone(sessionOf(player).passes), -- includes free trials
		ownedPasses = table.clone(sessionOf(player).owned),
		packsReady = deps ~= nil and deps.grantDragons ~= nil,
		banners = banners,
	}
end

function actions.Summon(player, data, payload, allowed)
	local count = payload.count
	if count ~= 1 and count ~= 10 then
		return fail("BadRequest")
	end
	local canSummon = deps and deps.canSummon
	if canSummon and canSummon(player) ~= true then
		return fail("AltarClosed")
	end
	local free = payload.free == true
	local source: Wallet.Source = if allowed then "earnedFirst" else "earnedOnly"

	local bannerId = payload.bannerId
	local banner, pool = openBanner(bannerId)
	if not banner then
		return fail("BannerClosed")
	end
	local cost = if free then 0 elseif count == 10 then Summons.COST_TEN else Summons.COST_SINGLE
	if free then
		if count ~= 1 or bannerId ~= Summons.FREE_BANNER or freeSummonsLeft(data) < 1 then
			return fail("NoFreeSummon")
		end
	elseif Wallet.available(data, source) < cost then
		return fail(if Wallet.total(data) >= cost then "EarnedGemsOnly" else "NotEnoughGems")
	end

	local grantDragons = (deps :: Deps).grantDragons :: any
	local results = Wallet.atomically(data, function()
		if free then
			if data.freeDay ~= today() then
				data.freeDay = today()
				data.freeUsed = 0
			end
			data.freeUsed += 1
		else
			assert(Wallet.trySpend(data, cost, source), "gems changed during a summon")
		end
		local rolled = Summon.roll(Summons, bannerId, banner, pool, data, count, nextInteger)
		local ids = {}
		for i, result in rolled do
			ids[i] = result.dragonId
		end
		assert(grantDragons(player, ids, "Summon") == true, "the dragons could not be given")
		return rolled
	end)
	publish(player, data)
	if cost > 0 then
		logGems(player, Enum.AnalyticsEconomyFlowType.Sink, cost, "Shop", `Summon{count}`)
	end
	return {
		ok = true,
		results = results,
		banner = describeBanner(bannerId, banner, pool, data), -- new odds and pity for the next one
		starDust = data.starDust,
	}
end

function actions.ExchangeDust(player, data, payload)
	local banner, pool = openBanner(payload.bannerId)
	if not banner then
		return fail("BannerClosed")
	end
	local dragonId = payload.dragonId
	if type(dragonId) ~= "string" or not table.find(pool[Summons.DUST_EXCHANGE_RARITY], dragonId) then
		return fail("BadRequest")
	end
	if data.starDust < Summons.DUST_EXCHANGE_COST then
		return fail("NotEnoughDust")
	end
	local grantDragons = (deps :: Deps).grantDragons :: any
	Wallet.atomically(data, function()
		data.starDust -= Summons.DUST_EXCHANGE_COST
		assert(grantDragons(player, { dragonId }, "StarDust") == true, "the dragon could not be given")
		return true
	end)
	publish(player, data)
	return { ok = true, dragonId = dragonId, starDust = data.starDust }
end

-- What skipping this egg costs, and what the player must see before paying: the odds of
-- each dragon it could hold. In restricted regions, or when the pool isn't known, the
-- reply names the dragon inside instead, because a skip of a known egg is not random.
function actions.QuoteHatchSkip(player, data, payload, allowed)
	local getEgg = deps and deps.getEgg
	local egg = if getEgg and type(payload.eggUid) == "string" then getEgg(player, payload.eggUid) else nil
	local tier = egg and HatchSkip.tierFor(Products, egg.secondsLeft)
	if not egg or not tier then
		return fail("NothingToSkip")
	end
	sessionOf(player).quotedEggs[payload.eggUid] = true
	local odds: { { dragonId: string, percent: number } }? = nil
	if allowed and egg.pool and #egg.pool > 0 then
		local list = {}
		for i, dragonId in egg.pool do
			list[i] = { dragonId = dragonId, percent = 100 / #egg.pool }
		end
		odds = list
	end
	local owned = HatchSkip.ownedTier(Products, data, egg.secondsLeft)
	return {
		ok = true,
		gems = tier.gems,
		productKey = tier.product,
		ownedSkip = if owned then owned.key else nil,
		odds = odds,
		dragonId = if odds then nil else egg.dragonId,
	}
end

-- payload.with: "Skip" (an unused skip), "Gems" or "Robux".
function actions.SkipHatch(player, data, payload)
	local eggUid = payload.eggUid
	local getEgg, skipHatch = deps and deps.getEgg, deps and deps.skipHatch
	if type(eggUid) ~= "string" or not getEgg or not skipHatch then
		return fail("BadRequest")
	end
	if not sessionOf(player).quotedEggs[eggUid] then
		return fail("QuoteFirst")
	end
	local egg = getEgg(player, eggUid)
	local tier = egg and HatchSkip.tierFor(Products, egg.secondsLeft)
	if not tier then
		return fail("NothingToSkip")
	end

	if payload.with == "Skip" then
		return if useOwnedSkip(player, data, eggUid) then { ok = true } else fail("NoSkip")
	elseif payload.with == "Gems" then
		if Wallet.total(data) < tier.gems then
			return fail("NotEnoughGems")
		end
		if not skipHatch(player, eggUid) then
			return fail("NothingToSkip")
		end
		MonetizationService.trySpendGems(player, tier.gems, "HatchSkip")
		return { ok = true }
	elseif payload.with == "Robux" then
		local product = Products.DeveloperProducts[tier.product]
		if product.id == 0 then
			return fail("NotForSale")
		end
		sessionOf(player).pendingEgg = eggUid
		MarketplaceService:PromptProductPurchase(player, product.id)
		return { ok = true }
	end
	return fail("BadRequest")
end

-- Gems and the Hatchery Pack. Single skips are bought at the egg (SkipHatch).
function actions.BuyGems(player, _data, payload)
	local product = if type(payload.key) == "string" then Products.DeveloperProducts[payload.key] else nil
	if not product or not (product.gems or product.skips) then
		return fail("BadRequest")
	end
	if product.id == 0 then
		return fail("NotForSale")
	end
	MarketplaceService:PromptProductPurchase(player, product.id)
	return { ok = true }
end

-- A season's pass is sold only while that season runs and a limited pack only until it ends;
-- other passes always are.
local function onSale(passKey: string): boolean
	local pack = Products.Packs[passKey]
	if pack then
		return packReady(passKey) and (pack.endsAt == nil or os.time() < pack.endsAt)
	end
	for seasonId, info in Season.List do
		if info.passKey == passKey then
			return Season.current(os.time()) == seasonId
		end
	end
	return true
end

function actions.BuyPass(player, _data, payload)
	local pass = if type(payload.key) == "string" then Products.Passes[payload.key] else nil
	if not pass then
		return fail("BadRequest")
	end
	if pass.id == 0 or not onSale(payload.key) then
		return fail("NotForSale")
	end
	if sessionOf(player).owned[payload.key] then
		return fail("AlreadyOwned")
	end
	MarketplaceService:PromptGamePassPurchase(player, pass.id)
	return { ok = true }
end

local function onRequest(player: Player, action: unknown, payload: unknown): Reply
	local session = sessionOf(player)
	local now = os.clock()
	if now - session.lastRequest < REQUEST_COOLDOWN then
		return fail("TooFast")
	end
	session.lastRequest = now
	local handler = if type(action) == "string" then actions[action] else nil
	if not handler or (payload ~= nil and type(payload) ~= "table") then
		return fail("BadRequest")
	end
	local allowed = paidRandomAllowed(player) -- can yield, so the save is read after it
	local data = dataOf(player)
	if not data or not player.Parent then
		return fail("NotReady")
	end
	return handler(player, data, payload or {}, allowed)
end

-- Setup ------------------------------------------------------------------------------

local function onPlayer(player: Player)
	sessionOf(player)
	for passKey in Products.Passes do
		task.spawn(refreshPass, player, passKey, false)
	end
	task.spawn(paidRandomAllowed, player)
	local data = waitForData(player)
	if data then
		publish(player, data)
	end
end

-- Without a receipt handler Roblox confirms purchases by itself and the player gets
-- nothing, so this runs at server boot, before the rest of the game is ready.
function MonetizationService.install()
	if installed then
		return
	end
	installed = true
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		for passKey, pass in Products.Passes do
			if pass.id == passId and pass.id ~= 0 then
				refreshPass(player, passKey, true)
			end
		end
	end)
	-- A cancelled prompt must not leave an egg waiting for some later skip purchase.
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, _productId, purchased)
		local player = Players:GetPlayerByUserId(userId)
		local session = player and sessions[player]
		if session and not purchased then
			session.pendingEgg = nil
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil
	end)
end

function MonetizationService.start(newDeps: Deps)
	assert(deps == nil, "MonetizationService.start was called twice")
	MonetizationService.install()
	deps = newDeps

	local remote = Instance.new("RemoteFunction")
	remote.Name = "MonetizationRequest"
	remote.OnServerInvoke = onRequest
	remote.Parent = ReplicatedStorage

	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end

return MonetizationService
