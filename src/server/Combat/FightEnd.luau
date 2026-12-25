--!strict
-- How a fight step ends, from who is still standing. Pure, so the order of the checks is
-- tested (tests/specs/fightend.luau). CombatService acts on the answer.
--
--   "worldBossEnd"  the world boss fight is over (time up or squad down): pay by damage
--   "cleared"       every enemy is down, even if the squad fell in the same step
--   "specialLost"   the squad fell in a special fight (Secret Key, Boss Rush): no cost
--   "teamDown"      the squad fell in a normal wave: drop back a wave and level up
--   nil             the fight goes on

local FightEnd = {}

function FightEnd.outcome(enemiesLeft: boolean, squadUp: boolean, special: string?, worldBossTimeUp: boolean): string?
	if special == "worldBoss" and (not squadUp or worldBossTimeUp) then
		return "worldBossEnd"
	end
	-- Before "squad down": a boss that dies in the same step as the last dragon is beaten,
	-- so a Secret Key fight never pays the boss's drops and gives the key back as well.
	if not enemiesLeft then
		return "cleared"
	end
	if not squadUp then
		return if special then "specialLost" else "teamDown"
	end
	return nil
end

return FightEnd
