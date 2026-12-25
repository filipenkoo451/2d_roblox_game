--!strict
-- Logs the onboarding funnel (Config/Funnel) for new players, so the dashboard shows where
-- they stop. Server only, and only in a published game (Studio records nothing).
--
-- A step is logged once, in order, the first time the player gets there; the save keeps
-- the last one logged (counters.funnelStep), so leaving and coming back never logs a step
-- twice. Players who started before the funnel existed are left out (funnelStep = -1):
-- their first step would land on today and make it look like they stopped at once.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Funnel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Funnel"))

local FunnelService = {}

local getData: (Player) -> any = function()
	return nil
end
local log: (Player, number, string) -> () = function(player, step, name)
	AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
end

-- Whether the player has reached this step.
local function reached(data: any, step: Funnel.Step): boolean
	if step.kind == "join" then
		return true
	elseif step.kind == "counter" then
		return data.counters[step.value] ~= nil and data.counters[step.value] ~= false
	elseif step.kind == "bestWave" then
		return (data.bestWave or 1) >= step.value
	elseif step.kind == "worlds" then
		return (data.worldsOpened or 1) >= step.value
	end
	return false
end

-- A save from before the funnel: it has played already.
local function isOld(data: any): boolean
	return data.counters.starterChosen == true or (data.bestWave or 1) > 1 or (data.worldsOpened or 1) > 1
end

-- Logs every step the player has newly reached, in order, stopping at the first one they
-- haven't. Pure data reads and one call per new step: cheap to run often.
function FunnelService.check(player: Player)
	local data = getData(player)
	if type(data) ~= "table" or type(data.counters) ~= "table" then
		return
	end
	local counters = data.counters
	if counters.funnelStep == nil then
		counters.funnelStep = if isOld(data) then -1 else 0
	end
	if counters.funnelStep < 0 then
		return
	end
	local index = counters.funnelStep + 1
	while index <= #Funnel.Steps and reached(data, Funnel.Steps[index]) do
		-- Saved first: an error from Analytics must never log the step again.
		counters.funnelStep = index
		pcall(log, player, index, Funnel.Steps[index].name)
		index += 1
	end
end

-- The first egg a player hatches (Roster.onHatched).
function FunnelService.hatched(player: Player)
	local data = getData(player)
	if type(data) == "table" and type(data.counters) == "table" then
		data.counters.funnelHatched = true
		FunnelService.check(player)
	end
end

function FunnelService.start(deps: { getData: (Player) -> any, log: ((Player, number, string) -> ())? })
	getData = deps.getData
	if deps.log then
		log = deps.log
	end
	task.spawn(function()
		while true do
			task.wait(Funnel.CHECK_SECONDS)
			for _, player in Players:GetPlayers() do
				FunnelService.check(player)
			end
		end
	end)
end

return FunnelService
