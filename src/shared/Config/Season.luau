--!strict
-- The winter event (Frostfest) and the Season 1 pass. Plan: docs/design/season/season.md.
--
-- One currency, Claw Canes. Every cane earned in play counts towards the season level AND
-- can be spent in the event shop. Canes that come from rewards can only be spent.
--
-- Nothing here is random except the eggs, and eggs may only be in the FREE column: a paid
-- random reward would fall under Roblox's paid random item rules. Gold can't be in the pass
-- column or the shop either: it buys pet eggs, which are random, so paid Gold would make
-- every pet egg a paid random item. The shop has fixed prices, because the pass pays canes.
-- tests/specs/season.luau checks all of this.

-- Any mix of these. goldMinutes = minutes of 1x online Gold at the player's best wave.
export type Reward = {
	canes: number?, -- to spend; never counts towards the level
	gems: number?, -- from the pass column these count as bought Gems
	goldMinutes: number?, -- free column only
	egg: string?, -- a rarity; free column only
	secretKeys: number?,
	dragon: string?, -- a dragon id
	star: string?, -- one star for this dragon id (forms[1] = the pass dragon, whatever it looks like)
}

export type ShopItem = {
	id: string,
	cost: number, -- canes
	limit: number, -- per player and season
	needs: string?, -- another shop item to buy first
	reward: Reward,
}

export type SeasonInfo = {
	name: string,
	eventName: string,
	startsAt: number, -- unix time, UTC
	endsAt: number,
	passKey: string, -- key in Products.Passes
	free: { [number]: Reward },
	pass: { [number]: Reward },
	shop: { ShopItem },
	forms: { string }, -- the pass dragon as it grows: the dragon id for each look
	growsAt: { number }, -- levels where the pass dragon gets its next look; the last one is the flavor
	flavors: { [string]: string }, -- flavor -> the dragon id the pass dragon becomes at the last level
}

local Season = {}

-- The master switch. While off, nothing is earned, shown or sold, whatever the dates say.
Season.ENABLED = true

Season.LEVELS = 30
-- Level 1 is free, so level 30 needs 29 x 100 = 2,900 canes: 25 days at 30 minutes a day. It was
-- 150 (37 days), too long for players who can only join in January. Lowering it is safe at any
-- time; raising it would take levels away from players.
Season.CANES_PER_LEVEL = 100

-- About 120 canes a day for 30 minutes of play, 160 for 1.5 hours and 260 for 4 hours.
Season.Earn = {
	killsPerCane = 100,
	quest = 20, -- each daily quest claimed
	allQuests = 40, -- all of today's quests claimed
}

-- When the season ends, each free cane left over becomes Gold. Canes from the pass become
-- bought Gems instead, at the shop's price (200 canes = 100 Gems), never Gold.
Season.LEFTOVER_GOLD_MINUTES = 0.05
Season.LEFTOVER_GEMS = 0.5

-- The pass dragon levels with half the usual Gold. The player level still caps it.
Season.PASS_DRAGON_LEVEL_COST = 0.5

-- Levels without a reward of their own.
Season.FILLER = {
	free = { goldMinutes = 5 } :: Reward,
	pass = { canes = 20 } :: Reward,
}

Season.List = {
	Season1 = {
		name = "Season 1",
		eventName = "Frostfest",
		startsAt = 1798156800, -- 2026-12-25 00:00 UTC
		endsAt = 1802649600, -- 2027-02-15 00:00 UTC, so February 14 is the last day
		passKey = "Season1",
		free = {
			[1] = { canes = 50 },
			[5] = { gems = 100 },
			[10] = { egg = "Epic" },
			[15] = { gems = 100 },
			[20] = { secretKeys = 2 },
			[25] = { gems = 100 },
			[30] = { egg = "Legendary" },
		},
		-- One star only: with three, buyers finished the game about 53% sooner instead of
		-- 35% (player-sim, 2026-12-25), past the 30 to 40% limit in the design doc.
		pass = {
			[1] = { dragon = "SugarmawBaby" },
			[5] = { gems = 200 },
			[10] = { gems = 200 },
			[15] = { canes = 300 },
			[20] = { gems = 300 },
			[25] = { canes = 300 },
			[30] = { gems = 300, star = "SugarmawBaby" },
		},
		shop = {
			{ id = "Gingerscale", cost = 800, limit = 1, reward = { dragon = "Gingerscale" } },
			{ id = "GingerscaleStar", cost = 300, limit = 5, needs = "Gingerscale", reward = { star = "Gingerscale" } },
			{ id = "Hollyhorn", cost = 2000, limit = 1, reward = { dragon = "Hollyhorn" } },
			{ id = "HollyhornStar", cost = 800, limit = 3, needs = "Hollyhorn", reward = { star = "Hollyhorn" } },
			{ id = "Gems", cost = 200, limit = 5, reward = { gems = 100 } },
		},
		forms = { "SugarmawBaby", "SugarmawYoung", "Sugarmaw" },
		growsAt = { 10, 20, 30 },
		flavors = { Mint = "SugarmawMint", Cinnamon = "SugarmawCinnamon", Licorice = "SugarmawLicorice" },
	},
} :: { [string]: SeasonInfo }

-- What a dragon's levels cost compared to the usual Gold: half for a pass dragon in any of
-- its forms, for good, so it stays true after the season.
function Season.levelCostFactor(dragonId: string): number
	for _, info in Season.List do
		if table.find(info.forms, dragonId) then
			return Season.PASS_DRAGON_LEVEL_COST
		end
		for _, form in info.flavors do
			if dragonId == form then
				return Season.PASS_DRAGON_LEVEL_COST
			end
		end
	end
	return 1
end

-- The running season's id, or nil.
function Season.current(now: number): string?
	if not Season.ENABLED then
		return nil
	end
	for id, info in Season.List do
		if now >= info.startsAt and now < info.endsAt then
			return id
		end
	end
	return nil
end

function Season.levelFor(earned: number): number
	return math.clamp(earned // Season.CANES_PER_LEVEL + 1, 1, Season.LEVELS)
end

-- 1 = the first look; one more for every level in growsAt that is reached.
function Season.lookFor(info: SeasonInfo, level: number): number
	local look = 1
	for _, at in info.growsAt do
		if level >= at then
			look += 1
		end
	end
	return look
end

-- The dragon id the pass dragon should have at this level.
function Season.formFor(info: SeasonInfo, level: number, flavor: string?): string
	return info.flavors[flavor or ""] or info.forms[math.min(Season.lookFor(info, level), #info.forms)]
end

-- track: "free" or "pass".
function Season.reward(info: SeasonInfo, track: string, level: number): Reward
	local list = if track == "pass" then info.pass else info.free
	return list[level] or (if track == "pass" then Season.FILLER.pass else Season.FILLER.free)
end

-- The most copies of a dragon one player can get from the season that runs now: the dragon
-- itself and its stars, from both reward columns and the shop. 0 without a season.
function Season.copiesOf(dragonId: string, now: number): number
	local info = Season.List[Season.current(now) or ""]
	if not info then
		return 0
	end
	-- Rewards name the pass dragon by its first form, whatever it looks like by then.
	local id = dragonId
	if table.find(info.forms, dragonId) then
		id = info.forms[1]
	end
	for _, form in info.flavors do
		if form == dragonId then
			id = info.forms[1]
		end
	end
	local total = 0
	local function add(reward: Reward, times: number)
		total += (if reward.dragon == id then times else 0) + (if reward.star == id then times else 0)
	end
	for level = 1, Season.LEVELS do
		add(Season.reward(info, "free", level), 1)
		add(Season.reward(info, "pass", level), 1)
	end
	for _, item in info.shop do
		add(item.reward, item.limit)
	end
	return total
end

return Season
