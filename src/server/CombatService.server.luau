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
local REQUEST_COOLDOWN = 0.1
local states: { [Player]: any } = {}
local lastRequest: { [Player]: number } = {}
local starting: { [Player]: boolean } = {}

local PERSISTED = { "level", "xp", "gold", "wave", "bestWave" }

-- Shows progress to the client (attributes) and copies it into the save.
local function publishStats(player: Player, state)
	player:SetAttribute("Level", state.level)
	player:SetAttribute("XP", state.xp)
	player:SetAttribute("XPNeeded", Config.xpToNext(state.level))
	player:SetAttribute("Gold", state.gold)
	player:SetAttribute("Wave", state.wave)
	player:SetAttribute("BestWave", state.bestWave)
	local data = DataService.getData(player)
	if data then
		for _, key in PERSISTED do
			data[key] = state[key]
		end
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
		local stats = Config.dragonStats(i, state.level)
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
	if Config.isBossWave(state.wave) then
		kinds = { "SlimeKing" }
	else
		for i = 1, Config.enemyCount(state.wave) do
			kinds[i] = if math.random() < e.batChance then "Bat" else "Slime"
		end
	end

	local enemies, sent = {}, {}
	for i, kind in kinds do
		local hp = Config.enemyHp(state.wave, kind)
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
		wave = state.wave,
		boss = Config.isBossWave(state.wave),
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
	state.xp += amount
	local leveled = false
	while state.xp >= Config.xpToNext(state.level) do
		state.xp -= Config.xpToNext(state.level)
		state.level += 1
		leveled = true
	end
	if leveled then
		for i, d in state.team do
			local stats = Config.dragonStats(i, state.level)
			if d.hp > 0 then
				d.hp = math.min(stats.maxHp, d.hp + stats.maxHp - d.maxHp)
			end
			d.maxHp = stats.maxHp
			d.power = stats.power
		end
		remote:FireClient(player, "LevelUp", { level = state.level, team = teamSnapshot(state) })
	end
end

local function checkKill(player: Player, state, enemy)
	if enemy.hp > 0 or enemy.dead then
		return
	end
	enemy.dead = true
	local gold = Config.enemyGold(state.wave, enemy.kind)
	state.gold += gold
	addXp(player, state, Config.enemyXp(state.wave, enemy.kind))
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

local function step(player: Player, state)
	if state.paused then
		return
	end
	state.time += TICK * state.speed
	local now = state.time

	if state.restUntil then
		if now >= state.restUntil then
			startWave(player, state)
		end
		return
	end

	-- Dragons act.
	for i, d in state.team do
		if d.hp > 0 and now >= d.nextAttack then
			if state.auto and d.energy >= Config.ENERGY_MAX and useUltimate(player, state, i) then
				d.nextAttack = now + Config.Team[i].attackInterval
			else
				local target = firstTarget(state)
				if target then
					d.nextAttack = now + Config.Team[i].attackInterval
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
			if front and now >= enemy.nextAttack then
				enemy.nextAttack = now + Config.Enemy.attackInterval
				local d = state.team[front]
				local damage = Config.enemyDamage(state.wave, enemy.kind)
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
		state.wave = math.max(1, state.wave - 1)
		state.restUntil = now + Config.KO_PAUSE
		publishStats(player, state)
		remote:FireClient(player, "TeamDown", { wave = state.wave })
	elseif not anyAlive then
		local bonus = Config.waveBonusGold(state.wave)
		state.gold += bonus
		state.wave += 1
		state.bestWave = math.max(state.bestWave, state.wave)
		state.restUntil = now + Config.WAVE_BREAK
		publishStats(player, state)
		remote:FireClient(player, "WaveCleared", { gold = bonus, nextWave = state.wave })
	end
end

remote.OnServerEvent:Connect(function(player: Player, kind, value)
	local t = os.clock()
	if lastRequest[player] and t - lastRequest[player] < REQUEST_COOLDOWN then
		return
	end
	lastRequest[player] = t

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
				level = data.level,
				xp = data.xp,
				gold = data.gold,
				wave = data.wave,
				bestWave = data.bestWave,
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
		if typeof(value) == "number" and state.team[value] and not state.restUntil and not state.paused then
			useUltimate(player, state, value)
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
end)

while true do
	task.wait(TICK)
	for player, state in states do
		if player.Parent then
			step(player, state)
		end
	end
end
