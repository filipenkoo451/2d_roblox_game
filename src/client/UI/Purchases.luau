--!strict
-- Connects the shop, the Summon Altar and egg skips to the server's MonetizationRequest.
-- What each answer holds: docs/design/monetization/integration.md. Nothing is decided here;
-- the server checks every request, and the odds shown are the ones it sends.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Dragons = require(Config:WaitForChild("Dragons"))
local Products = require(Config:WaitForChild("Products"))
local Season = require(Config:WaitForChild("Season"))
local Summons = require(Config:WaitForChild("Summons"))
local App = require(script.Parent:WaitForChild("App"))
local Reveal = require(script.Parent:WaitForChild("Reveal"))
local Store = require(script.Parent:WaitForChild("Store"))
local Types = require(script.Parent:WaitForChild("Types"))
local SoundPlayer = require(script.Parent.Parent:WaitForChild("SoundPlayer"))

local REQUEST_GAP = 0.25 -- the server refuses requests less than 0.2 s apart
local REFRESH_EVERY = 60 -- catches a new day's free summon and altars opening or closing
local MAX_STARS = 5 -- as in the server's Roster; every copy also counts for merging
local BANNER = Summons.FREE_BANNER

local ERRORS = {
	NotReady = "Still loading, try again",
	BannerClosed = "The altar is closed right now",
	AltarClosed = "The altar opens after the wave 10 boss",
	NoFreeSummon = "No free summon left today",
	EarnedGemsOnly = "Only earned Gems work here",
	NotEnoughGems = "Not enough Gems",
	NotEnoughDust = "Not enough Star Dust",
	NothingToSkip = "This egg is already done",
	NoSkip = "You have no skip for this egg",
	NotForSale = "Not for sale yet",
	AlreadyOwned = "You already own this",
} :: { [string]: string }

local ICONS = {
	HatcheryPack = "egg_nest",
	VIP = "crown",
	ExtraNest = "nest",
	AutoHatch = "egg_nest",
	Speed3x = "storm",
} :: { [string]: string }

-- Season passes are sold on the season screen, which shows everything they give.
local SEASON_PASS: { [string]: boolean } = {}
for _, season in Season.List do
	SEASON_PASS[season.passKey] = true
end

type Reply = { [string]: any } -- always has ok, and error when refused

local Purchases = {}

local function dragonInfo(id: string): any
	return (Dragons.List :: any)[id] or { displayName = id, element = "", rarity = "Common" }
end

type Owned = { [string]: { stars: number, copies: number, tier: number? } } -- by dragon id

-- `owned` is updated, so ten copies in a row count up.
local function prize(id: string, owned: Owned): Reveal.Prize
	local info = dragonInfo(id)
	local before = owned[id]
	local now = if before then { stars = math.min(MAX_STARS, before.stars + 1), copies = before.copies + 1, tier = before.tier } else { stars = 0, copies = 1, tier = 0 }
	owned[id] = now
	return {
		name = info.displayName,
		art = id,
		rarity = info.rarity,
		element = info.element,
		isNew = before == nil,
		stars = if before and before.stars < MAX_STARS then now.stars else nil,
		copies = now.copies,
		tier = now.tier,
	}
end

local function dragonOdds(list: { any }, tenthList: { any }?): { Types.DragonOdds }
	local tenth: { [string]: number } = {}
	for _, entry in (tenthList or {}) :: { any } do
		tenth[entry.dragonId] = entry.percent / 100
	end
	local result: { Types.DragonOdds } = {}
	for _, entry in list do
		local info = dragonInfo(entry.dragonId)
		local item: Types.DragonOdds = {
			id = entry.dragonId,
			name = info.displayName,
			art = entry.dragonId,
			element = info.element,
			rarity = entry.rarity or info.rarity,
			chance = entry.percent / 100,
			tenth = tenth[entry.dragonId],
		}
		table.insert(result, item)
	end
	return result
end

local function rarityOdds(percents: { [string]: number }): Types.Odds
	local result: Types.Odds = {}
	for i, rarity in Summons.RARITIES do
		result[i] = { rarity = rarity, chance = (percents[rarity] or 0) / 100 }
	end
	return result
end

local function withCommas(n: number): string
	local text = string.gsub(string.reverse(tostring(n)), "(%d%d%d)", "%1,")
	return (string.gsub(string.reverse(text), "^,", ""))
end

local TIER_NAMES = { Up30m = "30 min", Up2h = "2 h", Up6h = "6 h", Up12h = "12 h" } :: { [string]: string }

-- "3 Instant Hatches (up to 2 h), 2 (up to 6 h)", shortest first.
local function skipText(skips: { [string]: number }): string
	local parts = {}
	for _, tier in Products.HatchTiers do
		local count = skips[tier.key]
		if count then
			table.insert(parts, count .. (if #parts > 0 then "" elseif count == 1 then " Instant Hatch" else " Instant Hatches") .. ` (up to {TIER_NAMES[tier.key]})`)
		end
	end
	return table.concat(parts, ", ")
end

local function packText(pack: Products.Pack): string
	local gift = dragonInfo(pack.dragonId)
	local gems = withCommas(pack.gems) .. " Gems"
	return `{gift.displayName}, {gift.rarity} dragon, ` .. (if pack.skips then `{gems} and {skipText(pack.skips)}.` else `and {gems}. One per player.`)
end

function Purchases.start(store: Store.Store, actions: Types.Actions, app: App.App)
	local remote: RemoteFunction
	local nextRequest = 0

	-- Yields. Requests queue up so quick taps never hit the server's rate limit.
	local function ask(action: string, payload: { [string]: any }?): Reply
		for attempt = 1, 3 do
			local at = math.max(os.clock(), nextRequest)
			nextRequest = at + REQUEST_GAP
			task.wait(at - os.clock())
			local ok, reply = pcall(function()
				return remote:InvokeServer(action, payload)
			end)
			if not ok or type(reply) ~= "table" then
				return { ok = false, error = "NoAnswer" }
			elseif reply.error ~= "TooFast" or attempt == 3 then
				return reply
			end
		end
		error("unreachable")
	end

	-- Live Robux prices. nil while an id is a placeholder or Roblox didn't answer.
	local prices: { [number]: number } = {}
	local function priceOf(id: number, kind: Enum.InfoType): number?
		if id == 0 then
			return nil
		end
		if not prices[id] then
			local ok, info = pcall(function()
				return (MarketplaceService :: any):GetProductInfoAsync(id, kind)
			end)
			if ok and type(info) == "table" and type((info :: any).PriceInRobux) == "number" then
				prices[id] = (info :: any).PriceInRobux
			end
		end
		return prices[id]
	end

	-- What the Gems and skips of a pack cost on their own at today's prices. Gems count at the
	-- rate of the biggest Gem product that isn't bigger than the pack. nil if a price is missing.
	local function savingOf(gems: number, skips: { [string]: number }?, price: number): number?
		local value = 0
		if gems > 0 then
			local best: Products.Product? = nil
			local most = 0
			for _, product in Products.DeveloperProducts do
				local amount = product.gems
				if amount and amount <= gems and amount > most then
					best, most = product, amount
				end
			end
			local cost = if best then priceOf(best.id, Enum.InfoType.Product) else nil
			if not cost then
				return nil
			end
			value += gems * cost / most
		end
		for _, tier in Products.HatchTiers do
			local count = if skips then skips[tier.key] else nil
			if count then
				local cost = priceOf(Products.DeveloperProducts[tier.product].id, Enum.InfoType.Product)
				if not cost then
					return nil
				end
				value += count * cost
			end
		end
		local percent = math.floor((1 - price / value) * 100)
		return if percent >= 5 then percent else nil
	end

	local function shopFrom(reply: Reply): { Types.Product }
		local list: { Types.Product } = {}
		for key, product in Products.DeveloperProducts do
			local gems = product.gems
			local price = if gems then priceOf(product.id, Enum.InfoType.Product) else nil
			if gems and price then
				table.insert(list, {
					key = key,
					section = "Gems",
					name = product.name,
					text = withCommas(gems) .. " Gems" .. (if reply.paidRandomAllowed then "" else ". These Gems can't be used for summons."),
					icon = if gems < 2000 then "gem" else "chest",
					price = price,
				})
			end
		end
		for key, product in Products.DeveloperProducts do
			local skips = product.skips
			local price = if skips then priceOf(product.id, Enum.InfoType.Product) else nil
			if skips and price then
				local have = 0
				for _, count in reply.hatchSkips do
					have += count
				end
				table.insert(list, {
					key = key,
					section = "Packs",
					name = product.name,
					text = skipText(skips) .. "." .. (if have > 0 then ` You have {have}.` else ""),
					icon = ICONS[key] or "chest",
					price = price,
					saving = savingOf(0, skips, price),
				})
			end
		end
		for key, pass in Products.Passes do
			local pack = Products.Packs[key]
			local price = if pack and not reply.packsReady then nil else priceOf(pass.id, Enum.InfoType.GamePass)
			if price then
				table.insert(list, {
					key = key,
					section = if pack then "Packs" elseif SEASON_PASS[key] then "Season" else "Passes",
					name = pass.name,
					text = if pack then packText(pack) else pass.description,
					icon = ICONS[key] or "chest",
					art = if pack then pack.dragonId else nil,
					price = price,
					owned = reply.ownedPasses[key] == true,
					tag = if pack then "ONE TIME" else nil,
					endsAt = if pack then pack.endsAt else nil,
					saving = if pack then savingOf(pack.gems, pack.skips, price) else nil,
				})
			end
		end
		table.sort(list, function(a: Types.Product, b: Types.Product)
			if (a.endsAt ~= nil) ~= (b.endsAt ~= nil) then
				return a.endsAt ~= nil -- limited packs first
			end
			if (a.owned == true) ~= (b.owned == true) then
				return b.owned == true -- what the player has goes last
			end
			return if a.price == b.price then a.key < b.key else a.price < b.price
		end)
		return list
	end

	local function setSummon(banner: any?, free: number, balance: number?)
		if not banner then
			local closed = table.clone(store.state.summon)
			closed.open = false
			store:patch({ summon = closed })
			return
		end
		store:patch({
			summon = {
				open = true,
				banner = banner.name,
				costOne = Summons.COST_SINGLE,
				costTen = Summons.COST_TEN,
				tenGuarantee = Summons.TEN_PULL_MINIMUM,
				odds = rarityOdds(banner.rarityOdds),
				tenthOdds = rarityOdds(banner.tenthRarityOdds),
				dragonOdds = dragonOdds(banner.dragonOdds, banner.tenthDragonOdds),
				free = free,
				balance = balance,
				legendaryIn = banner.pityLeft.Legendary,
				mythicIn = banner.pityLeft.Mythic,
				dustNeeded = Summons.DUST_EXCHANGE_COST,
			},
		})
	end

	-- Refreshes run one at a time; one asked for meanwhile runs right after.
	local refreshing, again = false, false
	local function refresh(): boolean
		if refreshing then
			again = true
			return true
		end
		refreshing = true
		local reply: Reply
		repeat
			again = false
			reply = ask("GetState")
			if reply.ok then
				setSummon(reply.banners[BANNER], reply.freeSummons, if reply.paidRandomAllowed then nil else reply.summonGems)
				store:patch({ shop = shopFrom(reply) })
			end
		until not again
		refreshing = false
		return reply.ok
	end

	-- Runs one paid request at a time, so a double tap can't pay twice.
	local busy = false
	local function pay(action: string, payload: { [string]: any }, done: ((Reply) -> ())?)
		if busy then
			return
		end
		busy = true
		local reply = ask(action, payload)
		busy = false
		if not reply.ok then
			SoundPlayer.play("Deny")
			app.toast(ERRORS[reply.error or ""] or "That didn't work, try again")
			refresh()
		elseif done then
			done(reply)
		end
	end

	-- Taken before the request: the server's new dragon list can arrive before its answer.
	local function ownedNow(): Owned
		local owned: Owned = {}
		for _, dragon in store.state.dragons do
			owned[dragon.art] = { stars = dragon.stars, copies = dragon.copies or 1 + dragon.stars, tier = dragon.tier }
		end
		return owned
	end

	local function connectActions()
		actions.summon = function(count: number, free: boolean)
			local owned = ownedNow()
			pay("Summon", { bannerId = BANNER, count = count, free = free }, function(reply)
				local summon = store.state.summon
				local left = if free then summon.free - 1 else summon.free
				setSummon(reply.banner, left, summon.balance) -- new odds and pity for the next one
				local prizes = {}
				for i, result in reply.results do
					prizes[i] = prize(result.dragonId, owned)
				end
				app.showSummon(prizes)
				refresh()
			end)
		end
		actions.exchangeDust = function(dragonId: string)
			local owned = ownedNow()
			pay("ExchangeDust", { bannerId = BANNER, dragonId = dragonId }, function(reply)
				app.showSummon({ prize(reply.dragonId, owned) })
			end)
		end
		actions.quoteSkip = function(nest: number, show: (Types.SkipQuote) -> ())
			local view = store.state.nests[nest]
			local egg = view and view.egg
			if not egg then
				return
			end
			pay("QuoteHatchSkip", { eggUid = egg.uid }, function(reply)
				show({
					gems = reply.gems,
					robux = priceOf(Products.DeveloperProducts[reply.productKey].id, Enum.InfoType.Product),
					ownsSkip = reply.ownedSkip ~= nil,
					odds = dragonOdds(reply.odds or { { dragonId = reply.dragonId, percent = 100 } }),
				})
			end)
		end
		actions.skipNest = function(nest: number, with: string)
			local view = store.state.nests[nest]
			local egg = view and view.egg
			if egg then
				pay("SkipHatch", { eggUid = egg.uid, with = with })
			end
		end
		actions.buyProduct = function(key: string)
			pay(if Products.Passes[key] then "BuyPass" else "BuyGems", { key = key })
		end
	end

	task.spawn(function()
		-- Exists once the server's save system is up; until then the altar and shop stay closed.
		remote = ReplicatedStorage:WaitForChild("MonetizationRequest", math.huge) :: RemoteFunction
		connectActions()

		local player = Players.LocalPlayer
		local names = { "Gems", "StarDust", "HatchSkips" }
		for key in Products.Passes do
			table.insert(names, "Pass_" .. key)
		end
		for _, name in names do
			player:GetAttributeChangedSignal(name):Connect(function()
				refresh()
			end)
		end
		while true do
			local ok = refresh()
			task.wait(if ok then REFRESH_EVERY else 2)
		end
	end)
end

return Purchases
