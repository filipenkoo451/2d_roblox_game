--!strict
-- The Codex (numbers in Shared/Config/Codex): records every dragon and world-set gear
-- piece a player has ever owned, and pays the half and full rewards per world once,
-- when the player claims them.
--
-- Save: data.codex = { dragons = { [dragonId] = true }, gear = { ["set:slot"] = true },
--                      claimed = { ["<world>:<kind>:<tier>"] = true } }
-- Client contract: docs/production/handoffs/logic.md ("Codex").

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Codex = require(ConfigFolder:WaitForChild("Codex"))
local Worlds = require(ConfigFolder:WaitForChild("Worlds"))
local Gear = require(ConfigFolder:WaitForChild("Gear"))

local Server = script.Parent.Parent
local DataService = require(Server:WaitForChild("Data"):WaitForChild("DataService"))
local Roster = require(Server:WaitForChild("Dragons"):WaitForChild("Roster"))
local GearService = require(Server:WaitForChild("Gear"):WaitForChild("GearService"))

local CodexService = {}

local giveGems: (Player, number, string) -> boolean = function()
	return false
end
-- Main wires this to monetization's earned Gems.
function CodexService.setGemGiver(fn: (Player, number, string) -> boolean)
	giveGems = fn
end

local function book(data)
	local codex = data.codex
	if type(codex) ~= "table" then
		codex = {}
		data.codex = codex
	end
	codex.dragons = codex.dragons or {}
	codex.gear = codex.gear or {}
	codex.claimed = codex.claimed or {}
	return codex
end

-- Marks everything owned now as collected (dragons and gear can't be un-collected).
function CodexService.sync(data)
	local codex = book(data)
	for _, dragon in data.dragons do
		codex.dragons[dragon.id] = true
	end
	for _, item in data.gear do
		if item.set and item.slot then
			codex.gear[Codex.gearKey(item.set, item.slot)] = true
		end
	end
	return codex
end

-- The starter this player chose (the only one of the three they can ever own).
local function starterOf(data: any): string?
	local uid = data.counters.starterUid
	local dragon: any = uid and data.dragons[uid]
	return if dragon then dragon.id else nil
end

local function counts(data, codex, world: number): (number, number, number, number)
	local dragons, dragonsHave = Codex.dragonsOf(world, starterOf(data)), 0
	for _, id in dragons do
		if codex.dragons[id] then
			dragonsHave += 1
		end
	end
	local gear, gearHave = Codex.gearOf(world), 0
	for _, key in gear do
		if codex.gear[key] then
			gearHave += 1
		end
	end
	return dragonsHave, #dragons, gearHave, #gear
end

local function reached(have: number, total: number, tier: string): boolean
	return total > 0 and have >= math.ceil(total * Codex.SHARE[tier])
end

-- For the State push: per world, what is collected and which rewards are ready.
function CodexService.snapshot(data): any
	local codex = CodexService.sync(data)
	local worlds = {}
	for w = 1, #Worlds.List do
		local dHave, dTotal, gHave, gTotal = counts(data, codex, w)
		local rewards = {}
		for kind, have in { dragons = dHave, gear = gHave } :: { [string]: number } do
			local total = if kind == "dragons" then dTotal else gTotal
			for _, tier in Codex.TIERS do
				local key = w .. ":" .. kind .. ":" .. tier
				table.insert(rewards, {
					kind = kind,
					tier = tier,
					need = math.ceil(total * Codex.SHARE[tier]),
					reward = Codex.Rewards[kind][tier],
					ready = reached(have, total, tier) and not codex.claimed[key],
					claimed = codex.claimed[key] == true,
				})
			end
		end
		local owned = {}
		for _, id in Codex.dragonsOf(w, starterOf(data)) do
			if codex.dragons[id] then
				table.insert(owned, id)
			end
		end
		local gearOwned = {}
		for _, key in Codex.gearOf(w) do
			if codex.gear[key] then
				table.insert(gearOwned, key)
			end
		end
		worlds[w] = {
			dragons = { have = dHave, total = dTotal, owned = owned },
			gear = { have = gHave, total = gTotal, owned = gearOwned },
			rewards = rewards,
		}
	end
	return { worlds = worlds }
end

-- Claims one reward: { world, kind = "dragons" | "gear", tier = "half" | "full" }.
-- Recorded before paying, so a double tap pays once.
function CodexService.claim(player: Player, payload: any): (boolean, string?)
	local data = DataService.getData(player)
	if not data or type(payload) ~= "table" then
		return false, "BadRequest"
	end
	local world, kind, tier = payload.world, payload.kind, payload.tier
	if type(world) ~= "number" or world % 1 ~= 0 or not Worlds.List[world] then
		return false, "BadRequest"
	end
	if (kind ~= "dragons" and kind ~= "gear") or (tier ~= "half" and tier ~= "full") then
		return false, "BadRequest"
	end
	local codex = CodexService.sync(data)
	local key = world .. ":" .. kind .. ":" .. tier
	if codex.claimed[key] then
		return false, "AlreadyClaimed"
	end
	local dHave, dTotal, gHave, gTotal = counts(data, codex, world)
	local have, total = if kind == "dragons" then dHave else gHave, if kind == "dragons" then dTotal else gTotal
	if not reached(have, total, tier) then
		return false, "NotDone"
	end
	local reward = Codex.Rewards[kind][tier]
	if reward.egg and not Roster.hasEggRoom(player) then
		return false, "EggsFull"
	end
	if reward.gear then
		local stored = 0
		for _ in data.gear do
			stored += 1
		end
		if stored >= Gear.MAX_STORED then
			return false, "Full"
		end
	end
	codex.claimed[key] = true
	if reward.gems > 0 then
		giveGems(player, reward.gems, "Codex")
	end
	if reward.egg then
		Roster.giveEgg(player, reward.egg, world, "Codex")
	end
	if reward.gear then
		local w = Worlds.List[world]
		GearService.give(player, reward.gear, "Codex", nil, world, w and w.gearSet)
	end
	Roster.push(player)
	return true, nil
end

return CodexService
