--!strict
-- The first ten minutes (design doc section 3), as guided steps. Every free thing handed
-- out here is a gift with a fixed result (a named egg, a named gear piece), never a
-- random roll dressed up as luck. Steps finish on what the player actually does.
--
-- Save: data.counters.tutorial = step number (0 = not started, DONE = finished), plus
-- the one-time gift flags tutorialEgg5 / tutorialGear / tutorialEgg10 / tutorialMythic.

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
	{ id = "FirstGear", hint = "A gift: a Saddle! Open GEAR and equip it on a dragon." },
	{ id = "MiniBoss", hint = "Beat the boss at wave 10 to open the Summon Altar." },
	{ id = "NestThief", hint = "A thief stole an egg! Beat it at wave 15 to get it back." },
}
TutorialService.DONE = #TutorialService.Steps + 1

local push: (Player) -> () = function() end
local notify: (Player, string, any) -> () = function() end
function TutorialService.setNotifier(n: (Player, string, any) -> (), p: (Player) -> ())
	notify, push = n, p
end

local function stepOf(data): number
	local step = data.counters.tutorial
	if type(step) ~= "number" then
		-- Old saves: anyone past the tutorial waves is done already.
		step = if (data.bestWave or 1) > TutorialService.MYTHIC_WAVE then TutorialService.DONE else 1
		data.counters.tutorial = step
	end
	return step
end

local function stepIndex(id: string): number
	for i, s in TutorialService.Steps do
		if s.id == id then
			return i
		end
	end
	return TutorialService.DONE
end

local function anyGearWorn(data): boolean
	for _, dragon in data.dragons do
		if next(dragon.gear or {}) ~= nil then
			return true
		end
	end
	return false
end

-- Moves the tutorial past `id` (never backwards), and shows the next hint.
local function finish(player: Player, data, id: string)
	local at = stepIndex(id)
	if stepOf(data) <= at then
		data.counters.tutorial = at + 1
		-- Already wearing gear? Then the equip step is done at once.
		if TutorialService.Steps[at + 1] and TutorialService.Steps[at + 1].id == "FirstGear" and anyGearWorn(data) then
			data.counters.tutorial = at + 2
			at += 1
		end
		local nextStep = TutorialService.Steps[at + 1]
		notify(player, "Tutorial", { step = at + 1, hint = nextStep and nextStep.hint, done = nextStep == nil })
		push(player)
	end
end

-- A named gift: shown as a gift on screen, with exactly what it is.
local function gift(player: Player, title: string, item: string)
	notify(player, "Gift", { title = title, item = item })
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

function TutorialService.ultimateUsed(player: Player)
	local data = DataService.getData(player)
	if data and stepOf(data) == stepIndex("Fight") then
		finish(player, data, "Fight")
	end
end

function TutorialService.eggHatched(player: Player)
	local data = DataService.getData(player)
	if data and stepOf(data) == stepIndex("FirstEgg") then
		finish(player, data, "FirstEgg")
	end
end

function TutorialService.gearEquipped(player: Player)
	local data = DataService.getData(player)
	if data and stepOf(data) == stepIndex("FirstGear") then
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
	local step = stepOf(data)

	-- Playing on is how the starter pick closes (it can't be changed after wave 3).
	if clearedWave >= 3 and step <= stepIndex("Starter") then
		finish(player, data, "Starter")
	end
	if clearedWave >= TutorialService.EGG_WAVE and stepOf(data) <= stepIndex("Fight") then
		finish(player, data, "Fight")
	end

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
end

-- Whether summons are open: after the wave 10 boss in the tutorial. Never locked for
-- saves from before the tutorial existed, or for anyone who has paid for something.
function TutorialService.altarOpenFor(data): boolean
	if data.counters.altarOpen or stepOf(data) >= stepIndex("NestThief") then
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

function TutorialService.snapshot(data): any
	local step = stepOf(data)
	local current = TutorialService.Steps[step]
	return {
		step = step,
		id = current and current.id,
		hint = current and current.hint,
		done = current == nil,
		altarOpen = TutorialService.altarOpenFor(data),
	}
end

return TutorialService
