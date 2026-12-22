--!strict
-- The server world boss (design doc 10 and 17.4): every 2 hours it is here for 45
-- minutes, on a clock every server shares. Each player fights it once per visit for
-- up to a minute; the share of its health they take off sets their damage rank, and
-- the rank sets the reward. Its health follows the player's best wave, so every
-- player can reach every rank. Owned by the Logic area; the numbers are for tuning.

local WorldBoss = {}

WorldBoss.EVERY = 2 * 3600 -- seconds between visits (UTC, so every server agrees)
WorldBoss.LASTS = 45 * 60 -- seconds it stays
WorldBoss.FIGHT_SECONDS = 60 -- one fight per visit, at most this long (game time)
WorldBoss.HP_MULTIPLIER = 12 -- x a normal world boss at the player's best wave
WorldBoss.DAMAGE_SCALE = 0.25 -- x its normal damage to the squad, so most fights last the minute
WorldBoss.BOARD_SIZE = 5 -- top damage in this server, shown live

-- Ranks, lowest first. `share` = part of the boss's health taken off.
-- `gear` / `egg` = rarity given, or nil.
-- These are the full rewards, for the first FULL_REWARDS_PER_DAY fights of a UTC day
-- (monetization numbers, 2026-12-22).
WorldBoss.Ranks = {
	{ name = "Bronze", share = 0, gems = 5, gear = "Uncommon" },
	{ name = "Silver", share = 0.05, gems = 10, gear = "Rare" },
	{ name = "Gold", share = 0.12, gems = 15, gear = "Epic" },
	{ name = "Diamond", share = 0.25, gems = 20, gear = "Epic", egg = "Rare" },
	{ name = "Mythic", share = 0.5, gems = 25, gear = "Legendary", egg = "Epic" },
} :: { { name: string, share: number, gems: number, gear: string?, egg: string? } }

WorldBoss.FULL_REWARDS_PER_DAY = 2 -- counted in the save, per UTC day
-- Later fights that day: still ranked and on the board, but only this.
WorldBoss.LATE_REWARD = { gems = 0, gear = "Uncommon" } :: { gems: number, gear: string?, egg: string? }

-- The visit `t` (unix seconds) falls in: its id, when it starts and ends, whether the
-- boss is here now, and when the next one comes.
function WorldBoss.window(t: number): (number, number, number, boolean, number)
	local id = t // WorldBoss.EVERY
	local startsAt = id * WorldBoss.EVERY
	local endsAt = startsAt + WorldBoss.LASTS
	return id, startsAt, endsAt, t < endsAt, startsAt + WorldBoss.EVERY
end

-- The rank for a share of the boss's health (nil when no damage was done).
function WorldBoss.rankFor(share: number): any
	if share <= 0 then
		return nil
	end
	local best = WorldBoss.Ranks[1]
	for _, rank in WorldBoss.Ranks do
		if share >= rank.share then
			best = rank
		end
	end
	return best
end

-- Which boss comes on a visit: the world bosses take turns (`order` = Bosses.RushOrder).
function WorldBoss.bossFor(id: number, order: { string }): string
	return order[id % #order + 1]
end

return WorldBoss
