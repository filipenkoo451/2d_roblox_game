--!strict
-- Summon rolls, pity and the odds shown to players. Pure: the config, dragon pool and
-- random source are passed in, so tests can run it outside Roblox.
--
-- Every roll works the same way: roll the shown weights, then, if a guarantee is due
-- (pity or the 10-summon minimum) and the result is lower, lift it to that rarity.

local Wallet = require(script.Parent:WaitForChild("Wallet"))

export type Pool = { [string]: { string } } -- rarity -> dragon ids
export type Rng = (low: number, high: number) -> number -- whole number, both ends included
export type Result = { rarity: string, dragonId: string, lifted: boolean }

local Summon = {}

local function rankOf(config: any, rarity: string): number
	return table.find(config.RARITIES, rarity) or error("unknown rarity " .. tostring(rarity))
end

local function featuredKey(bannerId: string, banner: any, rarity: string): string
	return `{bannerId}/{rarity}/{banner.featured[rarity]}`
end

-- Returns nil when the banner can be opened, or the reason it can't. A banner whose
-- pool lacks a rarity it advertises stays closed: its shown odds would be false.
function Summon.problem(config: any, banner: any, pool: Pool): string?
	local total = 0
	for rarity, weight in banner.weights :: { [string]: number } do
		if not table.find(config.RARITIES, rarity) then
			return `unknown rarity {rarity}`
		end
		if weight < 0 or weight % 1 ~= 0 then
			return `{rarity} weight must be a whole number`
		end
		total += weight
	end
	if total ~= config.TOTAL_WEIGHT then
		return `weights add up to {total}, not {config.TOTAL_WEIGHT}`
	end
	local needed = { [config.TEN_PULL_MINIMUM] = true }
	for _, pity in config.PITY do
		needed[pity.rarity] = true
	end
	for _, rarity in config.RARITIES do
		local ids = pool[rarity]
		if ((banner.weights[rarity] or 0) > 0 or needed[rarity]) and (not ids or #ids == 0) then
			return `no {rarity} dragons in the pool`
		end
	end
	for rarity, dragonId in banner.featured or {} do
		if not pool[rarity] or not table.find(pool[rarity], dragonId) then
			return `featured {rarity} {dragonId} is not in the pool`
		end
	end
	return nil
end

function Summon.isOpen(banner: any, now: number): boolean
	return (banner.startsAt == nil or now >= banner.startsAt) and (banner.endsAt == nil or now < banner.endsAt)
end

local function counters(data: Wallet.Data, group: string): { [string]: number }
	local found = data.pity[group]
	if not found then
		found = {}
		data.pity[group] = found
	end
	return found
end

-- The highest guarantee due on the next summon, or nil.
function Summon.dueFloor(config: any, banner: any, data: Wallet.Data): string?
	local count: { [string]: number } = data.pity[banner.pityGroup] or {}
	local best: string? = nil
	for _, pity in config.PITY do
		if (count[pity.rarity] or 0) + 1 >= pity.at and (not best or rankOf(config, pity.rarity) > rankOf(config, best)) then
			best = pity.rarity
		end
	end
	return best
end

-- The guarantee on the last roll of a 10-summon if the nine before it were all low.
function Summon.tenthFloor(config: any, banner: any, data: Wallet.Data): string
	local count: { [string]: number } = data.pity[banner.pityGroup] or {}
	local best: string = config.TEN_PULL_MINIMUM
	for _, pity in config.PITY do
		-- Exactly 10 left. With fewer left, pity lands on an earlier roll of the ten.
		if (count[pity.rarity] or 0) + 10 == pity.at and rankOf(config, pity.rarity) > rankOf(config, best) then
			best = pity.rarity
		end
	end
	return best
end

-- Summons left until each guarantee, counting the guaranteed one ("Legendary in 23 or fewer").
function Summon.pityLeft(config: any, banner: any, data: Wallet.Data): { [string]: number }
	local count: { [string]: number } = data.pity[banner.pityGroup] or {}
	local left = {}
	for _, pity in config.PITY do
		left[pity.rarity] = math.max(1, pity.at - (count[pity.rarity] or 0))
	end
	return left
end

-- Chance in percent per rarity for one summon, given an active guarantee. Adds up to 100.
function Summon.rarityOdds(config: any, banner: any, floor: string?): { [string]: number }
	local odds = {}
	local lifted = 0
	local floorRank = if floor then rankOf(config, floor) else 0
	for rank, rarity in config.RARITIES do
		local weight = banner.weights[rarity] or 0
		if rank < floorRank then
			lifted += weight
			weight = 0
		elseif rank == floorRank then
			weight += lifted
		end
		odds[rarity] = weight * 100 / config.TOTAL_WEIGHT
	end
	return odds
end

-- Chance in percent for every single dragon. This is the list the Details popup shows.
function Summon.dragonOdds(
	config: any,
	bannerId: string,
	banner: any,
	pool: Pool,
	data: Wallet.Data,
	floor: string?
): { { dragonId: string, rarity: string, percent: number } }
	local list = {}
	local odds = Summon.rarityOdds(config, banner, floor)
	for _, rarity in config.RARITIES do
		local ids: { string } = pool[rarity] or {}
		local featured = banner.featured and banner.featured[rarity]
		local owed = featured and data.featuredOwed[featuredKey(bannerId, banner, rarity)]
		for _, id in ids do
			local share: number
			if not featured or #ids == 1 then
				share = 1 / #ids
			elseif id == featured then
				share = if owed then 1 else config.FEATURED_SHARE
			else
				share = if owed then 0 else (1 - config.FEATURED_SHARE) / (#ids - 1)
			end
			table.insert(list, { dragonId = id, rarity = rarity, percent = odds[rarity] * share })
		end
	end
	return list
end

local function rollRarity(config: any, banner: any, rng: Rng): string
	local roll = rng(1, config.TOTAL_WEIGHT)
	for _, rarity in config.RARITIES do
		roll -= banner.weights[rarity] or 0
		if roll <= 0 then
			return rarity
		end
	end
	error("banner weights don't cover the roll")
end

local function pickDragon(
	config: any,
	bannerId: string,
	banner: any,
	pool: Pool,
	data: Wallet.Data,
	rarity: string,
	rng: Rng
): string
	local ids = pool[rarity]
	local featured = banner.featured and banner.featured[rarity]
	if not featured or #ids == 1 then
		return ids[rng(1, #ids)]
	end
	local key = featuredKey(bannerId, banner, rarity)
	if data.featuredOwed[key] or rng(1, 1000) <= config.FEATURED_SHARE * 1000 then
		data.featuredOwed[key] = nil
		return featured
	end
	local others = {}
	for _, id in ids do
		if id ~= featured then
			table.insert(others, id)
		end
	end
	data.featuredOwed[key] = true
	return others[rng(1, #others)]
end

local function rollOne(
	config: any,
	bannerId: string,
	banner: any,
	pool: Pool,
	data: Wallet.Data,
	extraFloor: string?,
	rng: Rng
): Result
	local floor = Summon.dueFloor(config, banner, data)
	if extraFloor and (not floor or rankOf(config, extraFloor) > rankOf(config, floor)) then
		floor = extraFloor
	end

	local rarity = rollRarity(config, banner, rng)
	local lifted = false
	if floor and rankOf(config, rarity) < rankOf(config, floor) then
		rarity = floor
		lifted = true
	end

	local count = counters(data, banner.pityGroup)
	for _, pity in config.PITY do
		if rankOf(config, rarity) >= rankOf(config, pity.rarity) then
			count[pity.rarity] = 0
		else
			count[pity.rarity] = (count[pity.rarity] or 0) + 1
		end
	end

	return {
		rarity = rarity,
		dragonId = pickDragon(config, bannerId, banner, pool, data, rarity, rng),
		lifted = lifted,
	}
end

-- Rolls count summons (1 or 10) and updates pity and Star Dust. Payment is the caller's job.
function Summon.roll(
	config: any,
	bannerId: string,
	banner: any,
	pool: Pool,
	data: Wallet.Data,
	count: number,
	rng: Rng
): { Result }
	local results = {}
	local minimumRank = rankOf(config, config.TEN_PULL_MINIMUM)
	local metMinimum = false
	for i = 1, count do
		local extraFloor = if count == 10 and i == 10 and not metMinimum then config.TEN_PULL_MINIMUM else nil
		local result = rollOne(config, bannerId, banner, pool, data, extraFloor, rng)
		metMinimum = metMinimum or rankOf(config, result.rarity) >= minimumRank
		results[i] = result
	end
	data.starDust += count * config.DUST_PER_SUMMON
	return results
end

return Summon
