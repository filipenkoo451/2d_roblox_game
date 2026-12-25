--!strict
-- Global leaderboards (design doc 14 and 17.4): the best wave in each world, and the best
-- world boss damage in one fight. One OrderedDataStore per board, keyed by user id.
--
-- Writes are batched: each player's scores are flushed at most once a minute, when they
-- leave and at shutdown, and only when a score went up (ordered writes are only
-- 30 + 5 per player a minute per server). Top lists are read every 2 minutes and cached,
-- and only for boards someone asked for lately. Studio uses its own stores.
--
-- Request: CollectionRequest "GetLeaderboard" { board } (see docs/production/handoffs/logic.md).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Worlds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Worlds"))
local DataService = require(script.Parent.Parent:WaitForChild("Data"):WaitForChild("DataService"))

local LeaderboardService = {}

LeaderboardService.TOP = 50
LeaderboardService.FLUSH_EVERY = 60
LeaderboardService.READ_EVERY = 120
LeaderboardService.WATCHED_FOR = 600 -- a board nobody asked for this long isn't re-read

-- Ordered stores refuse numbers of 2^63 or more (BUG-040). Scores stop at 2^53, the
-- largest whole number a Luau number holds exactly.
LeaderboardService.MAX_SCORE = 2 ^ 53

-- World boss damage grows far past that (BUG-057), so that board stores a log-scaled
-- whole number instead: floor(log10(1 + damage) x LOG_SCALE). Order is kept, and the
-- damage comes back within about 1e-12 of the real one. 1e308 stores as 3.08e15 < 2^53.
LeaderboardService.LOG_SCALE = 1e13
local logBoards: { [string]: boolean } = { WorldBoss = true }

local function encode(name: string, value: number): number
	if logBoards[name] then
		return math.floor(math.log10(1 + math.max(0, value)) * LeaderboardService.LOG_SCALE)
	end
	return math.clamp(value, 0, LeaderboardService.MAX_SCORE)
end

local function decode(name: string, stored: number): number
	if logBoards[name] then
		return math.floor(10 ^ (stored / LeaderboardService.LOG_SCALE) - 1 + 0.5)
	end
	return stored
end
LeaderboardService._encode, LeaderboardService._decode = encode, decode

local PREFIX = if RunService:IsStudio() then "LB_v1_Studio_" else "LB_v1_"

-- The boards: name -> how to read the player's score from the save (a whole number).
local boards: { [string]: (any) -> number } = {}
LeaderboardService.Boards = {} :: { string }
for w = 1, #Worlds.List do
	local name = "Wave" .. w
	boards[name] = function(data)
		return math.floor(tonumber((data.bestByWorld or {})[tostring(w)]) or 0)
	end
	table.insert(LeaderboardService.Boards, name)
end
boards.WorldBoss = function(data)
	return math.floor(tonumber(data.counters.wbBestDamage) or 0)
end
table.insert(LeaderboardService.Boards, "WorldBoss")

local stores: { [string]: OrderedDataStore } = {}
local enabled = true
for name in boards do
	local ok = pcall(function()
		stores[name] = DataStoreService:GetOrderedDataStore(PREFIX .. name)
	end)
	if not ok then
		enabled = false
	end
end

local written: { [Player]: { [string]: number } } = {} -- last score sent per board
local cache: { [string]: { at: number, entries: { any } } } = {}
local watchedAt: { [string]: number } = {}
local names: { [number]: string } = {}

local function budgetLeft(): boolean
	local ok, left = pcall(function()
		return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.SetIncrementSortedAsync)
	end)
	return not ok or left > 2
end

-- Sends this player's scores that went up since the last flush. Yields.
local function flush(player: Player)
	if not enabled then
		return
	end
	local data = DataService.getData(player)
	if not data then
		return
	end
	local sent = written[player] or {}
	written[player] = sent
	for name, read in boards do
		local value = encode(name, read(data))
		if value > (sent[name] or 0) and budgetLeft() then
			local ok = pcall(function()
				stores[name]:SetAsync(tostring(player.UserId), value)
			end)
			if ok then
				sent[name] = value
			end -- a failed write is tried again at the next flush
		end
	end
end

local function nameOf(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local online = Players:GetPlayerByUserId(userId)
	if online then
		names[userId] = online.DisplayName
		return names[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	names[userId] = if ok and name then name else "Player"
	return names[userId]
end

-- One read per board at a time. A failed read still fills the cache (empty), so the next
-- try waits for the usual refresh: a client asking again and again can't spend this
-- server's sorted-read budget (security check, 2026-12-25).
local reading: { [string]: boolean } = {}
local function readBoard(name: string)
	if reading[name] then
		return
	end
	reading[name] = true
	local ok, pages = pcall(function()
		return stores[name]:GetSortedAsync(false, LeaderboardService.TOP)
	end)
	if not ok or not pages then
		reading[name] = nil
		if not cache[name] then
			cache[name] = { at = os.clock(), entries = {} }
		end
		return
	end
	local entries = {}
	for i, row in (pages :: any):GetCurrentPage() do
		local userId = tonumber(row.key) or 0
		entries[i] = { rank = i, userId = userId, name = nameOf(userId), value = decode(name, row.value) }
	end
	cache[name] = { at = os.clock(), entries = entries }
	reading[name] = nil
end

-- The cached top list of a board, the player's own score and rank (if in the top).
-- Starts watching the board, so it is read again every few minutes.
function LeaderboardService.get(player: Player, board: any): (any, string?)
	if type(board) ~= "string" or not boards[board] then
		return nil, "BadRequest"
	end
	watchedAt[board] = os.clock()
	if enabled and not cache[board] then
		readBoard(board)
	end
	local data = DataService.getData(player)
	local mine = if data then boards[board](data) else 0
	local entries: { any } = if cache[board] then cache[board].entries else {}
	local rank = nil
	for _, entry in entries do
		if entry.userId == player.UserId then
			rank = entry.rank
		end
	end
	return {
		board = board,
		entries = entries, -- { { rank, userId, name, value } }, best first
		mine = { value = mine, rank = rank }, -- rank only when in the top list
		enabled = enabled, -- false when ordered stores aren't available
	}, nil
end

if enabled then
	task.spawn(function()
		while true do
			task.wait(LeaderboardService.FLUSH_EVERY)
			for _, player in Players:GetPlayers() do
				task.spawn(flush, player)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(LeaderboardService.READ_EVERY)
			for name, at in watchedAt do
				if os.clock() - at < LeaderboardService.WATCHED_FOR then
					readBoard(name)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		flush(player) -- the save is still loaded while PlayerRemoving runs
		written[player] = nil
	end)
	game:BindToClose(function()
		local running = 0
		for _, player in Players:GetPlayers() do
			running += 1
			task.spawn(function()
				flush(player)
				running -= 1
			end)
		end
		local started = os.clock()
		while running > 0 and os.clock() - started < 20 do
			task.wait(0.2)
		end
	end)
end

return LeaderboardService
