--!strict
-- Connects the player's dragons, squad, eggs and nests (server: Dragons/Roster) to the
-- HUD screens: turns each "State" push into Hud.patch parts and wires the squad and
-- starter requests into Hud.actions. Shapes: src/client/UI/Types.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Dragons = require(Shared:WaitForChild("Config"):WaitForChild("Dragons"))
local Client = script.Parent.Parent
local Hud = require(Client:WaitForChild("UI"):WaitForChild("Hud")) :: any
local collectionEvent = ReplicatedStorage:WaitForChild("CollectionEvent") :: RemoteEvent
local request = ReplicatedStorage:WaitForChild("CollectionRequest") :: RemoteFunction

local NEST_UNLOCKS = { "", "REACH WAVE 30", "REACH WORLD 3", "EXTRA NEST PASS" }
local MAX_NESTS = 4

-- The battle view mounts the HUD; wait until it has.
while not pcall(Hud.app) do
	task.wait(0.1)
end

local latest: any = nil

local function ask(action: string, payload: any?): any
	local ok, result = pcall(function()
		return request:InvokeServer(action, payload)
	end)
	if not ok or type(result) ~= "table" then
		return { ok = false, error = "NoAnswer" }
	end
	if not result.ok and result.error == "TooFast" then
		task.wait(0.25)
		return ask(action, payload)
	end
	return result
end

local function toDragon(uid: string, dragon, level: number, cap: number)
	local def = Dragons.List[dragon.id]
	local stats = CombatConfig.dragonStats(dragon.id, level, dragon.stars)
	local rarityInfo = Dragons.Rarity[dragon.rarity :: any]
	return {
		uid = uid,
		name = if def then def.displayName else dragon.id,
		art = dragon.id,
		rarity = dragon.rarity,
		element = if def then def.element else "Fire",
		role = if def then def.role else "Striker",
		level = level,
		maxLevel = cap,
		stars = dragon.stars,
		hp = stats.maxHp,
		power = math.floor(stats.power),
		levelCost = 0, -- dragons level with the player for now
		gearSlots = if rarityInfo then rarityInfo.gearSlots else 1,
	}
end

local function apply(state)
	latest = state
	-- Server os.time() -> the clock the UI counts down with.
	local offset = workspace:GetServerTimeNow() - state.now
	local level = (player:GetAttribute("Level") or 1) :: number
	local cap = CombatConfig.levelCap((player:GetAttribute("WorldsOpened") or 1) :: number)

	local dragons = {}
	for uid, dragon in state.dragons do
		table.insert(dragons, toDragon(uid, dragon, level, cap))
	end
	table.sort(dragons, function(a, b)
		local ra = table.find(Dragons.RarityOrder, a.rarity) or 0
		local rb = table.find(Dragons.RarityOrder, b.rarity) or 0
		if ra ~= rb then
			return ra > rb
		end
		return a.name < b.name
	end)

	local inNest = {}
	local nests = {}
	for i = 1, MAX_NESTS do
		local nest = state.nests[i]
		if nest == nil then
			nests[i] = { unlocked = false, unlockText = NEST_UNLOCKS[i] }
		elseif nest.empty then
			nests[i] = { unlocked = true }
		else
			inNest[nest.eggUid] = true
			local egg = state.eggs[nest.eggUid]
			local rarity = if egg then egg.rarity else "Common"
			nests[i] = {
				unlocked = true,
				egg = {
					uid = nest.eggUid,
					rarity = rarity,
					name = string.upper(rarity) .. " EGG",
					hatchTime = nest.readyAt - nest.startedAt,
				},
				readyAt = nest.readyAt + offset,
			}
		end
	end

	local eggs = {}
	for uid, egg in state.eggs do
		if not inNest[uid] then
			local info = Dragons.Rarity[egg.rarity :: any]
			table.insert(eggs, {
				uid = uid,
				rarity = egg.rarity,
				name = string.upper(egg.rarity) .. " EGG",
				hatchTime = if info then info.hatchSeconds else 5,
			})
		end
	end

	Hud.patch({
		dragons = dragons,
		team = state.team,
		teamSize = CombatConfig.SQUAD_SIZE,
		eggs = eggs,
		nests = nests,
		needsStarter = state.canChooseStarter == true,
	})
end

-- Requests -------------------------------------------------------------------------

Hud.actions.toggleTeam = function(uid: string)
	if not latest then
		return
	end
	local team = table.clone(latest.team)
	local at = table.find(team, uid)
	if at then
		if #team <= 1 then
			Hud.showToast("Your squad needs at least one dragon")
			return
		end
		table.remove(team, at)
	elseif #team < CombatConfig.SQUAD_SIZE then
		table.insert(team, uid)
	else
		Hud.showToast("The squad is full: take a dragon out first")
		return
	end
	local result = ask("SetTeam", { team = team })
	if result.ok then
		Hud.showToast("Squad changes from the next wave")
	end
end

-- Free players tap a waiting egg to put it into a nest (Auto-Hatch does it by itself).
Hud.actions.placeEgg = function(eggUid: string)
	local result = ask("PlaceEgg", { eggUid = eggUid })
	if not result.ok then
		Hud.showToast(if result.error == "NoFreeNest" then "All nests are busy" else "That egg can't go in a nest")
	end
end

-- The starter-pick screen (GUI) calls this with "Ember", "Frostnip" or "Sproutwing".
Hud.actions.chooseStarter = function(dragonId: string)
	local result = ask("ChooseStarter", { dragonId = dragonId })
	if not result.ok then
		Hud.showToast("The starter can't be changed any more")
	end
end

-- Pushes ---------------------------------------------------------------------------

collectionEvent.OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "State" then
		apply(data)
	elseif kind == "EggHatched" then
		local def = Dragons.List[data.dragonId]
		Hud.app().showHatch({
			name = if def then def.displayName else data.dragonId,
			art = data.dragonId,
			rarity = data.rarity,
			element = if def then def.element else "Fire",
			isNew = data.outcome == "new",
		})
	elseif kind == "DragonsGranted" then
		-- Summons show their own reveal; just keep the lists fresh (a State push follows).
	end
end)

-- Levels change dragon stats on the cards.
player:GetAttributeChangedSignal("Level"):Connect(function()
	if latest then
		apply(latest)
	end
end)

-- The first state; the save may still be loading, so ask again until it's there.
task.spawn(function()
	for _ = 1, 60 do
		if latest then
			return -- a State push already arrived
		end
		local first = ask("GetState")
		if first.ok and first.state then
			if not latest then
				apply(first.state)
			end
			return
		end
		task.wait(1)
	end
end)
