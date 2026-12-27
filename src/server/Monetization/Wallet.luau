--!strict
-- The monetization part of a player's save, and the Gem wallet. Pure: no Roblox
-- services, no yielding. Earned and bought Gems are counted apart, because players in
-- some regions may not use bought Gems on random items.

export type Data = {
	version: number,
	earnedGems: number,
	boughtGems: number,
	starDust: number,
	pity: { [string]: { [string]: number } }, -- pity group -> rarity -> summons since last hit
	featuredOwed: { [string]: boolean }, -- "banner/rarity" -> next one of that rarity is the featured dragon
	hatchSkips: { [string]: number }, -- tier key -> unused skips
	receipts: { string }, -- recent PurchaseIds, oldest first
	claimed: { [string]: boolean }, -- one-time grants such as the Starter Pack
	freeDay: number, -- UTC day number of the last free summon
	freeUsed: number,
}

export type Source = "earnedFirst" | "boughtFirst" | "earnedOnly"

local Wallet = {}

Wallet.VERSION = 1

-- Returns data.monetization, creating it or filling in missing fields.
function Wallet.of(save: { [string]: any }): Data
	local data = save.monetization
	if type(data) ~= "table" then
		data = {}
		save.monetization = data
	end
	data.version = data.version or Wallet.VERSION
	data.earnedGems = data.earnedGems or 0
	data.boughtGems = data.boughtGems or 0
	data.starDust = data.starDust or 0
	data.pity = data.pity or {}
	data.featuredOwed = data.featuredOwed or {}
	data.hatchSkips = data.hatchSkips or {}
	data.receipts = data.receipts or {}
	data.claimed = data.claimed or {}
	data.freeDay = data.freeDay or 0
	data.freeUsed = data.freeUsed or 0
	return data :: Data
end

-- A positive whole number that is safe to add (rejects NaN, infinity and fractions).
function Wallet.isAmount(value: unknown): boolean
	return type(value) == "number" and value >= 1 and value <= 1e9 and value % 1 == 0
end

function Wallet.total(data: Data): number
	return data.earnedGems + data.boughtGems
end

function Wallet.available(data: Data, source: Source): number
	return if source == "earnedOnly" then data.earnedGems else Wallet.total(data)
end

function Wallet.addEarned(data: Data, amount: number)
	assert(Wallet.isAmount(amount), "bad gem amount")
	data.earnedGems += amount
end

function Wallet.addBought(data: Data, amount: number)
	assert(Wallet.isAmount(amount), "bad gem amount")
	data.boughtGems += amount
end

function Wallet.addSkips(data: Data, skips: { [string]: number })
	for tier, count in skips do
		data.hatchSkips[tier] = (data.hatchSkips[tier] or 0) + count
	end
end

function Wallet.totalSkips(data: Data): number
	local total = 0
	for _, count in data.hatchSkips do
		total += count
	end
	return total
end

-- Takes the whole amount or nothing.
function Wallet.trySpend(data: Data, amount: number, source: Source): boolean
	if not Wallet.isAmount(amount) or Wallet.available(data, source) < amount then
		return false
	end
	if source == "boughtFirst" then
		local bought = math.min(data.boughtGems, amount)
		data.boughtGems -= bought
		data.earnedGems -= amount - bought
	else
		local earned = math.min(data.earnedGems, amount)
		data.earnedGems -= earned
		data.boughtGems -= amount - earned
	end
	return true
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

-- Runs a change that never yields. If it errors, the wallet goes back to how it was and
-- the error is passed on, so nobody pays for something they didn't get.
function Wallet.atomically<T>(data: Data, change: () -> T): T
	local before = deepCopy(data)
	local ok, result = pcall(change)
	if not ok then
		table.clear(data :: any)
		for key, value in before do
			(data :: any)[key] = value
		end
		error(result, 0)
	end
	return result
end

return Wallet
