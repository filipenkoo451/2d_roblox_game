--!strict
-- Connects the UI to the running game. The battle view calls the functions at the bottom;
-- systems that own data (saving, eggs, gear, summons...) call Hud.patch with their part of the
-- state and add their request to Hud.actions. See docs/design/ui/data-interface.md.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Dragons = require(Shared:WaitForChild("Config"):WaitForChild("Dragons"))
local Products = require(Shared:WaitForChild("Config"):WaitForChild("Products"))
local UI = script.Parent
local App = require(UI:WaitForChild("App"))
local Format = require(UI:WaitForChild("Format"))
local LiveState = require(UI:WaitForChild("LiveState"))
local Purchases = require(UI:WaitForChild("Purchases"))
local RobloxUi = require(UI:WaitForChild("RobloxUi"))
local SeasonLink = require(UI:WaitForChild("SeasonLink"))
local Snow = require(UI:WaitForChild("Snow"))
local Store = require(UI:WaitForChild("Store"))
local Types = require(UI:WaitForChild("Types"))

local Hud = {}

local store = Store.new(LiveState.initial(player))
local app: App.App? = nil

-- Requests the screens can make. One that is missing shows "Coming soon" when tapped.
Hud.actions = {} :: Types.Actions

-- Replaces parts of the state, e.g. Hud.patch({ eggs = eggs, nests = nests }).
function Hud.patch(parts: { [string]: any })
	store:patch(parts)
end

-- The running UI, for showHatch, showSummon, open and close.
function Hud.app(): App.App
	assert(app, "Call Hud.init first")
	return app
end

-- How long the offline earnings were paid for: "7H 32M", or "8H (MAX)" after a longer time away.
local function paidTime(data: any): string
	local vip = if player:GetAttribute("Pass_VIP") then Products.PassEffects.VIP.offlineCapHours else nil
	local cap = (vip or CombatConfig.Offline.capHours) * 3600
	-- The server's own number wins: a pass that loads late doesn't count for this payment.
	local paid = data.paidSeconds or math.min(data.seconds, cap)
	local hours, minutes = paid // 3600, paid % 3600 // 60
	if paid < data.seconds then
		return hours .. "H (MAX)"
	end
	return (if hours > 0 then hours .. "H " else "") .. minutes .. "M"
end

-- The parts of the fight that only the UI cares about.
local function listenToFight()
	local combat = ReplicatedStorage:WaitForChild("CombatEvent", math.huge) :: RemoteEvent
	local introduced: { [number]: boolean } = {} -- worlds presented in this session
	local warnedBy: any = nil -- the boss whose skill is on its way
	local bossId: any = nil -- the boss in this fight, by its enemy id
	-- Every kind of hit on an enemy carries the enemy's health after it, alone or in a list.
	local function followBoss(hit: any)
		if type(hit) == "table" and hit.id == bossId and hit.hp and hit.maxHp then
			Hud.app().setBossHealth(hit.hp / hit.maxHp)
		end
	end
	-- "Level up all" can take several dragons to a new stage at once: one band for all of them.
	local evolved: { [string]: { from: string?, stage: string } } = {}
	local function showEvolved()
		local list = {}
		for uid, change in evolved do
			for _, dragon in store.state.dragons do
				if dragon.uid == uid then
					local now, before = nil :: any, nil :: any
					for i, stage in CombatConfig.Evolution do
						if stage.name == change.stage then
							now, before = stage, CombatConfig.Evolution[i - 1]
						end
						if stage.name == change.from then
							before = stage
							break
						end
					end
					if now and before then
						table.insert(list, {
							name = dragon.name, art = dragon.art, element = dragon.element, tier = dragon.tier,
							stage = now.name, from = before.name,
							gain = math.round(((1 + now.statBonus) / (1 + before.statBonus) - 1) * 100),
						})
					end
				end
			end
		end
		table.clear(evolved)
		if #list > 0 then
			table.sort(list, function(a, b)
				return a.name < b.name
			end)
			Hud.app().showEvolved(list)
		end
	end
	combat.OnClientEvent:Connect(function(kind: string, data: any)
		if kind == "Evolved" then
			if next(evolved) == nil then
				task.delay(0.15, showEvolved)
			end
			evolved[data.uid] = { from = data.from, stage = data.stage }
		end
		if kind == "WaveStart" then
			bossId = nil
			for _, enemy in data.enemies do
				if enemy.tier then
					bossId = enemy.id
				end
			end
			Hud.app().setBossHealth(if bossId then 1 else nil)
		elseif bossId and (kind == "EnemyDied" and data.id == bossId or kind == "WaveRestart" or kind == "WaveCleared" or kind == "WorldBossEnd") then
			bossId = nil
			Hud.app().setBossHealth(nil)
		elseif bossId and kind ~= "DragonHit" and type(data) == "table" then
			-- (DragonHit has the attacker's id, but the health in it is the dragon's.)
			followBoss(data)
			for _, hit in if type(data.hits) == "table" then data.hits else {} do
				followBoss(hit)
			end
		end
		if kind == "BossWarn" then
			warnedBy = data.id
			Hud.app().showWarning({ name = data.name, target = data.target, seconds = data.seconds })
		elseif warnedBy and (kind == "WaveStart" or kind == "WaveRestart" or kind == "BossSkill" or kind == "EnemyDied" and data.id == warnedBy) then
			warnedBy = nil
			Hud.app().showWarning(nil)
		end
		if kind == "WaveCleared" then
			if data.worldCleared then
				local rewards = data.rewards or {}
				Hud.app().showVictory(if data.finalWorld then data.world else data.world - 1, { gems = rewards.gems, egg = rewards.egg, gold = data.gold })
			else
				Hud.app().waveCleared(CombatConfig.isBossWave(data.nextWave or 1))
			end
		end
		if kind == "Effect" then
			-- The server counts in fight time, which runs faster at 2x.
			Hud.app().addEffect(data.dragon, data.kind, data.seconds / math.max(1, store.state.controls.speed))
		elseif kind == "WaveStart" or kind == "WaveRestart" then
			Hud.app().clearEffects()
		end
		if kind == "WaveStart" then
			-- Squad changes join at the next wave, so the cards follow the fight, not the team.
			local fighting = {}
			for i, fighter in data.team do
				fighting[i] = fighter.uid
			end
			store:patch({ fighting = fighting })
			Hud.app().setSpecialFight(data.mode ~= nil)
			Hud.app().setFightTimer(if data.mode == "worldBoss" then data.fightSeconds else nil)
			-- World 1 waits for wave 11: the tutorial comes first, and so do its special enemies.
			local world = data.world
			local known = store.state.worlds[world]
			if not data.mode and not introduced[world] and known and data.wave == (if world == 1 then 11 else 1) and known.best <= data.wave then
				introduced[world] = true
				Hud.app().showWorld(world)
			end
			local boss = data.enemies[1]
			if boss and (data.bossTier == "World" or data.bossTier == "Secret") then
				Hud.app().showBoss({ id = boss.id, name = boss.name, title = boss.title, tier = data.bossTier, element = boss.element })
			end
		elseif kind == "OfflineEarnings" and (data.gold >= 1 or (data.xp or 0) >= 1) then
			-- At the level cap the server drops the XP, so the window doesn't promise it.
			local capped = (player:GetAttribute("Level") or 1) :: number >= CombatConfig.levelCap((player:GetAttribute("WorldsOpened") or 1) :: number)
			local xp = if capped then 0 else data.xp or 0
			if data.gold >= 1 or xp >= 1 or (data.levels or 0) >= 1 then
				Hud.app().showWelcome("+" .. Format.short(data.gold), paidTime(data), if xp >= 1 then "+" .. Format.short(xp) .. " XP" else nil, data.levels)
			end
		end
	end)
end

-- Pet eggs open with a short scene, and gifts are unwrapped. A gift's egg or gear arrives just
-- before the Gift message that names it, so that is where its picture comes from.
local function listenToCollection()
	local collection = ReplicatedStorage:WaitForChild("CollectionEvent", math.huge) :: RemoteEvent
	local giftEggs: { [string]: boolean } = {}
	local inside: Types.Reward? = nil
	collection.OnClientEvent:Connect(function(kind: string, data: any)
		if kind == "PetHatched" then
			Hud.app().showPet(data.petId, data.isNew == true)
		elseif kind == "EggDropped" and data.gift then
			giftEggs[data.uid] = true
			if data.source == "Tutorial" then
				inside = { icon = "egg", rarity = data.rarity, text = "" } :: any
			end
		elseif kind == "GearDropped" and data.gift then
			inside = { icon = data.slot, rarity = data.rarity, text = "" } :: any
		elseif kind == "Gift" then
			Hud.app().showGift(data.title, data.item, inside)
			inside = nil
		elseif kind == "EggHatched" and giftEggs[data.eggUid] then
			giftEggs[data.eggUid] = nil
			Hud.app().giftHatched(data.dragonId)
		end
	end)
end

-- Battle view --------------------------------------------------------------------------------

function Hud.init(send: (kind: string, value: any?) -> ())
	Hud.actions.setPaused = function(on)
		send("SetPaused", on)
	end
	Hud.actions.setSpeed = function()
		local speeds = CombatConfig.SPEEDS
		local index = table.find(speeds, store.state.controls.speed) or 1
		send("SetSpeed", speeds[index % #speeds + 1])
	end
	Hud.actions.setAuto = function(on)
		send("SetAuto", on)
	end
	Hud.actions.ultimate = function(index)
		send("Ultimate", index)
	end
	app = App.mount(store, Hud.actions)

	for _, name in { "Level", "XP", "XPNeeded", "Gold", "Gems", "StarDust", "World", "WorldsOpened", "Wave", "BestWave" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			store:patch(LiveState.fromAttributes(player, store.state))
		end)
	end
	Purchases.start(store, Hud.actions, app :: App.App)
	task.spawn(RobloxUi.start, player:WaitForChild("PlayerGui"):WaitForChild("GameUi"))
	task.spawn(SeasonLink.start, store, Hud.actions, app :: App.App)
	task.spawn(Snow.start, store)
	task.spawn(listenToFight)
	task.spawn(listenToCollection)

	player:GetAttributeChangedSignal("Pass_AutoHatch"):Connect(function()
		store:patch({ autoNest = player:GetAttribute("Pass_AutoHatch") == true })
	end)
	local function countPlayers()
		store:patch({ social = { online = #Players:GetPlayers(), friendsBoost = store.state.social.friendsBoost } })
	end
	Players.PlayerAdded:Connect(countPlayers)
	Players.PlayerRemoving:Connect(function()
		task.defer(countPlayers)
	end)
end

local fighters: { [number]: Types.Fighter } = {}
function Hud.updateCard(i: number, hp: number?, maxHp: number?, energy: number?)
	local f = fighters[i] or { hp = 0, maxHp = 1, energy = 0 }
	f = {
		hp = hp or f.hp,
		maxHp = maxHp or f.maxHp,
		energy = if energy then energy / CombatConfig.ENERGY_MAX else f.energy,
	}
	fighters[i] = f
	Hud.app().setFighter(i, f)
end

function Hud.setControls(data: { speed: number, auto: boolean, paused: boolean })
	store:patch({ controls = data })
end

function Hud.showWaveText(text: string, color: Color3)
	Hud.app().showWave(text, color)
end

function Hud.showSkillBanner(index: number)
	local def = CombatConfig.Team[index]
	Hud.showSkill({ name = def.ultimate.name, by = def.name, target = def.ultimate.target, color = def.color })
end

local TARGETS = { Single = "One target", AOE = "All enemies", Heal = "Heals the squad", Shield = "Shields the squad" } :: { [string]: string }

-- `by` is a dragon's name, or "BOSS" for a boss skill.
function Hud.showSkill(info: { name: string, by: string, target: string, color: Color3 })
	local art, element: string? = nil, nil
	for id, dragon in Dragons.List :: any do
		if dragon.displayName == info.by or id == info.by then
			art, element = id, dragon.element
		end
	end
	Hud.app().showSkill(info.name, info.by, if art then TARGETS[info.target] or "" else "", info.color, art, element)
end

function Hud.showToast(text: string)
	Hud.app().toast(Format.shorten(text, 5))
end

return Hud
