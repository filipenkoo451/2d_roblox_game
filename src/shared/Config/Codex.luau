--!strict
-- The Codex (design doc 14): every dragon and every gear piece of each world, with
-- rewards for collecting half and all of them. A dragon counts once it was ever owned;
-- a gear piece is one slot of the world's gear set (any rarity), once ever owned.
-- Owned by the Logic area; the rewards are for tuning.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Dragons = require(ConfigFolder:WaitForChild("Dragons"))
local Worlds = require(ConfigFolder:WaitForChild("Worlds"))
local Gear = require(ConfigFolder:WaitForChild("Gear"))

local Codex = {}

-- Rewards per world, by what is collected and how much. `egg` / `gear` = a rarity.
Codex.Rewards = {
	dragons = {
		half = { gems = 20 },
		full = { gems = 100, egg = "Epic" },
	},
	gear = {
		half = { gems = 20 },
		full = { gems = 100, gear = "Legendary" },
	},
} :: { [string]: { [string]: { gems: number, egg: string?, gear: string? } } }

Codex.TIERS = { "half", "full" }
Codex.SHARE = { half = 0.5, full = 1 } :: { [string]: number }

-- The dragons of a world, sorted by rarity then id. A player gets only one starter, and
-- starters are in no egg pool, so world 1 counts just `starterId` (the one they chose).
function Codex.dragonsOf(world: number, starterId: string?): { string }
	local list = {}
	for id, def in Dragons.List do
		local raw = (def :: any).world or 1
		local w = math.max(1, raw)
		if w == world and (raw >= 1 or id == starterId) then
			table.insert(list, id)
		end
	end
	table.sort(list, function(a, b)
		local ra = table.find(Dragons.RarityOrder, Dragons.List[a].rarity) or 0
		local rb = table.find(Dragons.RarityOrder, Dragons.List[b].rarity) or 0
		if ra ~= rb then
			return ra < rb
		end
		return a < b
	end)
	return list
end

-- The gear pieces of a world: "<set>:<slot>" for every slot of its set.
function Codex.gearOf(world: number): { string }
	local w = Worlds.List[world]
	if not w or not w.gearSet then
		return {}
	end
	local list = {}
	for slot in Gear.Slots do
		table.insert(list, w.gearSet .. ":" .. slot)
	end
	table.sort(list)
	return list
end

function Codex.gearKey(set: string, slot: string): string
	return set .. ":" .. slot
end

return Codex
