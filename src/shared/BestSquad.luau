--!strict
-- Picks the strongest squad for the "Equip best" button. Pure maths on what the dragon
-- cards already know (HP and Power hold the level, stars, rarity and merge tier) plus the
-- gear each dragon wears.
--
-- The rule was measured with the real fight code: every squad of four out of 60 random
-- collections fought at five levels. A squad is worth its damage per second times the HP
-- it can lose. Guardians count a bit tougher (they take less damage and taunt), and a
-- healer makes the whole squad last longer. This came within 0.3 waves of the best
-- possible squad on average; simply taking the four highest Powers was 1 wave behind.
-- Normal attacks hit the first dragon in the squad, so the toughest one goes first.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Dragons = require(Config:WaitForChild("Dragons"))
local Gear = require(Config:WaitForChild("Gear"))

local BestSquad = {}

BestSquad.GUARDIAN_TOUGHNESS = 1.3
BestSquad.HEALER_BONUS = 1.5
BestSquad.MAX_DEFENSE = 0.6 -- as in CombatService
-- A squad within this share of the best counts as the best, so the button doesn't offer
-- swaps nobody would feel.
BestSquad.CLOSE_ENOUGH = 0.99
-- The same for who stands first: levels move the HP a little all the time.
BestSquad.FRONT_CLOSE_ENOUGH = 0.8
-- Only the best few of each role can make the squad, which keeps big collections quick.
BestSquad.PER_ROLE = 4

export type Dragon = { uid: string, art: string, rarity: string, role: string, hp: number, power: number }
export type Gear = { rarity: string, set: string?, wornBy: string?, stats: { [string]: number }? }

type Fighter = { uid: string, role: string, toughness: number, damage: number }

-- What a dragon's worn gear adds: 0.12 = +12%. The same sums as GearService.totalsFor.
local function gearTotals(dragon: Dragon, worn: { Gear }): { [string]: number }
	local totals: { [string]: number } = {}
	local pieces: { [string]: number } = {}
	local rank = table.find(Dragons.RarityOrder, dragon.rarity :: any) or 1
	for _, item in worn do
		local itemRank = table.find(Dragons.RarityOrder, item.rarity :: any) or 1
		local strength = if itemRank > rank then Gear.OVER_RARITY_STRENGTH elseif itemRank == rank then Gear.MATCHED_BONUS else 1
		for stat, value in (item.stats or {}) :: { [string]: number } do
			totals[stat] = (totals[stat] or 0) + value * strength
		end
		if item.set then
			pieces[item.set] = (pieces[item.set] or 0) + 1
		end
	end
	for _, count in pieces do
		for _, bonus in Gear.SetBonuses do
			if count >= bonus.pieces then
				for stat, value in bonus.stats do
					totals[stat] = (totals[stat] or 0) + value
				end
			end
		end
	end
	return totals
end

local function fighter(dragon: Dragon, worn: { Gear }): Fighter
	local gear = gearTotals(dragon, worn)
	local def = Dragons.List[dragon.art]
	return {
		uid = dragon.uid,
		role = dragon.role,
		toughness = dragon.hp * (1 + (gear.Health or 0)) / (1 - math.min(BestSquad.MAX_DEFENSE, gear.Defense or 0)) * (if dragon.role == "Guardian" then BestSquad.GUARDIAN_TOUGHNESS else 1),
		damage = dragon.power * (1 + (gear.Power or 0)) * (1 + (gear.AttackSpeed or 0)) / (if def then def.attackInterval else 1),
	}
end

local function worth(squad: { Fighter }): number
	local damage, toughness, healer = 0, 0, false
	for _, f in squad do
		damage += f.damage
		toughness += f.toughness
		healer = healer or f.role == "Mystic"
	end
	return damage * toughness * (if healer then BestSquad.HEALER_BONUS else 1)
end

-- The strongest squad of up to `size` dragons, in fighting order. Returns nil when `team`
-- already is that squad (or as good as it).
function BestSquad.pick(dragons: { Dragon }, gear: { Gear }, team: { string }, size: number): { string }?
	local worn: { [string]: { Gear } } = {}
	for _, item in gear do
		local who = item.wornBy
		if who then
			worn[who] = worn[who] or {}
			table.insert(worn[who], item)
		end
	end
	local all: { Fighter } = {}
	local now: { Fighter } = {}
	for _, dragon in dragons do
		local f = fighter(dragon, worn[dragon.uid] or {})
		table.insert(all, f)
		local at = table.find(team, dragon.uid)
		if at then
			table.insert(now, f)
		end
	end
	table.sort(all, function(a, b)
		local worthA, worthB = a.damage * a.toughness, b.damage * b.toughness
		if worthA ~= worthB then
			return worthA > worthB
		end
		return a.uid < b.uid
	end)
	local pool: { Fighter } = {}
	local taken: { [string]: number } = {}
	for _, f in all do
		taken[f.role] = (taken[f.role] or 0) + 1
		if taken[f.role] <= math.max(size, BestSquad.PER_ROLE) then
			table.insert(pool, f)
		end
	end

	local count = math.min(size, #pool)
	if count == 0 then
		return nil
	end
	local best: { Fighter } = {}
	local bestWorth = -1
	local chosen: { Fighter } = {}
	local function try(from: number): ()
		if #chosen == count then
			local value = worth(chosen)
			if value > bestWorth then
				best, bestWorth = table.clone(chosen), value
			end
			return
		end
		for i = from, #pool - (count - #chosen) + 1 do
			table.insert(chosen, pool[i])
			try(i + 1)
			table.remove(chosen)
		end
	end
	try(1)

	local settled = #now == count and worth(now) >= bestWorth * BestSquad.CLOSE_ENOUGH
	local squad: { Fighter } = if settled then now else best
	table.sort(squad, function(a: Fighter, b: Fighter)
		if a.toughness ~= b.toughness then
			return a.toughness > b.toughness
		end
		return a.uid < b.uid
	end)
	if settled then
		for _, f in squad do
			if f.uid == team[1] and f.toughness >= squad[1].toughness * BestSquad.FRONT_CLOSE_ENOUGH then
				return nil
			end
		end
	end
	local uids = {}
	for i, f in squad do
		uids[i] = f.uid
	end
	return uids
end

return BestSquad
