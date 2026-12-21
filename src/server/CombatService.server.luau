--!strict
-- Server-authoritative wave combat. The server decides every hit, kill, reward and
-- level; the client only animates the events it receives.
-- Progress is not saved yet (saving comes with the data step in the build order).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig"))

-- The game is drawn in 2D UI, so players don't need a 3D character.
Players.CharacterAutoLoads = false

local remote = Instance.new("RemoteEvent")
remote.Name = "CombatEvent"
remote.Parent = ReplicatedStorage

local TICK = 0.1
local states = {}

local function publishStats(player: Player, state)
	player:SetAttribute("Level", state.level)
	player:SetAttribute("XP", state.xp)
	player:SetAttribute("XPNeeded", Config.xpToNext(state.level))
	player:SetAttribute("Gold", state.gold)
	player:SetAttribute("Wave", state.wave)
	player:SetAttribute("BestWave", state.bestWave)
end

local function startWave(player: Player, state, now: number)
	local enemies, sent = {}, {}
	local hp = Config.enemyHp(state.wave)
	local e = Config.Enemy
	for i = 1, Config.enemyCount(state.wave) do
		local spawnIn = (i - 1) * e.spacing
		enemies[i] = {
			id = i,
			hp = hp,
			maxHp = hp,
			targetableAt = now + spawnIn + e.targetableAfter,
			nextAttack = now + spawnIn + e.walkTime,
		}
		sent[i] = { id = i, maxHp = hp, spawnIn = spawnIn, walkTime = e.walkTime }
	end

	state.enemies = enemies
	state.dragon = Config.dragonStats(state.level)
	state.dragonHp = state.dragon.maxHp
	state.nextDragonAttack = now + 0.5
	state.restUntil = nil

	publishStats(player, state)
	remote:FireClient(player, "WaveStart", {
		wave = state.wave,
		enemies = sent,
		dragonHp = state.dragonHp,
		dragonMaxHp = state.dragon.maxHp,
	})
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
		local oldMax = state.dragon.maxHp
		state.dragon = Config.dragonStats(state.level)
		state.dragonHp = math.min(state.dragon.maxHp, state.dragonHp + state.dragon.maxHp - oldMax)
		remote:FireClient(player, "LevelUp", {
			level = state.level,
			dragonHp = state.dragonHp,
			dragonMaxHp = state.dragon.maxHp,
		})
	end
end

local function dragonAttack(player: Player, state, now: number)
	local target
	for _, enemy in state.enemies do
		if enemy.hp > 0 and now >= enemy.targetableAt then
			target = enemy
			break
		end
	end
	if not target then
		return
	end
	state.nextDragonAttack = now + Config.Dragon.attackInterval

	local d = Config.Dragon
	local crit = math.random() < d.critChance
	local damage = state.dragon.power * (0.9 + math.random() * 0.2) * (if crit then d.critMultiplier else 1)
	damage = math.max(1, math.floor(damage))
	target.hp = math.max(0, target.hp - damage)
	remote:FireClient(player, "Hit", {
		id = target.id,
		damage = damage,
		crit = crit,
		hp = target.hp,
		maxHp = target.maxHp,
	})

	if target.hp == 0 then
		local gold = Config.enemyGold(state.wave)
		state.gold += gold
		addXp(player, state, Config.enemyXp(state.wave))
		publishStats(player, state)
		remote:FireClient(player, "EnemyDied", { id = target.id, gold = gold })
	end
end

local function step(player: Player, state, now: number)
	if state.restUntil then
		if now >= state.restUntil then
			startWave(player, state, now)
		end
		return
	end

	if now >= state.nextDragonAttack then
		dragonAttack(player, state, now)
	end

	local anyAlive = false
	for _, enemy in state.enemies do
		if enemy.hp > 0 then
			anyAlive = true
			if now >= enemy.nextAttack then
				enemy.nextAttack = now + Config.Enemy.attackInterval
				local damage = Config.enemyDamage(state.wave)
				state.dragonHp = math.max(0, state.dragonHp - damage)
				remote:FireClient(player, "DragonHit", {
					damage = damage,
					hp = state.dragonHp,
					maxHp = state.dragon.maxHp,
				})
			end
		end
	end

	if state.dragonHp == 0 then
		-- Fainted: drop back one wave, get some XP in, and try again.
		state.wave = math.max(1, state.wave - 1)
		state.restUntil = now + Config.KO_PAUSE
		publishStats(player, state)
		remote:FireClient(player, "DragonDown", { wave = state.wave })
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

-- The client says "Ready" once its UI is listening, so no early events are lost.
remote.OnServerEvent:Connect(function(player: Player, kind)
	if kind ~= "Ready" or states[player] then
		return
	end
	local state = { level = 1, xp = 0, gold = 0, wave = 1, bestWave = 1 }
	states[player] = state
	startWave(player, state, os.clock())
end)

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)

while true do
	task.wait(TICK)
	local now = os.clock()
	for player, state in states do
		if player.Parent then
			step(player, state, now)
		end
	end
end
