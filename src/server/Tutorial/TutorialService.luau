--!strict
-- The first ten minutes (design doc section 3), as guided steps. Every free thing handed
-- out here is a gift with a fixed result (a named egg, a named gear piece), never a
-- random roll dressed up as luck. Steps finish on what the player actually does.
--
-- Save: data.counters.tutorialDone = { [stepId] = true }, counters.tutorial = the step
-- shown now (0 = nothing right now, DONE = finished), the one-time gift flags
-- tutorialEgg5 / tutorialGear / tutorialEgg10 / tutorialMythic, and tutorialVersion.
-- Each step stays until it is really done; a step whose gift hasn't come yet waits.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dragons = require(Shared:WaitForChild("Config"):WaitForChild("Dragons"))
local Server = script.Parent.Parent
local DataService = require(Server:WaitForChild("Data"):WaitForChild("DataService"))
local Roster = require(Server:WaitForChild("Dragons"):WaitForChild("Roster"))
local GearService = require(Server:WaitForChild("Gear"):WaitForChild("GearService"))

local TutorialService = {}

-- Waves (world 1) that hand out each gift. The first egg moved to wave 2 (BUG-021).
TutorialService.EGG_WAVE = 2
TutorialService.GEAR_WAVE = 3
TutorialService.ALTAR_WAVE = 10
TutorialService.MYTHIC_WAVE = 15

-- The steps, in order. `hint` is what the screen shows while the step is open.
TutorialService.Steps = {
	{ id = "Starter", hint = "Pick your starter dragon!" },
	{ id = "Fight", hint = "Your dragons fight by themselves. Tap a glowing card to fire its ULTIMATE!" },
	{ id = "FirstEgg", hint = "A gift: your first egg! Tap it to put it in the nest and watch it hatch." },
	{ id = "LevelUp", hint = "Tap TEAM and level up your dragons with Gold!" },
	{ id = "FirstGear", hint = "A gift: a Saddle! Open GEAR and equip it on a dragon." },
	{ id = "MiniBoss", hint = "Beat the boss at wave 10 to open the Summon Altar." },
	{ id = "NestThief", hint = "A thief stole an egg! Beat it at wave 15 to get it back." },
}
TutorialService.DONE = #TutorialService.Steps + 1
-- LevelUp comes before FirstGear, so a player who never equips still learns to level.

local push: (Player) -> () = function() end
local notify: (Player, string, any) -> () = function() end
function TutorialService.setNotifier(n: (Player, string, any) -> (), p: (Player) -> ())
	notify, push = n, p
end

local LEVEL_UP_STEP = 5 -- index of "LevelUp" in version 2 saves
TutorialService.VERSION = 3 -- 3: each step is kept until it is really done (playtest 2026-12-22)

-- An ultimate tap is taught: while the Fight step is open, auto doesn't fire ultimates, so
-- the player taps one. It closes by itself after this wave, so nobody waits on it.
TutorialService.FIGHT_UNTIL_WAVE = 6
-- Gift scenes come at least this many seconds apart, so they never stack up.
TutorialService.GIFT_GAP = 4

local function anyGearWorn(data): boolean
	for _, dragon in data.dragons do
		if next(dragon.gear or {}) ~= nil then
			return true
		end
	end
	return false
end


-- The steps finished so far (by id). Old saves are moved over once: before version 3 the
-- step number was the only record, so every step before it counts as done.
local function doneSet(data): { [string]: boolean }
	local c = data.counters
	if type(c.tutorialDone) ~= "table" or (c.tutorialVersion or 1) < TutorialService.VERSION then
		local step = c.tutorial
		if type(step) ~= "number" then
			-- Saves from before the tutorial: anyone past its waves is done already.
			step = if (data.bestWave or 1) > TutorialService.MYTHIC_WAVE then TutorialService.DONE else 1
		elseif (c.tutorialVersion or 1) < 2 and step >= LEVEL_UP_STEP then
			step += 1 -- version 1 had no LevelUp step
		end
		local done = {}
		-- Version 2's order was Starter, Fight, FirstEgg, FirstGear, LevelUp, MiniBoss, NestThief.
		local old = { "Starter", "Fight", "FirstEgg", "FirstGear", "LevelUp", "MiniBoss", "NestThief" }
		for i, id in old do
			-- LevelUp counts only for a finished tutorial or past the wave 10 gift: some
			-- players had it skipped (playtest 2026-12-22). A bought level counts anyway.
			local passed = step >= TutorialService.DONE or c.tutorialEgg10 == true
			if i < step and (id ~= "LevelUp" or passed) then
				done[id] = true
			end
		end
		c.tutorialDone = done
		c.tutorialVersion = TutorialService.VERSION
	end
	return c.tutorialDone
end

-- Whether a step's goal is met, and whether it can be shown yet.
local function isDone(data, id: string): boolean
	local c = data.counters
	local done = doneSet(data)
	if done[id] then
		return true
	end
	if id == "Starter" then
		return c.starterChosen == true or (data.bestWave or 1) > 3
	elseif id == "Fight" then
		return (data.bestWave or 1) > TutorialService.FIGHT_UNTIL_WAVE
	elseif id == "FirstGear" then
		return anyGearWorn(data)
	elseif id == "LevelUp" then
		return c.levelledDragon == true
	elseif id == "MiniBoss" then
		return c.tutorialEgg10 == true
	elseif id == "NestThief" then
		return c.tutorialMythic == true
	end
	return false
end

local function isOpen(data, id: string): boolean
	local c = data.counters
	if id == "FirstEgg" then
		return c.tutorialEgg5 == true -- the gift egg is there
	elseif id == "FirstGear" then
		return c.tutorialGear == true -- the gift saddle is there
	elseif id == "LevelUp" then
		return Roster.levelAllPreview(data).levels > 0 -- a level is affordable
	elseif id == "NestThief" then
		return c.tutorialEgg10 == true
	end
	return true
end

-- The step to show now: the first one in order that is open and not done. LevelUp comes
-- before FirstGear, so a player who never equips still learns to level; FirstGear is
-- shown again after. Returns the index, or DONE once every step is done.
local function currentStep(data): number
	local allDone = true
	for i, s in TutorialService.Steps do
		if not isDone(data, s.id) then
			allDone = false
			if isOpen(data, s.id) then
				return i
			end
		end
	end
	return if allDone then TutorialService.DONE else 0 -- 0: nothing to show right now
end

local function stepOf(data): number
	return currentStep(data)
end

-- Shows the step that is current now, if it changed (counters.tutorial keeps it).
local function refresh(player: Player, data)
	local step = currentStep(data)
	if data.counters.tutorial ~= step then
		data.counters.tutorial = step
		local s = TutorialService.Steps[step]
		notify(player, "Tutorial", { step = step, id = s and s.id, hint = s and s.hint, done = step == TutorialService.DONE })
		push(player)
	end
end

local function finish(player: Player, data, id: string)
	doneSet(data)[id] = true
	refresh(player, data)
end

-- A named gift: shown as a gift on screen, with exactly what it is. Gifts are spaced
-- GIFT_GAP seconds apart, so two never open on top of each other.
local nextGiftAt: { [Player]: number } = {}
local function gift(player: Player, title: string, item: string)
	local now = os.clock()
	local at = math.max(now, nextGiftAt[player] or 0)
	nextGiftAt[player] = at + TutorialService.GIFT_GAP
	if at <= now then
		notify(player, "Gift", { title = title, item = item })
	else
		task.delay(at - now, function()
			if player.Parent then
				notify(player, "Gift", { title = title, item = item })
			end
		end)
	end
end
game:GetService("Players").PlayerRemoving:Connect(function(player)
	nextGiftAt[player] = nil
end)

-- While the Starter or Fight step is open, auto keeps ultimates for the player to tap.
function TutorialService.holdAutoUltimate(player: Player): boolean
	local data = DataService.getData(player)
	local step = if data then TutorialService.Steps[currentStep(data)] else nil
	return step ~= nil and (step.id == "Fight" or step.id == "Starter")
end
-- The first gift egg's dragon: world 1's Common Striker.
function TutorialService.firstEggDragon(): string
	for _, id in Dragons.pool(1, "Common") do
		if Dragons.List[id].role == "Striker" then
			return id
		end
	end
	return Dragons.pool(1, "Common")[1] or "Ember"
end

function TutorialService.starterChosen(player: Player)
	local data = DataService.getData(player)
	if data then
		finish(player, data, "Starter")
	end
end

-- Only a tap counts (auto-fired ultimates don't teach anything).
function TutorialService.ultimateUsed(player: Player, manual: boolean?)
	local data = DataService.getData(player)
	if data and manual then
		finish(player, data, "Fight")
	end
end

function TutorialService.eggHatched(player: Player)
	local data = DataService.getData(player)
	if data then
		finish(player, data, "FirstEgg")
	end
end

-- Any dragon bought a level with Gold.
function TutorialService.dragonLevelled(player: Player)
	local data = DataService.getData(player)
	if not data then
		return
	end
	data.counters.levelledDragon = true
	finish(player, data, "LevelUp")
end

function TutorialService.gearEquipped(player: Player)
	local data = DataService.getData(player)
	if data then
		finish(player, data, "FirstGear")
	end
end

-- Called after every cleared wave.
function TutorialService.waveCleared(player: Player, world: number, clearedWave: number, bossTier: string?)
	local data = DataService.getData(player)
	if not data or world ~= 1 then
		return
	end
	local flags = data.counters

	if clearedWave >= TutorialService.EGG_WAVE and not flags.tutorialEgg5 then
		-- Always a damage dealer, so every starter gets real help for the wave 10 boss.
		local fighter = TutorialService.firstEggDragon()
		if Roster.giveEgg(player, "Common", 1, "Tutorial", fighter) then
			flags.tutorialEgg5 = true -- only once it is really stored
			local def = Dragons.List[fighter]
			gift(player, "Your first egg!", "COMMON EGG: " .. string.upper(if def then def.displayName else fighter))
		end
	end

	if clearedWave >= TutorialService.GEAR_WAVE and not flags.tutorialGear then
		if GearService.give(player, "Common", "Tutorial", "Saddle") then
			flags.tutorialGear = true
			gift(player, "Your first gear!", "COMMON SADDLE")
		end
	end
	if clearedWave >= TutorialService.ALTAR_WAVE and not flags.tutorialEgg10 and bossTier ~= nil then
		if Roster.giveEgg(player, "Uncommon", 1, "Tutorial") then
			flags.tutorialEgg10 = true
			flags.altarOpen = true
			gift(player, "Boss reward!", "UNCOMMON EGG")
			finish(player, data, "MiniBoss")
		end
	end
	if clearedWave >= TutorialService.MYTHIC_WAVE and not flags.tutorialMythic and bossTier == "Tutorial" then
		local mythic = Roster.eggPool(1, "Mythic")[1]
		if Roster.giveEgg(player, "Mythic", 1, "Tutorial", mythic, true) then
			flags.tutorialMythic = true
			local def = Dragons.List[mythic]
			gift(player, "The stolen egg is yours!", "MYTHIC EGG: " .. string.upper(if def then def.displayName else mythic))
			finish(player, data, "NestThief")
		end
	end
	-- New waves open steps (a gift arrived, a level became affordable) or close them.
	refresh(player, data)
end

-- Whether summons are open: after the wave 10 boss in the tutorial. Never locked for
-- saves from before the tutorial existed, or for anyone who has paid for something.
function TutorialService.altarOpenFor(data): boolean
	if data.counters.altarOpen or data.counters.tutorialMythic or stepOf(data) == TutorialService.DONE then
		return true
	end
	local m = data.monetization
	-- A pass leaves no receipt, so the Starter Pack claim counts too.
	local claimed = type(m) == "table" and type(m.claimed) == "table" and m.claimed.StarterPack
	if claimed or (type(m) == "table" and ((m.receipts and #m.receipts > 0) or (m.boughtGems or 0) > 0)) then
		return true
	end
	return false
end

function TutorialService.altarOpen(player: Player): boolean
	local data = DataService.getData(player)
	return data ~= nil and TutorialService.altarOpenFor(data)
end

-- The LevelUp hint names what is really in the way: nothing, Gold, or the player level.
local function levelUpHint(data, default: string): string
	if Roster.levelAllPreview(data).levels > 0 then
		return default
	end
	for _, uid in data.team do
		if data.dragons[uid] and Roster.levelOf(data, uid) < Roster.levelCapOf(data, uid) then
			return "Not enough Gold yet: win waves for Gold, then tap TEAM to level up!"
		end
	end
	return "Your dragons are at your level: win waves for XP to raise it, then level up in TEAM!"
end

function TutorialService.snapshot(data): any
	local step = stepOf(data)
	local current = TutorialService.Steps[step]
	local hint = current and current.hint
	if current and current.id == "LevelUp" then
		hint = levelUpHint(data, current.hint)
	end
	return {
		step = step,
		id = current and current.id,
		hint = hint,
		done = step == TutorialService.DONE,
		altarOpen = TutorialService.altarOpenFor(data),
	}
end

return TutorialService
