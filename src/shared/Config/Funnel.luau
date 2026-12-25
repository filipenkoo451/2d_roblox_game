--!strict
-- The onboarding funnel (Roblox Analytics > Funnels > Onboarding): where new players stop.
-- Each step is logged once per player, in this order, the first time the player gets
-- there. Renaming or reordering steps splits the dashboard: start the date range at the
-- change. Steps go up to 100.
--
-- kind: "join" (first visit), "counter" (data.counters[value] is set), "bestWave"
-- (best wave counted across worlds reaches value), "worlds" (worlds opened reaches value).

export type Step = { name: string, kind: string, value: any }

local Funnel = {}

Funnel.CHECK_SECONDS = 5 -- how often the server looks for new steps

Funnel.Steps = {
	{ name = "Joined", kind = "join", value = true },
	{ name = "Chose starter", kind = "counter", value = "starterChosen" },
	{ name = "Cleared wave 1", kind = "bestWave", value = 2 },
	{ name = "Hatched first egg", kind = "counter", value = "funnelHatched" },
	{ name = "Reached wave 10", kind = "bestWave", value = 10 },
	{ name = "Beat tutorial boss", kind = "counter", value = "tutorialBossDone" },
	{ name = "Reached wave 30", kind = "bestWave", value = 30 },
	{ name = "Reached World 2", kind = "worlds", value = 2 },
	{ name = "Reached World 3", kind = "worlds", value = 3 },
	{ name = "Reached World 5", kind = "worlds", value = 5 },
	{ name = "Reached World 8", kind = "worlds", value = 8 },
} :: { Step }

return Funnel
