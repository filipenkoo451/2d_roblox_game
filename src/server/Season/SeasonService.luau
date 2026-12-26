--!strict
-- Claw Canes, season levels, the pass rewards and the event shop (Config/Season).
-- Main calls start(deps). Nothing here yields, so a double tap can't pay twice.
--
-- Save: data.seasons[id] = {
--   earned (canes from play, sets the level), canes (to spend), passCanes (how many of those
--   came from the pass), kills (towards the next cane),
--   claimed = { free = { [level] = true }, pass = { ... } } (levels as strings),
--   bought = { [shop item] = count }, flavor, settled (the season is over and paid out) }

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Season = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Season"))

-- The give functions do all of their work and return true, or change nothing and return
-- false. None of them may yield.
export type Deps = {
	getData: (Player) -> any, -- the live save, nil until loaded
	now: () -> number,
	-- true or false once Roblox has answered, nil while unknown. Real purchases only.
	ownsPass: (Player, string) -> boolean?,
	giveGems: (Player, number, bought: boolean, source: string) -> boolean,
	giveGoldMinutes: (Player, number) -> boolean,
	giveEgg: (Player, string, string) -> boolean,
	hasEggRoom: (Player, string) -> boolean, -- room for an egg of this rarity, made if a lower spare egg can go
	giveSecretKeys: (Player, number) -> boolean,
	giveDragon: (Player, string, string) -> boolean, -- a dragon the player doesn't own yet
	giveStar: (Player, string) -> boolean, -- false if they don't own it
	-- Turns an owned dragon into another id, keeping its level, stars and gear.
	hasDragon: (Player, string) -> boolean,
	changeDragon: (Player, string, string) -> boolean,
	push: (Player) -> (),
}

local TRACKS = { "free", "pass" }

local SeasonService = {}

local deps: Deps? = nil

function SeasonService.start(d: Deps)
	deps = d
end

local function count(value: any): number
	return if type(value) == "number" and value == value and value > 0 then value else 0
end

-- The player's record for one season, created or repaired as needed.
local function recordOf(data: any, id: string): any
	if type(data.seasons) ~= "table" then
		data.seasons = {}
	end
	local r = data.seasons[id]
	if type(r) ~= "table" then
		r = {}
		data.seasons[id] = r
	end
	r.earned, r.canes, r.kills = count(r.earned), count(r.canes), count(r.kills)
	r.passCanes = math.min(count(r.passCanes), r.canes)
	r.claimed = if type(r.claimed) == "table" then r.claimed else {}
	for _, track in TRACKS do
		r.claimed[track] = if type(r.claimed[track]) == "table" then r.claimed[track] else {}
	end
	r.bought = if type(r.bought) == "table" then r.bought else {}
	return r
end

local function running(player: Player): (Deps?, string?, any)
	local d = deps
	local id = d and Season.current(d.now())
	local data = d and d.getData(player)
	if not d or not id or not data then
		return nil, nil, nil
	end
	return d, id, recordOf(data, id)
end

-- Gives the pass dragon the look for its level (or its flavor). Returns its id, or nil if
-- the player doesn't have it yet. Safe to call often.
local function grow(d: Deps, player: Player, info: Season.SeasonInfo, r: any): string?
	local target = Season.formFor(info, Season.levelFor(r.earned), r.flavor)
	if d.hasDragon(player, target) then
		return target
	end
	local others = table.clone(info.forms)
	for _, id in info.flavors do
		table.insert(others, id)
	end
	for _, id in others do
		if d.changeDragon(player, id, target) then
			return target
		end
	end
	return nil
end

-- Pays one reward. Only an egg, a dragon or a star can be refused, and no reward mixes
-- those with an earlier payment, so false means nothing was given.
local function pay(d: Deps, player: Player, info: Season.SeasonInfo, r: any, reward: Season.Reward, bought: boolean, source: string): boolean
	if reward.egg and not (d.hasEggRoom(player, reward.egg) and d.giveEgg(player, reward.egg, source)) then
		return false
	end
	if reward.dragon then
		if not d.giveDragon(player, reward.dragon, source) then
			return false
		end
		if reward.dragon == info.forms[1] then
			grow(d, player, info, r) -- a pass bought late starts at the right look
		end
	end
	if reward.star then
		local id = if reward.star == info.forms[1] then grow(d, player, info, r) else reward.star
		if not id or not d.giveStar(player, id) then
			return false
		end
	end
	if reward.gems then
		d.giveGems(player, reward.gems, bought, source)
	end
	if reward.goldMinutes then
		d.giveGoldMinutes(player, reward.goldMinutes)
	end
	if reward.secretKeys then
		d.giveSecretKeys(player, reward.secretKeys)
	end
	if reward.canes then
		r.canes += reward.canes
		if bought then
			r.passCanes += reward.canes
		end
	end
	return true
end

-- Earning ----------------------------------------------------------------------------

local function earn(d: Deps, player: Player, id: string, r: any, amount: number)
	local before = Season.levelFor(r.earned)
	r.earned += amount
	r.canes += amount
	-- Single canes from kills go out with the next push; a new level shows right away.
	if Season.levelFor(r.earned) > before then
		grow(d, player, Season.List[id], r)
		d.push(player)
	end
end

function SeasonService.killed(player: Player)
	local d, id, r = running(player)
	if not d or not id then
		return
	end
	r.kills += 1
	if r.kills >= Season.Earn.killsPerCane then
		r.kills = 0
		earn(d, player, id, r, 1)
	end
end

-- Call once when a daily quest, or all of today's quests, is claimed.
function SeasonService.questClaimed(player: Player, allDone: boolean)
	local d, id, r = running(player)
	if d and id then
		earn(d, player, id, r, if allDone then Season.Earn.allQuests else Season.Earn.quest)
	end
end

-- Claiming ---------------------------------------------------------------------------

local function claimLevel(d: Deps, player: Player, id: string, r: any, track: string, level: number): boolean
	local info = Season.List[id]
	if not pay(d, player, info, r, Season.reward(info, track, level), track == "pass", id .. "_" .. track) then
		return false
	end
	r.claimed[track][tostring(level)] = true
	return true
end

function SeasonService.claim(player: Player, track: any, level: any): (boolean, string?)
	local d, id, r = running(player)
	if not d or not id then
		return false, "NoSeason"
	end
	if (track ~= "free" and track ~= "pass") or type(level) ~= "number" or level % 1 ~= 0 or level < 1 or level > Season.LEVELS then
		return false, "BadRequest"
	end
	if track == "pass" then
		local owned = d.ownsPass(player, Season.List[id].passKey)
		if owned ~= true then
			return false, if owned == nil then "Loading" else "NeedsPass"
		end
	end
	if level > Season.levelFor(r.earned) then
		return false, "NotReached"
	end
	if r.claimed[track][tostring(level)] then
		return false, "AlreadyClaimed"
	end
	if not claimLevel(d, player, id, r, track, level) then
		local reward = Season.reward(Season.List[id], track, level)
		return false, if reward.egg then "EggsFull" elseif reward.star then "ClaimDragonFirst" else "CantGive"
	end
	d.push(player)
	return true, nil
end

-- Every reward that is ready, in one go and with one push. Returns how many were given, and
-- "EggsFull" if some eggs still wait for room.
function SeasonService.claimAll(player: Player): (number, string?)
	local d, id, r = running(player)
	if not d or not id then
		return 0, "NoSeason"
	end
	local info = Season.List[id]
	local given, waiting = 0, nil :: string?
	for _, track in TRACKS do
		if track == "pass" and d.ownsPass(player, info.passKey) ~= true then
			continue
		end
		for level = 1, Season.levelFor(r.earned) do
			if r.claimed[track][tostring(level)] then
				continue
			end
			if claimLevel(d, player, id, r, track, level) then
				given += 1
			elseif Season.reward(info, track, level).egg then
				waiting = "EggsFull"
			end
		end
	end
	if given > 0 then
		d.push(player)
	end
	return given, waiting
end

-- The last level's choice. It can be changed until the season ends.
function SeasonService.chooseFlavor(player: Player, flavor: any): (boolean, string?)
	local d, id, r = running(player)
	if not d or not id then
		return false, "NoSeason"
	end
	local info = Season.List[id]
	if type(flavor) ~= "string" or not info.flavors[flavor] then
		return false, "BadRequest"
	end
	if d.ownsPass(player, info.passKey) ~= true then
		return false, "NeedsPass"
	end
	if Season.levelFor(r.earned) < Season.LEVELS then
		return false, "NotReached"
	end
	if r.flavor == flavor then
		return false, "AlreadyChosen"
	end
	local before = r.flavor
	r.flavor = flavor
	if not grow(d, player, info, r) then
		r.flavor = before
		return false, "ClaimDragonFirst"
	end
	d.push(player)
	return true, nil
end

function SeasonService.buy(player: Player, itemId: any): (boolean, string?)
	local d, id, r = running(player)
	if not d or not id then
		return false, "NoSeason"
	end
	local info = Season.List[id]
	for _, item in info.shop do
		if item.id == itemId then
			local had = count(r.bought[item.id])
			if had >= item.limit then
				return false, "SoldOut"
			end
			if item.needs and count(r.bought[item.needs]) == 0 then
				return false, "NeedsDragon"
			end
			if r.canes < item.cost then
				return false, "NotEnoughCanes"
			end
			-- Canes can come from the pass, so these Gems count as bought ones.
			if not pay(d, player, info, r, item.reward, true, id .. "_shop") then
				return false, "CantGive"
			end
			-- Free canes go first. So a pass owner never keeps more free canes, and with them
			-- more Gold at the end, than the same player would have without the pass.
			local free = r.canes - r.passCanes
			r.canes -= item.cost
			r.passCanes -= math.max(0, item.cost - free)
			r.bought[item.id] = had + 1
			d.push(player)
			return true, nil
		end
	end
	return false, "BadRequest"
end

-- After the season -------------------------------------------------------------------

-- Hands out everything that was reached but not claimed, then turns leftover canes into
-- Gold (free ones) or Gems (from the pass). Safe to call often (on join and every minute): it does nothing until a season is
-- over, waits while Roblox hasn't said who owns the pass, and keeps trying while the egg
-- bag is full. Someone who bought the pass but never played still gets the dragon.
function SeasonService.settle(player: Player)
	local d = deps
	local data = d and d.getData(player)
	if not d or not data or not Season.ENABLED then
		return
	end
	for id, info in Season.List do
		if d.now() < info.endsAt then
			continue
		end
		local existing = type(data.seasons) == "table" and data.seasons[id]
		local owned = d.ownsPass(player, info.passKey)
		-- `settled` covers the free column, `passSettled` the pass column, which can also
		-- be bought (or confirmed by Roblox) later.
		if existing and existing.settled and (existing.passSettled or owned ~= true) then
			continue
		end
		if owned == nil or (not existing and not owned) then
			continue
		end
		local r = recordOf(data, id)
		local complete, changed = true, false
		for _, track in TRACKS do
			if track == "pass" and not owned then
				continue
			end
			for level = 1, Season.levelFor(r.earned) do
				if not r.claimed[track][tostring(level)] then
					if claimLevel(d, player, id, r, track, level) then
						changed = true
					else
						complete = false
					end
				end
			end
		end
		if r.canes > 0 and complete then
			local free = r.canes - r.passCanes
			if free > 0 then
				d.giveGoldMinutes(player, free * Season.LEFTOVER_GOLD_MINUTES)
			end
			if r.passCanes > 0 then
				d.giveGems(player, math.ceil(r.passCanes * Season.LEFTOVER_GEMS), true, id .. "_leftover")
			end
			r.canes, r.passCanes = 0, 0
			changed = true
		end
		if complete then
			r.settled = true
			r.passSettled = owned or nil
		end
		if changed then
			d.push(player)
		end
	end
end

-- What the client may see; nil while no season runs. The rewards and prices themselves
-- are in Config/Season, which the client reads too.
function SeasonService.snapshot(player: Player, _data: any): any
	local d, id, r = running(player)
	if not d or not id then
		return nil
	end
	local info = Season.List[id]
	local level = Season.levelFor(r.earned)
	return {
		id = id,
		endsAt = info.endsAt,
		canes = r.canes,
		level = level,
		progress = if level >= Season.LEVELS then Season.CANES_PER_LEVEL else r.earned % Season.CANES_PER_LEVEL,
		perLevel = Season.CANES_PER_LEVEL,
		ownsPass = d.ownsPass(player, info.passKey) == true,
		claimed = { free = table.clone(r.claimed.free), pass = table.clone(r.claimed.pass) },
		bought = table.clone(r.bought),
		look = Season.lookFor(info, level), -- 1 baby, 2 young, 3 adult, 4 final
		flavor = r.flavor,
	}
end

return SeasonService
