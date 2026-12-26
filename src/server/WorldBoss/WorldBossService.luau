--!strict
-- The server world boss (numbers and clock in Shared/Config/WorldBoss). CombatService
-- runs the fight itself (special kind "worldBoss"); this module decides who may fight,
-- ranks the damage, pays the reward once per visit and keeps this server's live board.
--
-- Client contract: docs/production/handoffs/logic.md ("Server world boss").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local WorldBoss = require(ConfigFolder:WaitForChild("WorldBoss"))
local Bosses = require(ConfigFolder:WaitForChild("Bosses"))

local Server = script.Parent.Parent
local DataService = require(Server:WaitForChild("Data"):WaitForChild("DataService"))
local Roster = require(Server:WaitForChild("Dragons"):WaitForChild("Roster"))
local GearService = require(Server:WaitForChild("Gear"):WaitForChild("GearService"))

local WorldBossService = {}

local deps = {
	now = function(): number
		return os.time()
	end,
	giveGems = function(_player: Player, _amount: number, _source: string): boolean
		return false
	end,
}

-- Main wires this to monetization's earned Gems.
function WorldBossService.setGemGiver(fn: (Player, number, string) -> boolean)
	deps.giveGems = fn
end

-- This server's live board for the current visit: [userId] = { name, damage, rank }.
local boardWindow = -1
local board: { [number]: { name: string, damage: number, rank: string? } } = {}

local function current(now: number)
	local id, startsAt, endsAt, here, nextAt = WorldBoss.window(now)
	return {
		id = id,
		startsAt = startsAt,
		endsAt = endsAt,
		here = here,
		nextAt = nextAt,
		-- While here: this visit's boss. Between visits: the one that comes next (BUG-065:
		-- it used to name the boss that had just left).
		bossId = WorldBoss.bossFor(if here then id else id + 1, Bosses.RushOrder),
	}
end

local function topBoard(): { { name: string, damage: number, rank: string? } }
	local list = {}
	for _, entry in board do
		table.insert(list, entry)
	end
	table.sort(list, function(a, b)
		return a.damage > b.damage
	end)
	while #list > WorldBoss.BOARD_SIZE do
		table.remove(list)
	end
	return list
end

-- Full rewards left today (UTC): the first FULL_REWARDS_PER_DAY fights pay the rank's
-- reward, later ones WorldBoss.LATE_REWARD.
local function today(): string
	return os.date("!%Y-%m-%d", deps.now()) :: string
end
local function rewardsLeft(data): number
	local used = if data.counters.wbDay == today() then (data.counters.wbFull or 0) else 0
	return math.max(0, WorldBoss.FULL_REWARDS_PER_DAY - used)
end

-- For the State push: everything the HUD timer and the world boss button need.
function WorldBossService.snapshot(data): any
	local now = deps.now()
	local visit = current(now)
	local counters = data.counters
	local fought = counters.wbWindow == visit.id
	return {
		here = visit.here, -- the boss is here now
		startsAt = visit.startsAt,
		endsAt = visit.endsAt, -- when this visit ends ("42:31 left")
		nextAt = visit.nextAt, -- when the next visit starts
		bossId = visit.bossId,
		canFight = visit.here and not fought,
		fought = fought, -- this visit's fight is used up
		lastRank = if fought then counters.wbRank else nil,
		lastDamage = if fought then counters.wbDamage else nil,
		rewardsLeft = rewardsLeft(data), -- full rewards left today
		rewardsPerDay = WorldBoss.FULL_REWARDS_PER_DAY,
		board = if boardWindow == visit.id then topBoard() else {},
	}
end

-- Whether this player may start a fight now; marks the visit as used if so (before the
-- fight, so leaving and rejoining never gives a second try). Returns the boss id.
function WorldBossService.begin(player: Player): (string?, string?)
	local data = DataService.getData(player)
	if not data then
		return nil, "NotLoaded"
	end
	local visit = current(deps.now())
	if not visit.here then
		return nil, "NotHere"
	end
	if data.counters.wbWindow == visit.id then
		return nil, "AlreadyFought"
	end
	-- Full bags don't block the fight: its gear and egg make room like any find, and what
	-- finds no room is paid out in Essence or Gold (see finish).
	data.counters.wbWindow = visit.id
	data.counters.wbRank = nil
	data.counters.wbDamage = 0
	return visit.bossId, nil
end

-- The fight ended: rank the damage and pay once. `maxHp` is the boss's health.
-- Returns { damage, share, rank, rewards = { gems, gear, egg, gearEssence, eggGold } }.
-- gearEssence and eggGold: a reward that found a full bag with nothing spare weaker.
function WorldBossService.finish(player: Player, damage: number, maxHp: number): any
	local data = DataService.getData(player)
	if not data then
		return nil
	end
	damage = math.max(0, math.floor(damage))
	local share = if maxHp > 0 then math.clamp(damage / maxHp, 0, 1) else 0
	local rank = WorldBoss.rankFor(share)
	data.counters.wbRank = if rank then rank.name else nil
	data.counters.wbDamage = damage
	data.counters.wbBestDamage = math.max(data.counters.wbBestDamage or 0, damage) -- for the leaderboard
	local rewards = {}
	local full = false
	if rank then
		-- The first fights of the day pay the rank's reward; later ones a small piece.
		local reward: any = WorldBoss.LATE_REWARD
		if rewardsLeft(data) > 0 then
			full = true
			reward = rank
			if data.counters.wbDay ~= today() then
				data.counters.wbDay = today()
				data.counters.wbFull = 0
			end
			data.counters.wbFull = (data.counters.wbFull or 0) + 1 -- recorded before paying
		end
		local world = data.worldsOpened or 1
		if (reward.gems or 0) > 0 and deps.giveGems(player, reward.gems, "WorldBoss") then
			rewards.gems = reward.gems
		end
		if reward.gear then
			local uid, essence = GearService.give(player, reward.gear, "WorldBoss", nil, world)
			if uid then
				rewards.gear = reward.gear
			elseif essence then
				rewards.gearEssence = essence -- the bag was full and nothing spare was weaker
			end
		end
		if reward.egg then
			local uid, gold = Roster.giveEgg(player, reward.egg, world, "WorldBoss")
			if uid then
				rewards.egg = reward.egg
			elseif gold then
				rewards.eggGold = gold -- the bag was full and nothing spare was lower
			end
		end
	end

	-- This server's live board.
	local visit = current(deps.now())
	if boardWindow ~= visit.id then
		boardWindow = visit.id
		table.clear(board)
	end
	local okName, displayName = pcall(function()
		return player.DisplayName
	end)
	board[player.UserId] = { name = if okName and displayName then displayName else player.Name, damage = damage, rank = data.counters.wbRank }
	local top = topBoard()
	for _, other in Players:GetPlayers() do
		Roster.notify(other, "WorldBossBoard", { board = top })
	end
	Roster.push(player)
	return {
		damage = damage,
		share = share,
		rank = data.counters.wbRank,
		rewards = rewards,
		full = full, -- the rank's full reward (false: a later fight today)
		rewardsLeft = rewardsLeft(data),
		rewardsPerDay = WorldBoss.FULL_REWARDS_PER_DAY,
	}
end

-- Tells every player when the boss arrives or leaves, so buttons and timers change.
local lastHere: boolean? = nil
task.spawn(function()
	while true do
		local visit = current(deps.now())
		if visit.here ~= lastHere then
			local first = lastHere == nil
			lastHere = visit.here
			if not first then
				for _, player in Players:GetPlayers() do
					Roster.notify(player, "WorldBoss", { here = visit.here, endsAt = visit.endsAt, nextAt = visit.nextAt, bossId = visit.bossId })
					Roster.push(player)
				end
			end
		end
		task.wait(1)
	end
end)

return WorldBossService
