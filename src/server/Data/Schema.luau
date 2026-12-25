--!strict
-- The shape of a player save, its defaults, and migrations between versions.
-- Bump VERSION and add a step in migrate() whenever a field changes meaning.
-- New fields only need a default here: fill() adds them to old saves.
--
-- Fields other areas rely on (see docs/production/handoffs/logic.md):
--   monetization  owned by src/server/Monetization; saved whole, never edited here
--   dragons, team, eggs, nests, gear: filled in by the egg and gear systems

local Schema = {}

Schema.VERSION = 1

local function defaults()
	return {
		version = Schema.VERSION,
		level = 1,
		xp = 0,
		gold = 0,
		world = 1, -- the world the squad is fighting in
		worldsOpened = 1, -- highest world unlocked (beating a world boss opens the next)
		wave = 1, -- wave inside the current world
		bestWave = 1, -- best wave reached, counted across worlds ((world - 1) * 50 + wave)
		bestByWorld = {}, -- [world] = best wave reached inside it
		lastSeen = 0, -- os.time() of the last save; 0 = never saved
		createdAt = os.time(),
		-- Collection (eggs and gear milestones).
		dragons = {}, -- [uid] = { id, rarity, level, stars, gear = { [slot] = gearUid } }
		team = {}, -- up to 4 dragon uids, front to back
		eggs = {}, -- [uid] = { rarity, dragonId, source, gotAt }
		nests = {}, -- [nestIndex] = { eggUid, startedAt, readyAt } or false
		gear = {}, -- [uid] = { id, slot, rarity, level, bonuses }
		pets = {}, -- [petId] = { count, golden }
		petTeam = {}, -- equipped pet ids
		login = { lastDay = "", claims = 0 }, -- daily login calendar (UTC days)
		-- daily = { day, quests, allClaimed } is created by DailyService each UTC day
		seasons = {}, -- [season id] = canes, level and claims; filled in by SeasonService
		counters = {}, -- pity counters, tutorial flags, first-time rewards
		-- Volumes 0..1. Nobody has listened to the sounds yet, so they start moderate.
		settings = { speed = 1, auto = true, musicVolume = 0.5, effectsVolume = 0.6 },
		monetization = nil :: any,
	}
end

-- Adds any missing default field, without touching existing values.
local function fill(data, template)
	for key, value in template do
		if data[key] == nil then
			if type(value) == "table" then
				data[key] = table.clone(value)
			else
				data[key] = value
			end
		end
	end
end

function Schema.new()
	return defaults()
end

function Schema.migrate(data: any)
	if type(data) ~= "table" then
		return defaults()
	end
	-- (version steps go here: if data.version < 2 then ... end)
	fill(data, defaults())
	data.version = Schema.VERSION
	return data
end

-- Drops values a DataStore can't hold (NaN, inf, functions, instances) so one bad
-- field never fails the whole write. Also strips runtime-only fields.
local RUNTIME_ONLY = { pendingOffline = true }

local function clean(value: any, depth: number): any
	local t = typeof(value)
	if t == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			return 0
		end
		return value
	elseif t == "string" or t == "boolean" then
		return value
	elseif t == "table" then
		if depth > 30 then
			return nil
		end
		local out = {}
		for k, v in value do
			if (type(k) == "string" or type(k) == "number") and not (depth == 0 and RUNTIME_ONLY[k]) then
				out[k] = clean(v, depth + 1)
			end
		end
		return out
	end
	return nil
end

function Schema.sanitize(data: any): any
	return clean(data, 0)
end

return Schema
