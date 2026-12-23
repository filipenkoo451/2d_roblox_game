--!strict
-- Player saves with session locking.
--
-- One DataStore key per player ("player_<UserId>") holds { data, lock, savedAt }.
-- A server takes the lock when it loads a player and keeps it fresh on every save,
-- so two servers can never both edit the same save (no duplication on fast server
-- hops). Offline gold is paid inside the same UpdateAsync that takes the lock, so a
-- quick rejoin can't claim it twice.
--
-- Other server code uses:
--   DataService.getData(player)     live save table, or nil until loaded
--   DataService.waitForData(player) yields until loaded (nil if the player left)
--   DataService.saveNow(player)     yields until written; true or false
--   DataService.onLoaded(fn)        calls fn(player, data) once each save loads
-- Never keep a copy of the save table: always read it through getData.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig"))
local Schema = require(script.Parent:WaitForChild("Schema"))
local Pets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Pets"))

local DataService = {}

local IS_STUDIO = RunService:IsStudio()
-- Studio uses its own store, so a playtest can never touch real player saves.
local STORE_NAME = if IS_STUDIO then "PlayerData_v1_Studio" else "PlayerData_v1"
local AUTOSAVE_SECONDS = 60
-- Locks are refreshed by every autosave (60 s), so one this old was left by a dead server.
local LOCK_STALE_SECONDS = 5 * 60
local LOAD_RETRIES = 6
local LOAD_RETRY_WAIT = 5

local store: DataStore? = nil
local storeOk, storeErr = pcall(function()
	store = DataStoreService:GetDataStore(STORE_NAME)
end)
if not storeOk then
	warn("[DataService] DataStore unavailable, saves are off this session:", storeErr)
end

local sessions: { [Player]: any } = {} -- { data, loadedAt, writing?, leaving? }
-- Plain signal (no Instance): DataService.onLoaded(function(player, data) ... end)
local loadedListeners: { (Player, any) -> () } = {}
function DataService.onLoaded(callback: (Player, any) -> ())
	table.insert(loadedListeners, callback)
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

-- Pass perks for offline earnings (VIP: 10 hours instead of 8, +10% Gold). Read before
-- the load, because the UpdateAsync below must not wait. Main wires `offlinePerks` to
-- monetization; without it everyone gets the plain numbers.
export type OfflinePerks = { capHours: number, goldMultiplier: number }
local function plainPerks(): OfflinePerks
	return { capHours = Config.Offline.capHours, goldMultiplier = 1 }
end
local offlinePerks: (Player) -> OfflinePerks = function(_player)
	return plainPerks()
end
function DataService.setOfflinePerks(fn: (Player) -> OfflinePerks)
	offlinePerks = fn
end

-- Offline gold, computed from durable progress. Pure: called inside UpdateAsync.
local function offlineGold(data: any, now: number, perks: OfflinePerks): number
	local away = now - (data.lastSeen or now)
	local cfg = Config.Offline
	if away < cfg.minSeconds or data.lastSeen == 0 then
		return 0
	end
	local seconds = math.min(away, perks.capHours * 3600)
	-- Pets' Gold buff counts offline too (data only: this runs inside UpdateAsync).
	local equipped: { Pets.Equipped } = {}
	for _, id in data.petTeam or {} do
		local owned = (data.pets or {})[id]
		if owned then
			table.insert(equipped, { id = id, golden = owned.golden == true })
		end
	end
	local petGold = (Pets.teamBuffs(equipped) :: any).Gold
	return math.floor(seconds * Config.offlineGoldPerSecond(Config.curveWave(data.world or 1, data.wave)) * petGold * perks.goldMultiplier)
end

-- Offline XP at the same rate and cap as offline gold, with the level-ups it pays for,
-- up to the level cap. Pure: called inside UpdateAsync. Returns xp and levels gained.
local function offlineXp(data: any, now: number, perks: OfflinePerks): (number, number)
	local away = now - (data.lastSeen or now)
	local cfg = Config.Offline
	if away < cfg.minSeconds or data.lastSeen == 0 then
		return 0, 0
	end
	local seconds = math.min(away, perks.capHours * 3600)
	local xp = math.floor(seconds * Config.offlineXpPerSecond(Config.curveWave(data.world or 1, data.wave)))
	local cap = Config.levelCap(data.worldsOpened or 1)
	local levels = 0
	data.xp += xp
	while data.level < cap and data.xp >= Config.xpToNext(data.level) do
		data.xp -= Config.xpToNext(data.level)
		data.level += 1
		levels += 1
	end
	if data.level >= cap then
		data.xp = 0
	end
	return xp, levels
end

local function loadOnce(player: Player, perks: OfflinePerks?): (boolean, any)
	local myPerks = perks or plainPerks()
	local jobId = game.JobId
	local now = os.time()
	local result: any
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(keyFor(player), function(old)
			local record = old or {}
			local lock = record.lock
			if lock and lock.jobId ~= jobId and now - (lock.time or 0) < LOCK_STALE_SECONDS then
				result = "locked"
				return nil -- cancel: another live server owns this save
			end
			local data: any = Schema.migrate(record.data)
			local gold = offlineGold(data, now, myPerks)
			data.gold += gold
			local xp, levels = offlineXp(data, now, myPerks)
			data.pendingOffline = { gold = gold, xp = xp, levels = levels, seconds = now - data.lastSeen }
			data.lastSeen = now
			record.data = data
			record.lock = { jobId = jobId, time = now }
			record.savedAt = now
			result = data
			return record
		end)
	end)
	if not ok then
		return false, err
	end
	return true, result
end

local function writeSave(player: Player, release: boolean): (boolean, boolean)
	-- Returns (saved, lockLost).
	local session = sessions[player]
	if not session then
		return false, false
	end
	if session.leaving and not release then
		return false, false -- the final save owns this session now (BUG-018)
	end
	if not store then
		-- Saves are off. Studio may pretend; a live server must never claim a save
		-- worked, or a purchase would count as delivered and then be lost.
		return IS_STUDIO, false
	end
	local jobId = game.JobId
	local now = os.time()
	session.data.lastSeen = now
	local payload = Schema.sanitize(session.data)
	local lost = false
	session.writing = true
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(keyFor(player), function(old)
			local record = old or {}
			if record.lock and record.lock.jobId ~= jobId then
				lost = true
				return nil -- someone else took the lock: never overwrite their save
			end
			record.data = payload
			record.lock = if release then nil else { jobId = jobId, time = now }
			record.savedAt = now
			return record
		end)
	end)
	session.writing = false
	if not ok then
		warn("[DataService] save failed for", player.UserId, err)
		-- Two failed saves in a row: tell the HUD, so the player knows (the save is
		-- kept in memory and tried again at every autosave and when they leave).
		session.failures = (session.failures or 0) + 1
		if session.failures >= 2 and player.Parent then
			player:SetAttribute("SaveFailing", true)
		end
		return false, false
	end
	if session.failures and session.failures > 0 then
		session.failures = 0
		if player.Parent then
			player:SetAttribute("SaveFailing", false)
		end
	end
	if lost then
		warn("[DataService] lost the session lock for", player.UserId)
		-- Another server now owns this save: stop playing here, or nothing the
		-- player does would be kept (BUG-019).
		if not release and player.Parent then
			session.leaving = true
			player:Kick("Your game was opened on another server. Please rejoin.")
		end
		return false, true
	end
	return true, false
end

-- Final save when a player leaves or the server closes: retried through short
-- DataStore outages, and the lock is released on success.
local LEAVE_RETRY_WAITS = { 1, 2, 3, 4, 5 }
-- At shutdown Roblox waits 30 s for everything, so the retries are shorter there.
local CLOSE_RETRY_WAITS = { 1, 2, 3 }
local closing = false
local function finalSave(player: Player)
	local session = sessions[player]
	if session then
		session.leaving = true
		-- Let an autosave already on its way finish first, so it can't put the
		-- lock back after this save releases it.
		local deadline = os.clock() + (if closing then 5 else 10)
		while session.writing and os.clock() < deadline do
			task.wait(0.1)
		end
	end
	local saved, lost = writeSave(player, true)
	for _, wait in (if closing then CLOSE_RETRY_WAITS else LEAVE_RETRY_WAITS) :: { number } do
		if saved or lost then
			break
		end
		task.wait(wait)
		saved, lost = writeSave(player, true)
	end
	return saved
end

local function onPlayerAdded(player: Player)
	local data
	if store then
		local locked = false
		-- Pass perks first (this may wait a little for the pass check), never inside the load.
		local okPerks, perks = pcall(offlinePerks, player)
		local loadPerks = if okPerks and type(perks) == "table" then perks else plainPerks()
		for attempt = 1, LOAD_RETRIES do
			local ok, result = loadOnce(player, loadPerks)
			locked = ok and result == "locked"
			if not player.Parent then
				if ok and type(result) == "table" then
					-- Left while loading: give the lock back straight away.
					sessions[player] = { data = result, loadedAt = os.clock() }
					finalSave(player)
					sessions[player] = nil
				end
				return
			end
			if ok and type(result) == "table" then
				data = result
				break
			end
			if not ok and IS_STUDIO then
				-- Usually "Studio access to API services" is off: play without saving.
				warn("[DataService] Studio can't reach DataStores, playing without saves:", result)
				store = nil
				data = Schema.migrate(nil)
				data.pendingOffline = { gold = 0, seconds = 0 }
				break
			end
			if attempt == LOAD_RETRIES then
				-- Never play on a save that didn't load: a fresh one would overwrite it.
				player:Kick(if locked
					then "Your save is still open on another server. Please rejoin in a minute."
					else "Roblox saving isn't working right now. Your progress is safe: please rejoin in a few minutes.")
				return
			end
			task.wait(LOAD_RETRY_WAIT)
		end
	else
		data = Schema.migrate(nil)
		data.pendingOffline = { gold = 0, seconds = 0 }
	end
	if not player.Parent then
		return
	end
	sessions[player] = { data = data, loadedAt = os.clock() }
	player:SetAttribute("DataLoaded", true)
	for _, callback in loadedListeners do
		task.spawn(callback, player, data)
	end
end

local function onPlayerRemoving(player: Player)
	if sessions[player] then
		finalSave(player)
		sessions[player] = nil
	end
end

function DataService.getData(player: Player): any
	local session = sessions[player]
	return session and session.data
end

function DataService.waitForData(player: Player): any
	while player.Parent and not sessions[player] do
		task.wait(0.2)
	end
	return DataService.getData(player)
end

function DataService.saveNow(player: Player): boolean
	local saved = writeSave(player, false)
	return saved
end

-- Gives out a fresh unique id for dragons, eggs and gear stored in a save.
local uidCounter = 0
function DataService.newUid(): string
	local ok, guid = pcall(function()
		return HttpService:GenerateGUID(false)
	end)
	if ok and type(guid) == "string" then
		return guid
	end
	uidCounter += 1 -- (no HttpService, e.g. in the test harness)
	return string.format("%x-%x-%x", os.time(), uidCounter, math.random(0, 0xFFFFFF))
end

-- Tests only: swap in a fake store with the same UpdateAsync(key, fn) shape.
function DataService._setStoreForTests(fake: any)
	store = fake
end
DataService._loadOnce = loadOnce
DataService._sessions = sessions

local started = false
function DataService.start()
	if started then
		return
	end
	started = true
	Players.PlayerAdded:Connect(function(player)
		task.spawn(onPlayerAdded, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player in sessions do
				task.spawn(writeSave, player, false)
			end
		end
	end)

	game:BindToClose(function()
		closing = true
		-- All players at once: the server only waits 30 seconds in total.
		local pending = 0
		for player in sessions do
			pending += 1
			task.spawn(function()
				finalSave(player)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataService
