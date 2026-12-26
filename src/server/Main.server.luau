--!strict
-- Server boot: starts saving, the dragon collection requests and monetization.
-- Combat runs in its own script and waits for each player's save.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig"))
local ServerScriptService = game:GetService("ServerScriptService")

local Server = ServerScriptService:WaitForChild("Server")
local DataService = require(Server:WaitForChild("Data"):WaitForChild("DataService"))
local Roster = require(Server:WaitForChild("Dragons"):WaitForChild("Roster"))
local FunnelService = require(Server:WaitForChild("Analytics"):WaitForChild("FunnelService"))
local GearService = require(Server:WaitForChild("Gear"):WaitForChild("GearService"))
local PetService = require(Server:WaitForChild("Pets"):WaitForChild("PetService"))
local DailyService = require(Server:WaitForChild("Daily"):WaitForChild("DailyService"))
local TutorialService = require(Server:WaitForChild("Tutorial"):WaitForChild("TutorialService"))
local CodexService = require(Server:WaitForChild("Codex"):WaitForChild("CodexService"))
local WorldBossService = require(Server:WaitForChild("WorldBoss"):WaitForChild("WorldBossService"))
local SeasonService = require(Server:WaitForChild("Season"):WaitForChild("SeasonService"))
local LeaderboardService = require(Server:WaitForChild("Social"):WaitForChild("LeaderboardService"))

-- The guided first ten minutes.
TutorialService.setNotifier(Roster.notify, Roster.push)
Roster.addSnapshotPart("tutorial", function(_player, data)
	return TutorialService.snapshot(data)
end)
Roster.onStarterChosen(TutorialService.starterChosen)
Roster.onHatched(function(player)
	TutorialService.eggHatched(player)
	FunnelService.hatched(player)
end)
GearService.onEquipped(TutorialService.gearEquipped)
Roster.onLevelled(function(player, changes)
	if #changes > 0 then -- a merge refreshes the fight the same way, without a level
		TutorialService.dragonLevelled(player)
	end
end)

-- Where new players stop (Analytics > Funnels > Onboarding). Checked as soon as a save
-- loads, so a brand-new player is told apart from one who played before the funnel.
FunnelService.start({ getData = DataService.getData })
DataService.onLoaded(function(player)
	FunnelService.check(player)
end)

DataService.start()

-- Collection requests from the client (screens): InvokeServer(action, payload)
-- returns { ok = true, ... } or { ok = false, error = "..." }.
local request = Instance.new("RemoteFunction")
request.Name = "CollectionRequest"
request.Parent = ReplicatedStorage

local MIN_GAP = 0.2 -- seconds between requests per player
local lastCall: { [Player]: number } = {}

local actions: { [string]: (Player, any) -> any } = {
	GetState = function(player)
		local state = Roster.snapshot(player)
		-- Until the save has loaded and holds its starter, the client asks again.
		if not state or next(state.dragons) == nil then
			return { ok = false, error = "Loading" }
		end
		return { ok = true, state = state }
	end,
	BuyPetEgg = function(player)
		local ok, err, result = PetService.buyEgg(player)
		return if ok then { ok = true, pet = result } else { ok = false, error = err }
	end,
	TogglePet = function(player, payload)
		local ok, err = PetService.toggle(player, type(payload) == "table" and payload.petId)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	MergePet = function(player, payload)
		local ok, err = PetService.merge(player, type(payload) == "table" and payload.petId)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	HatchFragments = function(player, payload)
		local ok, err = Roster.hatchFragments(player, type(payload) == "table" and payload.dragonId)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	ClaimLogin = function(player)
		local ok, err, result = DailyService.claimLogin(player)
		return if ok then { ok = true, reward = result } else { ok = false, error = err }
	end,
	ClaimQuest = function(player, payload)
		local ok, err, given = DailyService.claimQuest(player, type(payload) == "table" and payload.questId)
		return if ok then { ok = true, given = given } else { ok = false, error = err }
	end,
	ClaimDailyBonus = function(player)
		local ok, err, given = DailyService.claimAllDone(player)
		return if ok then { ok = true, given = given } else { ok = false, error = err }
	end,
	ClaimWeeklyQuest = function(player, payload)
		local ok, err, given = DailyService.claimWeeklyQuest(player, type(payload) == "table" and payload.questId)
		return if ok then { ok = true, given = given } else { ok = false, error = err }
	end,
	ClaimWeeklyBonus = function(player)
		local ok, err, given = DailyService.claimWeeklyBonus(player)
		return if ok then { ok = true, given = given } else { ok = false, error = err }
	end,
	Travel = function(player, payload)
		local ok, err = Roster.travel(player, type(payload) == "table" and payload.world)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	SetVolumes = function(player, payload)
		local data = DataService.getData(player)
		if not data or type(payload) ~= "table" then
			return { ok = false, error = "BadRequest" }
		end
		local function clamp(v: any, old: number): number
			return if type(v) == "number" and v == v then math.clamp(v, 0, 1) else old
		end
		data.settings.musicVolume = clamp(payload.music, data.settings.musicVolume or 0.5)
		data.settings.effectsVolume = clamp(payload.effects, data.settings.effectsVolume or 0.6)
		return { ok = true }
	end,
	-- Moving worlds on or off (the low setting). nil in the save = never chose.
	SetAmbient = function(player, payload)
		local data = DataService.getData(player)
		if not data or type(payload) ~= "table" or type(payload.on) ~= "boolean" then
			return { ok = false, error = "BadRequest" }
		end
		data.settings.ambient = payload.on
		return { ok = true }
	end,
	ClaimCodex = function(player, payload)
		local ok, err = CodexService.claim(player, payload)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	ClaimSeason = function(player, payload)
		local p = if type(payload) == "table" then payload else {}
		local ok, err = SeasonService.claim(player, p.track, p.level)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	ClaimAllSeason = function(player)
		local given, err = SeasonService.claimAll(player)
		return if given > 0 then { ok = true, given = given, waiting = err } else { ok = false, error = err or "NothingToClaim" }
	end,
	BuySeasonItem = function(player, payload)
		local ok, err = SeasonService.buy(player, type(payload) == "table" and payload.itemId)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	ChooseFlavor = function(player, payload)
		local ok, err = SeasonService.chooseFlavor(player, type(payload) == "table" and payload.flavor)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	GetLeaderboard = function(player, payload)
		local board, err = LeaderboardService.get(player, type(payload) == "table" and payload.board)
		return if board then { ok = true, leaderboard = board } else { ok = false, error = err }
	end,
	SwapSquad = function(player, payload)
		if type(payload) ~= "table" then
			return { ok = false, error = "BadRequest" }
		end
		local ok, err = Roster.swapSquad(player, payload.outUid, payload.inUid)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	PlaceEgg = function(player, payload)
		local ok, err = Roster.placeEgg(player, type(payload) == "table" and payload.eggUid)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	ChooseStarter = function(player, payload)
		local ok = Roster.chooseStarter(player, type(payload) == "table" and payload.dragonId)
		return if ok then { ok = true } else { ok = false, error = "NotAllowed" }
	end,
	SetTeam = function(player, payload)
		local ok = Roster.setTeam(player, type(payload) == "table" and payload.team)
		return if ok then { ok = true } else { ok = false, error = "BadTeam" }
	end,
	EquipGear = function(player, payload)
		local p = if type(payload) == "table" then payload else {}
		local ok, err = GearService.equip(player, p.dragonUid, p.gearUid)
		if not ok and err and err:sub(1, 11) == "SlotLocked:" then
			-- Tell the screen which dragon rarity the slot needs.
			return { ok = false, error = "SlotLocked", needs = err:sub(12) }
		end
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	UnequipGear = function(player, payload)
		local ok, err = GearService.unequip(player, type(payload) == "table" and payload.gearUid)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	-- 5 of a dragon -> Golden, 25 -> Diamond, 125 -> Rainbow (CombatConfig.MergeTiers).
	MergeDragon = function(player, payload)
		local ok, err = Roster.mergeDragon(player, type(payload) == "table" and payload.dragonUid)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	LevelDragon = function(player, payload)
		local ok, err = Roster.levelDragon(player, type(payload) == "table" and payload.dragonUid)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	LevelAll = function(player, _payload)
		local bought, err = Roster.levelAll(player)
		return if bought > 0 then { ok = true, levels = bought } else { ok = false, error = err }
	end,
	UpgradeGear = function(player, payload)
		local ok, err = GearService.upgrade(player, type(payload) == "table" and payload.gearUid)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	SalvageGear = function(player, payload)
		local ok, err = GearService.salvage(player, type(payload) == "table" and payload.gearUid)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
	FuseGear = function(player, payload)
		local ok, err = GearService.fuse(player, type(payload) == "table" and payload.gearUids)
		return if ok then { ok = true } else { ok = false, error = err }
	end,
}

request.OnServerInvoke = function(player: Player, action: any, payload: any)
	local now = os.clock()
	if lastCall[player] and now - lastCall[player] < MIN_GAP then
		return { ok = false, error = "TooFast" }
	end
	lastCall[player] = now
	local handler: any = type(action) == "string" and actions[action]
	if not handler then
		return { ok = false, error = "UnknownAction" }
	end
	local ok, result = pcall(handler, player, payload)
	if not ok then
		warn("[CollectionRequest]", action, result)
		return { ok = false, error = "ServerError" }
	end
	return result
end

game:GetService("Players").PlayerRemoving:Connect(function(player)
	lastCall[player] = nil
end)

-- Daily rewards pay gems through monetization (earned gems), eggs through the roster.
local earnedGems: ((Player, number, string) -> boolean)? = nil
DailyService.setHooks(Roster.push, function(player, rarity, source)
	local data = DataService.getData(player)
	return Roster.giveEgg(player, rarity, if data then data.world or 1 else 1, source)
end, function(player, amount, source)
	return if earnedGems then earnedGems(player, amount, source) == true else false
end)

DailyService.setEggRoom(Roster.makeEggRoom)
-- Quest progress goes out as a small "Daily" push instead of the whole State.
DailyService.setDailySender(function(player, daily)
	Roster.notify(player, "Daily", { now = os.time(), daily = daily })
end)

-- The Codex: collection per world in every State push; Gems through monetization.
Roster.addSnapshotPart("codex", function(_player, data)
	return CodexService.snapshot(data)
end)
CodexService.setGemGiver(function(player, amount, source)
	return if earnedGems then earnedGems(player, amount, source) == true else false
end)

-- The server world boss: its clock and rank in every State push; Gems through monetization.
Roster.addSnapshotPart("worldBoss", function(_player, data)
	return WorldBossService.snapshot(data)
end)
WorldBossService.setGemGiver(function(player, amount, source)
	return if earnedGems then earnedGems(player, amount, source) == true else false
end)

-- Monetization (owned by the monetization area) plugs into saves and dragons here.
local monetizationFolder = Server:FindFirstChild("Monetization")
local monetizationModule = monetizationFolder and monetizationFolder:FindFirstChild("MonetizationService")
if monetizationModule and monetizationModule:IsA("ModuleScript") then
	local MonetizationService = (require :: any)(monetizationModule)
	MonetizationService.start({
		getData = DataService.getData,
		saveNow = DataService.saveNow,
		getPool = Roster.getPool,
		grantDragons = Roster.grantDragons,
		getEgg = Roster.getEgg,
		skipHatch = Roster.skipHatch,
		-- Summons stay locked until the tutorial opens the altar (never for payers or
		-- old saves). The monetization chat checks this before every summon.
		canSummon = TutorialService.altarOpen,
	})
	Roster.setExtraNests(function(player)
		return MonetizationService.passEffect(player, "extraNests", 0)
	end)
	earnedGems = MonetizationService.addEarnedGems
	-- VIP: offline earnings for 10 hours instead of 8, and +10% Gold offline too. The pass
	-- check gets up to 10 seconds; after that the player loads with the plain numbers.
	DataService.setOfflinePerks(function(player)
		local ready = false
		task.spawn(function()
			ready = MonetizationService.waitForPasses(player)
		end)
		local deadline = os.clock() + 10
		while not ready and player.Parent and os.clock() < deadline do
			task.wait(0.1)
		end
		return {
			capHours = MonetizationService.passEffect(player, "offlineCapHours", Config.Offline.capHours),
			goldMultiplier = MonetizationService.passEffect(player, "goldMultiplier", 1),
		}
	end)
	Roster.setAutoHatch(function(player)
		return MonetizationService.passEffect(player, "autoHatch", false) == true
	end)

	-- The winter event and season pass (Config/Season; does nothing while ENABLED is false).
	SeasonService.start({
		getData = DataService.getData,
		now = os.time,
		ownsPass = MonetizationService.ownsPass,
		giveGems = function(player, amount, bought, source)
			local give = if bought then MonetizationService.addBoughtGems else MonetizationService.addEarnedGems
			return give(player, amount, source)
		end,
		giveGoldMinutes = function(player, minutes)
			local data = DataService.getData(player)
			if not data then
				return false
			end
			DailyService.giveGoldMinutes(player, data, minutes)
			return true
		end,
		giveEgg = function(player, rarity, source)
			local data = DataService.getData(player)
			return data ~= nil and Roster.giveEgg(player, rarity, data.world or 1, source) ~= nil
		end,
		hasEggRoom = Roster.makeEggRoom,
		giveSecretKeys = function(player, amount)
			local data = DataService.getData(player)
			if not data then
				return false
			end
			data.counters.secretKeys = (data.counters.secretKeys or 0) + amount
			return true
		end,
		giveDragon = function(player, dragonId, source)
			return Roster.grantDragons(player, { dragonId }, source)
		end,
		giveStar = function(player, dragonId)
			return Roster.giveStar(player, dragonId, "Season")
		end,
		hasDragon = Roster.hasDragon,
		changeDragon = Roster.changeDragon,
		push = Roster.push,
	})
	Roster.addSnapshotPart("season", SeasonService.snapshot)
	DailyService.setListener(function(player, what)
		if what == "kill" then
			SeasonService.killed(player)
		else
			SeasonService.questClaimed(player, what == "allQuests")
		end
	end)
	-- Rewards nobody claimed before the season ended.
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in game:GetService("Players"):GetPlayers() do
				SeasonService.settle(player)
			end
		end
	end)
end
