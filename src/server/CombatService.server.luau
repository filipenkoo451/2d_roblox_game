--!strict
-- Server-authoritative squad combat. The server decides every hit, ultimate, kill,
-- reward and level; the client only animates the events it receives and sends
-- requests (speed, auto, pause, manual ultimate) that the server validates.
-- Progress is not saved yet (saving comes with the data step in the build order).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig"))
local DataService = require(script.Parent:WaitForChild("Data"):WaitForChild("DataService"))

-- The game is drawn in 2D UI, so players don't need a 3D character.
Players.CharacterAutoLoads = false

local remote = Instance.new("RemoteEvent")
remote.Name = "CombatEvent"
remote.Parent = ReplicatedStorage

local TICK = 0.1
local REQUEST_BURST = 1
local REQUEST_RATE = 10 -- per second
local MAX_STEPS_PER_LOOP = 20 -- catch-up cap after a long server hitch
local states: { [Player]: any } = {}
local lastRequest: { [Player]: { tokens: number, at: number } } = {}
local owed: { [Player]: number } = {} -- game seconds not yet simulated
local starting: { [Player]: boolean } = {}

-- Shows progress to the client. Progress itself lives in the save table (state.data),
-- so gold that purchases add or spend is never overwritten here.
local function publishStats(player: Player, state)
	player:SetAttribute("Level", state.data.level)
	player:SetAttribute("XP", state.data.xp)
	player:SetAttribute("XPNeeded", Config.xpToNext(state.data.level))
	player:SetAttribute("Gold", state.data.gold)
	player:SetAttribute("Wave", state.data.wave)
	player:SetAttribute("BestWave", state.data.bestWave)
	if player:GetAttribute("Gems") == nil then
		player:SetAttribute("Gems", 0) -- monetization owns gems and overwrites this
	end
end

local function teamSnapshot(state)
	local snapshot = {}
	for i, d in state.team do
		snapshot[i] = { hp = d.hp, maxHp = d.maxHp, energy = d.energy }
	end
	return snapshot
end

local function sendControls(player: Player, state)
	remote:FireClient(player, "Controls", { speed = state.speed, auto = state.auto, paused = state.paused })
end

-- Fresh HP each wave; energy carries over so ultimates build across waves.
local function buildTeam(state)
	local team = {}
	for i = 1, #Config.Team do
		local stats = Config.dragonStats(i, state.data.level)
		local old = state.team and state.team[i]
		team[i] = {
			hp = stats.maxHp,
			maxHp = stats.maxHp,
			power = stats.power,
			energy = if old then old.energy else 0,
			nextAttack = state.time + 0.3 + i * 0.15,
		}
	end
	state.team = team
end

local function startWave(player: Player, state)
	local now = state.time
	local e = Config.Enemy
	local kinds = {}
	if Config.isBossWave(state.data.wave) then
		kinds = { "SlimeKing" }
	else
		for i = 1, Config.enemyCount(state.data.wave) do
			kinds[i] = if math.random() < e.batChance then "Bat" else "Slime"
		end
	end

	local enemies, sent = {}, {}
	for i, kind in kinds do
		local hp = Config.enemyHp(state.data.wave, kind)
		local spawnIn = (i - 1) * e.spacing
		enemies[i] = {
			id = i,
			kind = kind,
			hp = hp,
			maxHp = hp,
			targetableAt = now + spawnIn + e.targetableAfter,
			nextAttack = now + spawnIn + e.walkTime,
		}
		-- The client animates in real seconds, so scale by the game speed.
		sent[i] = { id = i, kind = kind, maxHp = hp, spawnIn = spawnIn / state.speed, walkTime = e.walkTime / state.speed }
	end

	state.enemies = enemies
	buildTeam(state)
	state.restUntil = nil
	publishStats(player, state)
	remote:FireClient(player, "WaveStart", {
		wave = state.data.wave,
		boss = Config.isBossWave(state.data.wave),
		enemies = sent,
		team = teamSnapshot(state),
	})
end

local function roll(power: number, multiplier: number): (number, boolean)
	local crit = math.random() < Config.CRIT_CHANCE
	local damage = power * multiplier * (0.9 + math.random() * 0.2) * (if crit then Config.CRIT_MULTIPLIER else 1)
	return math.max(1, math.floor(damage)), crit
end

local function gainEnergy(dragon, amount: number)
	dragon.energy = math.min(Config.ENERGY_MAX, dragon.energy + amount)
end

local function firstTarget(state)
	for _, enemy in state.enemies do
		if enemy.hp > 0 and state.time >= enemy.targetableAt then
			return enemy
		end
	end
	return nil
end

local function addXp(player: Player, state, amount: number)
	state.data.xp += amount
	local leveled = false
	while state.data.xp >= Config.xpToNext(state.data.level) do
		state.data.xp -= Config.xpToNext(state.data.level)
		state.data.level += 1
		leveled = true
	end
	if leveled then
		for i, d in state.team do
			local stats = Config.dragonStats(i, state.data.level)
			if d.hp > 0 then
				d.hp = math.min(stats.maxHp, d.hp + stats.maxHp - d.maxHp)
			end
			d.maxHp = stats.maxHp
			d.power = stats.power
		end
		remote:FireClient(player, "LevelUp", { level = state.data.level, team = teamSnapshot(state) })
	end
end

local function checkKill(player: Player, state, enemy)
	if enemy.hp > 0 or enemy.dead then
		return
	end
	enemy.dead = true
	local gold = Config.enemyGold(state.data.wave, enemy.kind)
	state.data.gold += gold
	addXp(player, state, Config.enemyXp(state.data.wave, enemy.kind))
	publishStats(player, state)
	remote:FireClient(player, "EnemyDied", { id = enemy.id, gold = gold })
end

local function useUltimate(player: Player, state, index: number): boolean
	local dragon = state.team[index]
	if not dragon or dragon.hp <= 0 or dragon.energy < Config.ENERGY_MAX then
		return false
	end
	local ultimate = Config.Team[index].ultimate

	local targets = {}
	if ultimate.target == "Single" then
		local target = firstTarget(state)
		if target then
			targets = { target }
		end
	else
		for _, enemy in state.enemies do
			if enemy.hp > 0 and state.time >= enemy.targetableAt then
				table.insert(targets, enemy)
			end
		end
	end
	if #targets == 0 and not ultimate.heal then
		return false -- nothing to hit yet; keep the energy
	end

	dragon.energy = 0
	local heals
	if ultimate.heal then
		heals = {}
		for i, member in state.team do
			if member.hp > 0 then
				member.hp = math.min(member.maxHp, member.hp + math.floor(member.maxHp * ultimate.heal))
			end
			heals[i] = member.hp
		end
	end

	local hits = {}
	for _, enemy in targets do
		local damage, crit = roll(dragon.power, ultimate.multiplier)
		enemy.hp = math.max(0, enemy.hp - damage)
		table.insert(hits, { id = enemy.id, damage = damage, crit = crit, hp = enemy.hp, maxHp = enemy.maxHp })
	end

	remote:FireClient(player, "Ultimate", { dragon = index, hits = hits, heals = heals })
	for _, enemy in targets do
		checkKill(player, state, enemy)
	end
	return true
end

local function frontDragon(state): number?
	for i, d in state.team do
		if d.hp > 0 then
			return i
		end
	end
	return nil
end

local EPSILON = 1e-6

-- Next time an attack is due. Adding to the old due time keeps the leftover, so
-- attack rates come out exact; a fighter that sat idle (no target) restarts now.
local function nextDue(due: number, interval: number, now: number): number
	local nextTime = due + interval
	if nextTime < now then
		nextTime = now
	end
	return nextTime
end

local function step(player: Player, state)
	if state.paused then
		return
	end
	state.time += TICK -- game speed is applied by the loop, which runs more steps
	local now = state.time

	if state.restUntil then
		if now >= state.restUntil then
			startWave(player, state)
		end
		return
	end

	-- Ultimates the player tapped while nothing could be hit.
	if state.pendingUltimates then
		for i in state.pendingUltimates do
			local d = state.team[i]
			if not d or d.hp <= 0 or d.energy < Config.ENERGY_MAX then
				state.pendingUltimates[i] = nil
			elseif useUltimate(player, state, i) then
				state.pendingUltimates[i] = nil
			end
		end
	end

	-- Dragons act.
	for i, d in state.team do
		if d.hp > 0 and now + EPSILON >= d.nextAttack then
			if state.auto and d.energy >= Config.ENERGY_MAX and useUltimate(player, state, i) then
				d.nextAttack = nextDue(d.nextAttack, Config.Team[i].attackInterval, now)
			else
				local target = firstTarget(state)
				if target then
					d.nextAttack = nextDue(d.nextAttack, Config.Team[i].attackInterval, now)
					local damage, crit = roll(d.power, 1)
					target.hp = math.max(0, target.hp - damage)
					gainEnergy(d, Config.ENERGY_PER_ATTACK)
					remote:FireClient(player, "Hit", {
						dragon = i,
						id = target.id,
						damage = damage,
						crit = crit,
						hp = target.hp,
						maxHp = target.maxHp,
						energy = d.energy,
					})
					checkKill(player, state, target)
				end
			end
		end
	end

	-- Enemies act: each one hits the front-most dragon still standing.
	local front = frontDragon(state)
	local anyAlive = false
	for _, enemy in state.enemies do
		if enemy.hp > 0 then
			anyAlive = true
			if front and now + EPSILON >= enemy.nextAttack then
				enemy.nextAttack = nextDue(enemy.nextAttack, Config.Enemy.attackInterval, now)
				local d = state.team[front]
				local damage = Config.enemyDamage(state.data.wave, enemy.kind)
				d.hp = math.max(0, d.hp - damage)
				gainEnergy(d, Config.ENERGY_PER_HIT_TAKEN)
				remote:FireClient(player, "DragonHit", {
					dragon = front,
					id = enemy.id,
					damage = damage,
					hp = d.hp,
					maxHp = d.maxHp,
					energy = d.energy,
				})
				if d.hp == 0 then
					front = frontDragon(state)
				end
			end
		end
	end

	if not front then
		-- Whole squad fainted: drop back one wave, level up a bit, try again.
		state.data.wave = math.max(1, state.data.wave - 1)
		state.restUntil = now + Config.KO_PAUSE
		publishStats(player, state)
		remote:FireClient(player, "TeamDown", { wave = state.data.wave })
	elseif not anyAlive then
		local bonus = Config.waveBonusGold(state.data.wave)
		state.data.gold += bonus
		state.data.wave += 1
		state.data.bestWave = math.max(state.data.bestWave, state.data.wave)
		state.restUntil = now + Config.WAVE_BREAK
		publishStats(player, state)
		remote:FireClient(player, "WaveCleared", { gold = bonus, nextWave = state.data.wave })
	end
end

remote.OnServerEvent:Connect(function(player: Player, kind, value)
	-- Request budget: REQUEST_RATE a second. Ultimates skip it so two quick taps
	-- both count; they can't be spammed anyway, since each needs a full energy bar.
	if kind ~= "Ultimate" then
		local t = os.clock()
		local bucket = lastRequest[player]
		if not bucket then
			bucket = { tokens = REQUEST_BURST, at = t }
			lastRequest[player] = bucket
		end
		bucket.tokens = math.min(REQUEST_BURST, bucket.tokens + (t - bucket.at) * REQUEST_RATE)
		bucket.at = t
		if bucket.tokens < 1 then
			return
		end
		bucket.tokens -= 1
	end

	local state = states[player]
	if kind == "Ready" then
		-- The client says "Ready" once its UI is listening, so no early events are lost.
		if state or starting[player] then
			return
		end
		starting[player] = true
		task.spawn(function()
			local data = DataService.waitForData(player)
			starting[player] = nil
			if not data or states[player] then
				return
			end
			local speed = data.settings.speed
			local newState = {
				data = data, -- the live save: level, xp, gold, wave and bestWave are read and written here
				time = 0,
				speed = if table.find(Config.SPEEDS, speed) then speed else 1,
				auto = data.settings.auto ~= false,
				paused = false,
			}
			states[player] = newState
			startWave(player, newState)
			sendControls(player, newState)
			local offline = data.pendingOffline
			if offline and offline.gold > 0 then
				remote:FireClient(player, "OfflineEarnings", offline)
			end
		end)
		return
	end
	if not state then
		return
	end

	if kind == "SetSpeed" then
		if typeof(value) == "number" and table.find(Config.SPEEDS, value) then
			state.speed = value
		end
	elseif kind == "SetAuto" then
		if typeof(value) == "boolean" then
			state.auto = value
		end
	elseif kind == "SetPaused" then
		if typeof(value) == "boolean" then
			state.paused = value
		end
	elseif kind == "Ultimate" then
		if typeof(value) == "number" and state.team[value] and not state.paused then
			-- Fire now if possible; otherwise remember the tap and fire as soon as
			-- there is something to hit, so a quick second tap is never lost.
			if state.restUntil or not useUltimate(player, state, value) then
				local dragon = state.team[value]
				if dragon.hp > 0 and dragon.energy >= Config.ENERGY_MAX then
					state.pendingUltimates = state.pendingUltimates or {}
					state.pendingUltimates[value] = true
				end
			end
		end
		return
	else
		return
	end
	local data = DataService.getData(player)
	if data then
		data.settings.speed = state.speed
		data.settings.auto = state.auto
	end
	sendControls(player, state)
end)

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
	lastRequest[player] = nil
	starting[player] = nil
	owed[player] = nil
end)

-- Fixed 0.1 s game steps. Real time that passed (times the game speed) is owed
-- and paid in whole steps, so a lagging server or 2x speed keeps exact timing.
-- Each player's step is isolated: one error never stops anyone else's fight.
while true do
	local dt = task.wait(TICK)
	for player, state in states do
		if not player.Parent then
			continue
		end
		local due = (owed[player] or 0) + math.min(dt, 2) * state.speed
		local steps = 0
		while due >= TICK - EPSILON and steps < MAX_STEPS_PER_LOOP do
			due -= TICK
			steps += 1
			local ok, err = xpcall(step, debug.traceback, player, state)
			if not ok then
				warn("[CombatService] fight step failed for", player.Name, err)
				break
			end
		end
		if steps >= MAX_STEPS_PER_LOOP then
			due = 0 -- too far behind: drop the rest instead of spiralling
		end
		owed[player] = math.max(0, due)
	end
end
