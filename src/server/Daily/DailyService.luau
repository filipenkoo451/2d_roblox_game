--!strict
-- Daily login calendar and daily quests (Config/Daily). Days change at 00:00 UTC on the
-- server clock. Every claim is checked and recorded in the save in the same server step,
-- so a double tap or a rejoin can never pay twice. Nothing here yields.
--
-- Save: data.login = { lastDay, claims } and
--       data.daily = { day, quests = { { id, goal, progress, claimed } }, allClaimed }
--       data.weekly = { week, quests = { ... }, allClaimed } (weeks start Monday 00:00 UTC)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Daily = require(Shared:WaitForChild("Config"):WaitForChild("Daily"))
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local DataService = require(script.Parent.Parent:WaitForChild("Data"):WaitForChild("DataService"))

local DailyService = {}

local push: (Player) -> () = function() end
local giveEgg: (Player, string, string) -> any = function()
	return nil
end
local giveGems: (Player, number, string) -> boolean = function()
	return false
end
local eggRoom: (Player, string) -> boolean = function()
	return true
end

-- Main wires this to the roster: room for an egg of this rarity, made by paying out a
-- lower spare egg when the bag is full (Roster.makeEggRoom).
function DailyService.setEggRoom(fn: (Player, string) -> boolean)
	eggRoom = fn
end

-- A reward that gives an egg can only be claimed while there is room for it.
local function roomFor(player: Player, reward): boolean
	local egg: string? = reward.egg
	return egg == nil or eggRoom(player, egg)
end

-- Main wires these: the State push, eggs (Roster) and earned gems (monetization).
function DailyService.setHooks(p: (Player) -> (), egg: (Player, string, string) -> any, gems: (Player, number, string) -> boolean)
	push, giveEgg, giveGems = p, egg, gems
end

local function today(): string
	return os.date("!%Y-%m-%d") :: string
end

local function nextReset(): number
	local now = os.time()
	return now - now % 86400 + 86400
end

-- Today's three quests, picked the same way for the same player and day.
local function rollQuests(player: Player, data)
	local day = today()
	local pool = table.clone(Daily.QuestPool)
	local rng = Random.new(player.UserId * 7 + tonumber((day:gsub("-", ""))) :: number)
	local scale = 1 + math.min(2, (data.bestWave or 1) / 100) -- goals grow a little later on
	local quests = {}
	for _ = 1, math.min(Daily.QUESTS_PER_DAY, #pool) do
		local def = table.remove(pool, rng:NextInteger(1, #pool)) :: any
		local goal = if def.kind == "hatch" then def.goal else math.floor(def.goal * scale)
		table.insert(quests, { id = def.id, goal = goal, progress = 0, claimed = false })
	end
	data.daily = { day = day, quests = quests, allClaimed = false }
end

-- The week number: weeks start on Monday 00:00 UTC (1 Jan 1970 was a Thursday).
local function thisWeek(): number
	return (os.time() // 86400 + 3) // 7
end

local function nextWeekReset(): number
	return (thisWeek() + 1) * 7 * 86400 - 3 * 86400
end

-- Round numbers for goals: 606 -> 600, 303 -> 300, 2525 -> 2500, 44 -> 45.
local function roundGoal(goal: number): number
	if goal < 10 then
		return goal
	end
	local step = 10 ^ (math.floor(math.log10(goal))) / 2
	return math.max(step, math.floor(goal / step + 0.5) * step)
end

-- This week's quests, picked the same way for the same player and week.
local function rollWeekly(player: Player, data)
	local week = thisWeek()
	local pool = table.clone(Daily.WeeklyPool)
	local rng = Random.new(player.UserId * 13 + week)
	local scale = 1 + math.min(2, (data.bestWave or 1) / 100)
	local quests = {}
	for _ = 1, math.min(Daily.WEEKLY_QUESTS, #pool) do
		local def = table.remove(pool, rng:NextInteger(1, #pool)) :: any
		local goal = if def.kind == "hatch" then def.goal else roundGoal(math.floor(def.goal * scale))
		table.insert(quests, { id = def.id, goal = goal, progress = 0, claimed = false })
	end
	data.weekly = { week = week, quests = quests, allClaimed = false }
end

-- Makes sure today's quests exist (a new UTC day starts fresh ones), and this week's.
local function ensureDay(player: Player, data)
	if type(data.daily) ~= "table" or data.daily.day ~= today() then
		rollQuests(player, data)
	end
	if type(data.weekly) ~= "table" or data.weekly.week ~= thisWeek() then
		rollWeekly(player, data)
	end
	if type(data.login) ~= "table" then
		data.login = { lastDay = "", claims = 0 }
	end
end

local function questDef(id: string): any
	for _, def in Daily.QuestPool do
		if def.id == id then
			return def
		end
	end
	for _, def in Daily.WeeklyPool do
		if def.id == id then
			return def
		end
	end
	return nil
end

-- Season (Main wires it): hears "kill", "quest" (a daily quest claimed) and "allQuests".
local onEvent: (Player, string) -> () = function() end
function DailyService.setListener(fn: (Player, string) -> ())
	onEvent = fn
end

-- Minutes of 1x online Gold at the player's best wave. Returns the Gold given.
function DailyService.giveGoldMinutes(player: Player, data: any, minutes: number): number
	local wave = math.max(1, data.bestWave or 1)
	local perSecond = CombatConfig.offlineGoldPerSecond(wave) / CombatConfig.Offline.efficiency
	local gold = math.floor(perSecond * 60 * minutes)
	data.gold += gold
	player:SetAttribute("Gold", data.gold)
	return gold
end

-- Pays one reward table. Returns what was given, for the screen.
local function pay(player: Player, data: any, reward: Daily.Reward, source: string): any
	local given: any = {}
	if reward.gems and reward.gems > 0 then
		if giveGems(player, reward.gems, source) then
			given.gems = reward.gems
		end
	end
	if reward.goldMinutes then
		given.gold = DailyService.giveGoldMinutes(player, data, reward.goldMinutes)
	end
	if reward.egg then
		if giveEgg(player, reward.egg, source) then
			given.egg = reward.egg
		end
	end
	if reward.secretKeys then
		data.counters.secretKeys = (data.counters.secretKeys or 0) + reward.secretKeys
		given.secretKeys = reward.secretKeys
	end
	return given
end

local PROGRESS_PUSH_SECONDS = 10
local lastProgressPush: { [Player]: number } = {}
game:GetService("Players").PlayerRemoving:Connect(function(player)
	lastProgressPush[player] = nil
end)

-- Quest bars only need the quest part, not the whole State (which holds the gear bag,
-- the Codex and more): Main wires this to a small "Daily" push. Without it, the full
-- State goes out as before.
local sendDaily: ((Player, any) -> ())? = nil
function DailyService.setDailySender(fn: (Player, any) -> ())
	sendDaily = fn
end
local function pushProgress(player: Player, data)
	if sendDaily then
		sendDaily(player, DailyService.snapshot(player, data))
	else
		push(player)
	end
end

-- Counts game events towards today's quests. kind: kill, wave, ultimate, hatch, boss.
function DailyService.progress(player: Player, kind: string, amount: number?)
	local data = DataService.getData(player)
	if not data then
		return
	end
	ensureDay(player, data)
	if kind == "kill" then
		onEvent(player, "kill")
	end
	local changed = false
	for _, list in { data.daily.quests, data.weekly.quests } do
		for _, quest in list do
			local def = questDef(quest.id)
			if def and def.kind == kind and quest.progress < quest.goal then
				quest.progress = math.min(quest.goal, quest.progress + (amount or 1))
				changed = true
				if quest.progress >= quest.goal then
					pushProgress(player, data) -- a quest just finished: show its Claim button now
				end
			end
		end
	end
	-- Plain progress pushes at most every 10 s while it counts, so quest bars move.
	-- Nothing counts while paused, so a paused fight sends nothing.
	if changed then
		local now = os.clock()
		if now - (lastProgressPush[player] or 0) >= PROGRESS_PUSH_SECONDS then
			lastProgressPush[player] = now
			pushProgress(player, data)
		end
	end
end

function DailyService.claimLogin(player: Player): (boolean, string?, any)
	local data = DataService.getData(player)
	if not data then
		return false, "Loading", nil
	end
	ensureDay(player, data)
	if data.login.lastDay == today() then
		return false, "AlreadyClaimed", nil
	end
	local index = data.login.claims % #Daily.Calendar + 1
	-- With a full egg bag the gift waits (BUG-031): nothing is recorded, so it can be
	-- claimed later today, and on a later day the calendar is still on this gift.
	if not roomFor(player, Daily.Calendar[index]) then
		return false, "EggsFull", nil
	end
	-- Record first, then pay: a second tap in the same moment finds it claimed.
	data.login.lastDay = today()
	data.login.claims += 1
	local given = pay(player, data, Daily.Calendar[index], "DailyLogin")
	push(player)
	return true, nil, { day = index, given = given }
end

function DailyService.claimQuest(player: Player, questId: any): (boolean, string?, any)
	local data = DataService.getData(player)
	if not data or type(questId) ~= "string" then
		return false, "BadRequest", nil
	end
	ensureDay(player, data)
	for _, quest in data.daily.quests do
		if quest.id == questId then
			if quest.claimed then
				return false, "AlreadyClaimed", nil
			end
			if quest.progress < quest.goal then
				return false, "NotDone", nil
			end
			if not roomFor(player, questDef(quest.id).reward) then
				return false, "EggsFull", nil
			end
			quest.claimed = true
			local given = pay(player, data, questDef(quest.id).reward, "DailyQuest")
			onEvent(player, "quest")
			push(player)
			return true, nil, given
		end
	end
	return false, "NoSuchQuest", nil
end

function DailyService.claimAllDone(player: Player): (boolean, string?, any)
	local data = DataService.getData(player)
	if not data then
		return false, "Loading", nil
	end
	ensureDay(player, data)
	if data.daily.allClaimed then
		return false, "AlreadyClaimed", nil
	end
	for _, quest in data.daily.quests do
		if not quest.claimed then
			return false, "NotDone", nil
		end
	end
	if not roomFor(player, Daily.AllDoneReward) then
		return false, "EggsFull", nil
	end
	data.daily.allClaimed = true
	local given = pay(player, data, Daily.AllDoneReward, "DailyQuestsAll")
	onEvent(player, "allQuests")
	push(player)
	return true, nil, given
end

function DailyService.claimWeeklyQuest(player: Player, questId: any): (boolean, string?, any)
	local data = DataService.getData(player)
	if not data or type(questId) ~= "string" then
		return false, "BadRequest", nil
	end
	ensureDay(player, data)
	for _, quest in data.weekly.quests do
		if quest.id == questId then
			if quest.claimed then
				return false, "AlreadyClaimed", nil
			end
			if quest.progress < quest.goal then
				return false, "NotDone", nil
			end
			if not roomFor(player, questDef(quest.id).reward) then
				return false, "EggsFull", nil
			end
			quest.claimed = true
			local given = pay(player, data, questDef(quest.id).reward, "WeeklyQuest")
			push(player)
			return true, nil, given
		end
	end
	return false, "NoSuchQuest", nil
end

function DailyService.claimWeeklyBonus(player: Player): (boolean, string?, any)
	local data = DataService.getData(player)
	if not data then
		return false, "Loading", nil
	end
	ensureDay(player, data)
	if data.weekly.allClaimed then
		return false, "AlreadyClaimed", nil
	end
	for _, quest in data.weekly.quests do
		if not quest.claimed then
			return false, "NotDone", nil
		end
	end
	if not roomFor(player, Daily.WeeklyAllDoneReward) then
		return false, "EggsFull", nil
	end
	data.weekly.allClaimed = true
	local given = pay(player, data, Daily.WeeklyAllDoneReward, "WeeklyQuestsAll")
	push(player)
	return true, nil, given
end

local function questList(list): { any }
	local quests = {}
	for _, quest in list do
		local def = questDef(quest.id)
		table.insert(quests, {
			id = quest.id,
			text = if def then string.format(def.text, quest.goal) else quest.id,
			goal = quest.goal,
			progress = quest.progress,
			done = quest.progress >= quest.goal,
			claimed = quest.claimed,
			reward = if def then def.reward else {},
		})
	end
	return quests
end

-- What the client may see.
function DailyService.snapshot(player: Player, data): any
	ensureDay(player, data)
	local quests = questList(data.daily.quests)
	local claimedToday = data.login.lastDay == today()
	return {
		resetsAt = nextReset(),
		login = {
			canClaim = not claimedToday,
			day = if claimedToday then (data.login.claims - 1) % #Daily.Calendar + 1 else data.login.claims % #Daily.Calendar + 1,
			claimedToday = claimedToday,
			calendar = Daily.Calendar,
		},
		quests = quests,
		allDone = { reward = Daily.AllDoneReward, claimed = data.daily.allClaimed },
		weekly = {
			resetsAt = nextWeekReset(),
			quests = questList(data.weekly.quests),
			allDone = { reward = Daily.WeeklyAllDoneReward, claimed = data.weekly.allClaimed },
		},
	}
end

return DailyService
