--!strict
-- Daily login calendar and daily quests (design doc section 14). First version by
-- Logic; numbers aim at the free-player gem targets in docs/design/monetization/plan.md
-- (about 110 to 350 gems a day with bosses and the free summon). Days are UTC.
--
-- Rewards: { gems = n } | { goldMinutes = n } (minutes of 1x online gold at the best
-- wave) | { egg = rarity } | { secretKeys = n }. A reward may combine several.

-- What a gift or quest pays; only the parts that are set are given.
export type Reward = { gems: number?, goldMinutes: number?, egg: string?, secretKeys: number? }
export type Quest = { id: string, kind: string, text: string, goal: number, reward: Reward }

local Daily = {}

-- Seven days, then it starts again. A missed day never resets it: the next claim is
-- simply the next day of the calendar.
Daily.Calendar = {
	{ gems = 30 },
	{ goldMinutes = 10 },
	{ gems = 40 },
	{ egg = "Uncommon" },
	{ gems = 50 },
	{ goldMinutes = 20 },
	{ gems = 60, egg = "Epic" },
} :: { Reward }

Daily.QUESTS_PER_DAY = 3

-- `kind` is counted by the game: kill (enemies), wave (waves cleared), ultimate (used),
-- hatch (eggs hatched), boss (bosses beaten). `goal` grows a little with progress.
Daily.QuestPool = {
	{ id = "Kills", kind = "kill", text = "DEFEAT %d ENEMIES", goal = 150, reward = { gems = 30, goldMinutes = 5 } },
	{ id = "Waves", kind = "wave", text = "CLEAR %d WAVES", goal = 40, reward = { gems = 30, goldMinutes = 5 } },
	{ id = "Ultimates", kind = "ultimate", text = "USE %d ULTIMATES", goal = 25, reward = { gems = 30 } },
	{ id = "Hatch", kind = "hatch", text = "HATCH %d EGGS", goal = 2, reward = { gems = 40 } },
	{ id = "Bosses", kind = "boss", text = "BEAT %d BOSSES", goal = 3, reward = { gems = 40, goldMinutes = 10 } },
} :: { Quest }

-- Finishing all of today's quests.
Daily.AllDoneReward = { gems = 30, secretKeys = 1 } :: Reward

-- Weekly quests (design doc 14): bigger goals over a week (Monday 00:00 UTC to the next),
-- counted from the same game events. Goals grow with progress like the daily ones.
Daily.WEEKLY_QUESTS = 3
Daily.WeeklyPool = {
	{ id = "WeekKills", kind = "kill", text = "DEFEAT %d ENEMIES THIS WEEK", goal = 2500, reward = { gems = 15, goldMinutes = 60 } },
	{ id = "WeekWaves", kind = "wave", text = "CLEAR %d WAVES THIS WEEK", goal = 600, reward = { gems = 15, goldMinutes = 60 } },
	{ id = "WeekUltimates", kind = "ultimate", text = "USE %d ULTIMATES THIS WEEK", goal = 300, reward = { gems = 15, goldMinutes = 45 } },
	{ id = "WeekHatch", kind = "hatch", text = "HATCH %d EGGS THIS WEEK", goal = 15, reward = { gems = 20, egg = "Rare" } },
	{ id = "WeekBosses", kind = "boss", text = "BEAT %d BOSSES THIS WEEK", goal = 40, reward = { gems = 20, goldMinutes = 60 } },
} :: { Quest }

-- Finishing all of this week's quests.
Daily.WeeklyAllDoneReward = { gems = 50, egg = "Epic", secretKeys = 1 } :: Reward -- monetization numbers, 2026-12-22
return Daily
