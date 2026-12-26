--!strict
-- Server-authoritative squad combat. The server decides every hit, ultimate, kill,
-- reward, drop and level; the client only animates the events it receives and sends
-- requests (speed, auto, pause, manual ultimate) that the server validates.
--
-- The squad is the player's own dragons (Dragons/Roster); waves, mobs and bosses come
-- from Config/Waves, Enemies and Bosses. Progress is read and written straight in the
-- player's save (DataService), so nothing here can overwrite what purchases change.
-- Event payloads: docs/production/handoffs/logic.md.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("CombatConfig"))
local ConfigFolder = Shared:WaitForChild("Config")
local Dragons = require(ConfigFolder:WaitForChild("Dragons"))
local Waves = require(ConfigFolder:WaitForChild("Waves"))
local Bosses = require(ConfigFolder:WaitForChild("Bosses"))
local DataService = require(script.Parent:WaitForChild("Data"):WaitForChild("DataService"))
local GearService = require(script.Parent:WaitForChild("Gear"):WaitForChild("GearService"))
local PetService = require(script.Parent:WaitForChild("Pets"):WaitForChild("PetService"))
local DailyService = require(script.Parent:WaitForChild("Daily"):WaitForChild("DailyService"))
local TutorialService = require(script.Parent:WaitForChild("Tutorial"):WaitForChild("TutorialService"))
local FightEnd = require(script.Parent:WaitForChild("Combat"):WaitForChild("FightEnd"))
local Roster = require(script.Parent:WaitForChild("Dragons"):WaitForChild("Roster"))
local WorldBossService = require(script.Parent:WaitForChild("WorldBoss"):WaitForChild("WorldBossService"))
local WorldBoss = require(ConfigFolder:WaitForChild("WorldBoss"))
local FriendsService = require(script.Parent:WaitForChild("Social"):WaitForChild("FriendsService"))

-- The game is drawn in 2D UI, so players don't need a 3D character.
Players.CharacterAutoLoads = false

local remote = Instance.new("RemoteEvent")
remote.Name = "CombatEvent"
remote.Parent = ReplicatedStorage

local TICK = 0.1
local EPSILON = 1e-6
local REQUEST_BURST = 1
local REQUEST_RATE = 10 -- per second
local MAX_STEPS_PER_LOOP = 20 -- catch-up cap after a long server hitch
local HATCH_CHECK_EVERY = 1 -- seconds of real time

-- What a fight keeps in memory. Saved progress is in `data` (DataService).
type Effect = { kind: string, untilT: number, amount: number?, perTick: number?, nextTick: number? }
type Stats = {
	maxHp: number,
	power: number,
	interval: number,
	critChance: number,
	critMultiplier: number,
	energyGain: number,
	defense: number,
	bossDamage: number,
	bossGuard: number,
	actives: { any },
}
type Fighter = Stats & {
	uid: string,
	id: string,
	def: any, -- Dragons.List entry
	role: string,
	skill: any, -- Config.RoleSkills entry, or the dragon's own `special`
	hp: number,
	energy: number,
	shield: number,
	shieldUntil: number,
	nextAttack: number,
	skillReady: number,
	tauntUntil: number,
	effects: { Effect },
	gearReady: { [string]: number },
	now: number?,
	weaken: number?,
	slow: number?,
	stunImmuneUntil: number?,
}
type Enemy = {
	id: number,
	kind: string,
	info: any, -- Config.enemyInfo
	hp: number,
	maxHp: number,
	targetableAt: number,
	arriveAt: number,
	nextAttack: number,
	skillReady: { [any]: number },
	windingUp: { skill: any, landAt: number }?,
	dead: boolean?,
}
type State = {
	data: any, -- the live save
	goldMultiplier: number?, -- pass Gold bonus (VIP), read at every wave start
	time: number,
	speed: number,
	auto: boolean,
	paused: boolean,
	team: { Fighter },
	enemies: { Enemy },
	special: any, -- { kind = "rush" | "secret" | "worldBoss", ... } during a special fight
	bossId: string?,
	curve: number?,
	goldFind: number?,
	restUntil: number?,
	farmUntilLevel: number?,
	retryWave: number?, -- the wave lost on, while farming the one before it
	retryIn: number?, -- at the level cap: cleared waves left before the lost wave is tried again (BUG-067)
	pendingUltimates: { [number]: boolean }?,
}

local states: { [Player]: State } = {}
local lastRequest: { [Player]: { tokens: number, at: number } } = {}
local owed: { [Player]: number } = {} -- game seconds not yet simulated
local starting: { [Player]: boolean } = {}
local playerOf: { [any]: Player } = setmetatable({}, { __mode = "k" }) :: any -- save table -> its player

local function curveWave(data: any): number
	return Config.curveWave(data.world or 1, data.wave)
end

-- Shows progress to the client. Progress itself lives in the save table (state.data).
local function publishStats(player: Player, state: State)
	local data = state.data
	player:SetAttribute("Level", data.level)
	player:SetAttribute("XP", data.xp)
	player:SetAttribute("XPNeeded", Config.xpToNext(data.level))
	player:SetAttribute("Gold", data.gold)
	player:SetAttribute("World", data.world or 1)
	player:SetAttribute("Wave", data.wave)
	player:SetAttribute("BestWave", (data.bestByWorld or {})[tostring(data.world or 1)] or data.wave)
	player:SetAttribute("WorldsOpened", data.worldsOpened or 1)
	if player:GetAttribute("Gems") == nil then
		player:SetAttribute("Gems", 0) -- monetization owns gems and overwrites this
	end
end

local function teamSnapshot(state: State)
	local snapshot = {}
	for i, d in state.team do
		local level = Roster.levelOf(state.data, d.uid)
		local stage = Config.evolutionOf(level) -- each dragon grows on its own level
		snapshot[i] = {
			uid = d.uid,
			id = d.id,
			level = level,
			stage = stage.name, -- evolution stage (design doc 4.4)
			tier = Config.mergeTier(state.data.dragons[d.uid] and state.data.dragons[d.uid].tier), -- merge look (Golden, Diamond, Rainbow)
			size = stage.size, -- sprite scale for that stage
			hp = d.hp,
			maxHp = d.maxHp,
			energy = d.energy,
			shield = d.shield,
		}
	end
	return snapshot
end

-- The fastest speed this player may use: 3x once world 3 is open or with the pass.
local monetization: any = nil
local function maxSpeed(player: Player, data: any): number
	if (data.worldsOpened or 1) >= Config.SPEED3_WORLD then
		return 3
	end
	if monetization == nil then
		local folder = script.Parent:FindFirstChild("Monetization")
		local module = folder and folder:FindFirstChild("MonetizationService")
		monetization = if module then (require :: any)(module) else false
	end
	if monetization then
		local ok, value = pcall(monetization.passEffect, player, "maxSpeed", 2)
		if ok and type(value) == "number" then
			return math.clamp(value, 2, 3)
		end
	end
	return 2
end

-- Pass Gold bonus (VIP: +10%), read again at every wave, so a pass bought mid-session
-- counts from the next wave.
local function goldMultiplier(player: Player?): number
	if not player then
		return 1
	end
	if monetization == nil then
		local folder = script.Parent:FindFirstChild("Monetization")
		local module = folder and folder:FindFirstChild("MonetizationService")
		monetization = if module then (require :: any)(module) else false
	end
	if monetization then
		local ok, value = pcall(monetization.passEffect, player, "goldMultiplier", 1)
		if ok and type(value) == "number" and value >= 1 then
			return value
		end
	end
	return 1
end

local function sendControls(player: Player, state: State)
	remote:FireClient(player, "Controls", {
		speed = state.speed,
		auto = state.auto,
		paused = state.paused,
		maxSpeed = maxSpeed(player, state.data), -- the speed button cycles 1x up to this
		-- After a loss: the squad replays the wave before `wave` until the player reaches
		-- `atLevel`, then tries again. `boss` says whether that wave is a boss. nil = not
		-- farming. The HUD shows it by the wave plate with a "Try now" button (RetryNow).
		retry = if (state.farmUntilLevel or state.retryIn) and state.retryWave
			then {
				wave = state.retryWave,
				atLevel = state.farmUntilLevel, -- nil at the level cap: then afterWaves says when
				afterWaves = if state.farmUntilLevel then nil else state.retryIn,
				boss = Waves.bossFor(state.data.world or 1, state.retryWave, not state.data.counters.tutorialBossDone) ~= nil,
			}
			else nil,
	})
end

local MAX_DEFENSE = 0.6

-- A dragon's fighting numbers: level, stars and equipped gear (design doc 4 and 5).
local function memberStats(data: any, uid: string, id: string)
	local dragon = data.dragons[uid]
	local stats = Config.dragonStats(id, Roster.levelOf(data, uid), dragon and dragon.stars or 0, dragon and dragon.tier)
	local gear = GearService.totalsFor(data, uid)
	local pets = PetService.buffs(data) -- squad-wide multipliers
	local friends = 1 + FriendsService.boost(playerOf[data]) -- +10% a friend in the server
	return {
		maxHp = math.floor(stats.maxHp * (1 + gear.Health)),
		power = stats.power * (1 + gear.Power) * pets.Power * friends,
		interval = Dragons.List[id].attackInterval / ((1 + gear.AttackSpeed) * pets.AttackSpeed),
		critChance = Config.CRIT_CHANCE + gear.CritChance,
		critMultiplier = Config.CRIT_MULTIPLIER + gear.CritDamage,
		energyGain = 1 + gear.Energy,
		defense = math.min(MAX_DEFENSE, gear.Defense),
		bossDamage = gear.BossDamage or 0,
		bossGuard = math.min(MAX_DEFENSE, gear.BossGuard or 0),
		actives = GearService.activesFor(data, uid),
	}
end

local function applyStats(d: Fighter, s: Stats)
	d.maxHp = s.maxHp
	d.power = s.power
	d.interval = s.interval
	d.critChance = s.critChance
	d.critMultiplier = s.critMultiplier
	d.energyGain = s.energyGain
	d.defense = s.defense
	d.bossDamage = s.bossDamage
	d.bossGuard = s.bossGuard
	-- Gear attack timers live in d.gearReady (kept across waves and level-ups).
	d.gearReady = d.gearReady or {}
	for _, active in s.actives do
		local key = active.slot
		d.gearReady[key] = d.gearReady[key] or ((d.now or 0) + active.cooldown)
		active.readyAt = d.gearReady[key]
	end
	d.actives = s.actives
end

-- Fresh HP each wave from the saved squad; energy carries over between waves.
local function buildTeam(state: State)
	local data = state.data
	local energyByUid, gearReadyByUid = {}, {}
	for _, d in (state.team or {}) :: { Fighter } do
		energyByUid[d.uid] = d.energy
		gearReadyByUid[d.uid] = d.gearReady
	end
	local team = {}
	for i, member in Roster.squad(data) do
		local d: any = {
			uid = member.uid,
			id = member.id,
			def = Dragons.List[member.id],
			energy = energyByUid[member.uid] or 0,
			shield = 0,
			shieldUntil = 0,
			nextAttack = state.time + 0.3 + i * 0.15,
			now = state.time, -- used once, to start gear attack timers
			role = Dragons.List[member.id].role,
			skill = (Dragons.List[member.id] :: any).special or Config.RoleSkills[Dragons.List[member.id].role],
			skillReady = state.time + Config.SKILL_FIRST_DELAY + i * 0.5,
			effects = {},
			tauntUntil = 0,
			gearReady = gearReadyByUid[member.uid],
		}
		applyStats(d, memberStats(data, member.uid, member.id))
		d.hp = d.maxHp
		team[i] = d
	end
	state.team = team
	state.goldFind = GearService.squadFind(data)
end

local function startWave(player: Player, state: State)
	local data = state.data
	local now = state.time
	local world = data.world or 1
	local tutorial = not data.counters.tutorialBossDone
	local special = state.special
	local bossId, curve
	if special and special.kind == "rush" then
		-- Boss Rush: past world bosses back to back, strength from the enemies chat's
		-- rule in Waves.rushCurve (BUG-054).
		bossId = special.list[special.index]
		curve = Waves.rushCurve(bossId, special.index, #special.list, data.bestWave or 1)
	elseif special and special.kind == "secret" then
		-- Always at its own strength (Waves.secretCurve), never at the player's higher wave,
		-- where it can't be beaten (BUG-053).
		bossId = special.bossId
		curve = Waves.secretCurve(bossId)
	elseif special and special.kind == "worldBoss" then
		-- Server world boss: at the player's best wave, so every player can reach every rank.
		bossId = special.bossId
		curve = math.max(curveWave(data), data.bestWave or 1)
	else
		bossId = Waves.bossFor(world, data.wave, tutorial)
		curve = curveWave(data)
	end
	state.curve = curve
	local kinds: { string } = if bossId then { bossId } else Waves.mobsFor(world, data.wave, Config.enemyCount(data.wave), math.random)

	local enemies, sent = {}, {}
	for i, kind in kinds do
		local info = Config.enemyInfo(kind)
		local hp = Config.enemyHp(curve, kind)
		if special and special.kind == "worldBoss" then
			hp *= WorldBoss.HP_MULTIPLIER
		end
		local spawnIn = (i - 1) * Config.SPAWN_SPACING
		local arriveAt = now + spawnIn + info.walkTime
		local enemy = {
			id = i,
			kind = kind,
			info = info,
			hp = hp,
			maxHp = hp,
			targetableAt = now + spawnIn + Config.TARGETABLE_AFTER,
			nextAttack = arriveAt,
			arriveAt = arriveAt,
			skillReady = {},
		}
		for s, skill in info.skills or {} do
			-- `start` (optional): seconds after arriving before the first use.
			enemy.skillReady[s] = arriveAt + ((skill :: any).start or skill.cooldown)
		end
		enemies[i] = enemy
		-- The client animates in real seconds, so scale by the game speed.
		sent[i] = {
			id = i,
			kind = kind,
			name = info.name,
			title = info.title,
			tier = info.tier,
			role = info.role,
			element = info.element,
			sprite = info.sprite,
			flying = info.flying,
			maxHp = hp,
			spawnIn = spawnIn / state.speed,
			walkTime = info.walkTime / state.speed,
		}
	end

	state.enemies = enemies
	state.bossId = bossId
	if special and special.kind == "worldBoss" then
		-- The clock starts when the boss arrives.
		special.endsAt = enemies[1].arriveAt + WorldBoss.FIGHT_SECONDS
	end
	buildTeam(state)
	state.goldMultiplier = goldMultiplier(player)
	state.restUntil = nil
	publishStats(player, state)
	remote:FireClient(player, "WaveStart", {
		world = world,
		wave = data.wave,
		boss = bossId ~= nil,
		bossTier = if bossId then enemies[1].info.tier else nil,
		mode = if special then special.kind else nil, -- "rush", "secret" or "worldBoss"
		fightSeconds = if special and special.kind == "worldBoss" then WorldBoss.FIGHT_SECONDS / state.speed else nil,
		rushStage = if special and special.kind == "rush" then special.index else nil,
		rushTotal = if special and special.kind == "rush" then #special.list else nil,
		lineupName = if special then nil else Waves.lineupName(world, data.wave), -- "Dewblob Parade" for the banner, or nil
		enemies = sent,
		team = teamSnapshot(state),
	})
end

local function rollWith(power: number, multiplier: number, critChance: number, critMultiplier: number): (number, boolean)
	local crit = math.random() < critChance
	local damage = power * multiplier * (0.9 + math.random() * 0.2) * (if crit then critMultiplier else 1)
	return math.max(1, math.floor(damage)), crit
end

local function gainEnergy(dragon: Fighter, amount: number)
	dragon.energy = math.min(Config.ENERGY_MAX, dragon.energy + amount * (dragon.energyGain or 1))
end

local function targetable(state: State): { Enemy }
	local list = {}
	for _, enemy in state.enemies do
		if enemy.hp > 0 and state.time >= enemy.targetableAt then
			table.insert(list, enemy)
		end
	end
	return list
end

local function firstTarget(state: State): Enemy?
	for _, enemy in state.enemies do
		if enemy.hp > 0 and state.time >= enemy.targetableAt then
			return enemy
		end
	end
	return nil
end

-- Damage a dragon deals to an enemy, with the element wheel (design doc 4.2).
local function hitEnemy(dragon: Fighter, enemy: Enemy, multiplier: number): (number, boolean, number)
	local element = Dragons.elementMultiplier(dragon.def.element, enemy.info.element)
	local vsBoss = if enemy.info.tier then 1 + (dragon.bossDamage or 0) else 1
	vsBoss *= 1 - (dragon.weaken or 0) -- Weaken from enemy effects
	local damage, crit = rollWith(dragon.power * element * vsBoss, multiplier, dragon.critChance, dragon.critMultiplier)
	enemy.hp = math.max(0, enemy.hp - damage)
	return damage, crit, element
end

local function addXp(player: Player, state: State, amount: number)
	local data = state.data
	local cap = Config.levelCap(data.worldsOpened or 1)
	if data.level >= cap then
		return
	end
	data.xp += amount
	local leveled = false
	while data.level < cap and data.xp >= Config.xpToNext(data.level) do
		data.xp -= Config.xpToNext(data.level)
		data.level += 1
		leveled = true
	end
	if data.level >= cap then
		data.xp = 0
	end
	if leveled then
		-- The player level only raises the cap; dragons get stronger with Gold.
		remote:FireClient(player, "LevelUp", { level = data.level, team = teamSnapshot(state) })
		task.defer(Roster.push, player) -- the cap and level costs on the dragon cards
	end
end

-- A dragon bought a level with Gold: refresh its stats mid-fight, tell the client,
-- and end the after-a-loss farming (the squad is stronger now).
local function onDragonsLevelled(player: Player, changes: any)
	local state = states[player]
	if not state then
		return
	end
	local data = state.data
	for _, d in (state.team or {}) :: { Fighter } do
		local stats = memberStats(data, d.uid, d.id)
		if d.hp > 0 then
			d.hp = math.min(stats.maxHp, d.hp + stats.maxHp - d.maxHp)
		end
		applyStats(d, stats)
	end
	if state.farmUntilLevel or state.retryIn then
		state.farmUntilLevel, state.retryWave, state.retryIn = nil, nil, nil
		sendControls(player, state) -- stronger now: the next cleared wave goes on
	end
	publishStats(player, state)
	remote:FireClient(player, "DragonLevel", { changes = changes, team = teamSnapshot(state) })
	for _, change in changes do
		local before = Config.evolutionOf(change.from)
		local after = Config.evolutionOf(change.to)
		if after.name ~= before.name then
			remote:FireClient(player, "Evolved", { uid = change.uid, stage = after.name, from = before.name, size = after.size, level = change.to })
		end
	end
end
Roster.onLevelled(onDragonsLevelled)

local function checkKill(player: Player, state: State, enemy: Enemy)
	if enemy.hp > 0 or enemy.dead then
		return
	end
	enemy.dead = true
	local data = state.data
	-- The key fight's boss is down: the key is spent before any drop is paid. (A tapped
	-- ultimate kills outside the fight step; clearing the mark only there let a player
	-- pause, leave and get the key back while keeping the drops.) Only a key fight sets
	-- the mark, so a Secret boss met any other way never touches it.
	local special = state.special
	if special and special.kind == "secret" and special.fromKey and enemy.info.tier == "Secret" then
		data.counters.secretKeyInFight = nil
	end
	if state.special and state.special.kind == "worldBoss" then
		-- The world boss pays by damage rank (WorldBossService), not like a kill.
		remote:FireClient(player, "EnemyDied", { id = enemy.id, gold = 0, drops = {} })
		return
	end
	DailyService.progress(player, "kill", 1)
	if enemy.info.tier then
		DailyService.progress(player, "boss", 1)
	end
	local curve = state.curve or curveWave(data)
	local gold = math.floor(Config.enemyGold(curve, enemy.kind) * (1 + (state.goldFind or 0)) * PetService.buffs(data).Gold * (state.goldMultiplier or 1))
	data.gold += gold
	addXp(player, state, Config.enemyXp(curve, enemy.kind))
	local drops: { any } = Roster.rollKillDrops(player, data.world or 1, enemy.info.tier)
	for _, drop in GearService.rollKillDrops(player, data.world or 1, enemy.info.tier) do
		table.insert(drops, drop)
	end
	if enemy.info.tier == "Secret" then
		-- Secret boss: fragments of the Secret dragon of the same name (design doc 8.2).
		local range = (Waves.BossDrops :: any).Secret.fragments
		if range and Dragons.List[enemy.kind] then
			local count = math.random(range.min, range.max)
			Roster.addFragments(player, enemy.kind, count)
			table.insert(drops, { kind = "fragments", dragonId = enemy.kind, count = count })
		end
	end
	if state.special and state.special.kind == "rush" then
		-- Boss Rush rewards, shown on the results screen.
		local rewards = state.special.rewards
		rewards.gold += gold
		for _, drop in drops do
			table.insert(rewards.drops, drop)
		end
	end
	publishStats(player, state)
	remote:FireClient(player, "EnemyDied", { id = enemy.id, gold = gold, drops = drops })
end

-- (Filled in once the effect helpers exist below.)
local stunCheck: (any, number) -> boolean = function()
	return false
end

-- `manual`: the player tapped it (the tutorial teaches that), not auto.
local function useUltimate(player: Player, state: State, index: number, manual: boolean?): boolean
	local dragon = state.team[index]
	if not dragon or dragon.hp <= 0 or dragon.energy < Config.ENERGY_MAX then
		return false
	end
	if stunCheck(dragon, state.time) then
		return false -- stunned: no ultimates while it lasts
	end
	local ultimate = dragon.def.ultimate
	local enemiesUp = targetable(state)
	if #enemiesUp == 0 then
		return false -- nothing to fight yet; keep the energy
	end

	dragon.energy = 0
	local hits, heals, shields = {}, nil, nil
	if ultimate.target == "Heal" then
		heals = {}
		for i, member in state.team do
			if member.hp > 0 then
				member.hp = math.min(member.maxHp, member.hp + math.floor(member.maxHp * ultimate.multiplier))
			end
			heals[i] = member.hp
		end
	elseif ultimate.target == "Shield" then
		shields = {}
		for i, member in state.team do
			if member.hp > 0 then
				member.shield = math.floor(member.maxHp * ultimate.multiplier)
				member.shieldUntil = state.time + Config.SHIELD_SECONDS
			end
			shields[i] = member.shield
		end
	else
		local targets: { Enemy } = if ultimate.target == "Single" then { enemiesUp[1] } else enemiesUp
		for _, enemy in targets do
			local damage, crit, element = hitEnemy(dragon, enemy, ultimate.multiplier)
			table.insert(hits, { id = enemy.id, damage = damage, crit = crit, hp = enemy.hp, maxHp = enemy.maxHp, element = element })
		end
	end

	DailyService.progress(player, "ultimate", 1)
	TutorialService.ultimateUsed(player, manual)
	remote:FireClient(player, "Ultimate", {
		dragon = index,
		name = ultimate.name,
		target = ultimate.target,
		hits = hits,
		heals = heals,
		shields = shields,
	})
	for _, enemy in state.enemies do
		checkKill(player, state, enemy)
	end
	return true
end

-- A dragon's normal skill (Config.RoleSkills or its own `special`), with a short banner.
local function useSkill(player: Player, state: State, index: number): boolean
	local d = state.team[index]
	local skill = d.skill
	local up = targetable(state)
	if #up == 0 then
		return false
	end
	local hits, heals, shields = {}, nil, nil
	if skill.target == "Heal" then
		local weakest, ratio = nil, math.huge
		for slot, m in state.team do
			if m.hp > 0 and m.hp / m.maxHp < ratio then
				weakest, ratio = slot, m.hp / m.maxHp
			end
		end
		if not weakest or ratio >= 0.95 then
			return false -- nobody needs it yet; keep it ready
		end
		local m = state.team[weakest]
		m.hp = math.min(m.maxHp, m.hp + math.floor(m.maxHp * skill.multiplier))
		heals = { [weakest] = m.hp }
	elseif skill.target == "Taunt" then
		d.tauntUntil = state.time + (skill.seconds or 5)
		d.shield = math.max(d.shield, math.floor(d.maxHp * skill.multiplier))
		d.shieldUntil = d.tauntUntil
		shields = { [index] = d.shield }
	else
		local targets: { Enemy } = if skill.target == "Single" then { up[1] } else up
		for _, enemy in targets do
			local damage, crit, element = hitEnemy(d, enemy, skill.multiplier)
			table.insert(hits, { id = enemy.id, damage = damage, crit = crit, hp = enemy.hp, maxHp = enemy.maxHp, element = element })
		end
	end
	remote:FireClient(player, "Skill", {
		dragon = index,
		name = skill.name,
		target = skill.target,
		hits = hits,
		heals = heals,
		shields = shields,
		taunt = if skill.target == "Taunt" then skill.seconds else nil,
	})
	for _, enemy in state.enemies do
		checkKill(player, state, enemy)
	end
	return true
end

-- A gear attack (Legendary gear and up, design doc 5.4): its own timer, its own banner.
local function useGearSkill(player: Player, state: State, index: number, active: any): boolean
	local dragon = state.team[index]
	local enemiesUp = targetable(state)
	if dragon.hp <= 0 or #enemiesUp == 0 then
		return false
	end
	local hits, shields = {}, nil
	if active.target == "Shield" then
		shields = {}
		for i, member in state.team do
			if member.hp > 0 then
				member.shield = math.max(member.shield, math.floor(member.maxHp * active.multiplier))
				member.shieldUntil = state.time + Config.SHIELD_SECONDS
			end
			shields[i] = member.shield
		end
	else
		for _ = 1, active.hits or 1 do
			local up = targetable(state)
			if #up == 0 then
				break
			end
			local targets: { Enemy } = if active.target == "Single" then { up[1] } else up
			for _, enemy in targets do
				local damage, crit, element = hitEnemy(dragon, enemy, active.multiplier)
				table.insert(hits, { id = enemy.id, damage = damage, crit = crit, hp = enemy.hp, maxHp = enemy.maxHp, element = element })
			end
		end
	end
	local energy = nil
	if active.energy then
		energy = {}
		for i, member in state.team do
			if member.hp > 0 then
				member.energy = math.min(Config.ENERGY_MAX, member.energy + active.energy)
			end
			energy[i] = member.energy
		end
	end
	remote:FireClient(player, "GearSkill", {
		dragon = index,
		name = active.name,
		target = active.target,
		slot = active.slot,
		rarity = active.rarity,
		hits = hits,
		shields = shields,
		energy = energy,
	})
	for _, enemy in state.enemies do
		checkKill(player, state, enemy)
	end
	return true
end

local function aliveSlots(state: State): { number }
	local list = {}
	for i, d in state.team do
		if d.hp > 0 then
			table.insert(list, i)
		end
	end
	return list
end

-- Which dragons an attack with this target rule hits. A taunting Guardian draws every
-- single-target attack (design doc 4.3).
local function pickTargets(state: State, rule: string): { number }
	local alive = aliveSlots(state)
	if #alive == 0 then
		return {}
	end
	if rule == "All" then
		return alive
	end
	for _, slot in alive do
		if (state.team[slot].tauntUntil or 0) > state.time then
			return { slot }
		end
	end
	if rule == "Back" then
		return { alive[#alive] }
	elseif rule == "Random" then
		return { alive[math.random(1, #alive)] }
	end
	return { alive[1] }
end

-- Hurts one dragon; a shield soaks damage first. Returns (hit, blocked by shield).
local function hurtDragon(state: State, slot: number, damage: number, fromBoss: boolean?, element: string?): (number, number)
	local d = state.team[slot]
	if fromBoss then
		damage = math.floor(damage * (1 - (d.bossGuard or 0)))
	end
	if state.special and state.special.kind == "worldBoss" then
		damage = math.floor(damage * WorldBoss.DAMAGE_SCALE) -- so most fights last the minute
	end
	-- The element wheel works both ways: a Fire mob hits a Nature dragon harder.
	if element then
		damage = math.floor(damage * Dragons.elementMultiplier(element :: any, d.def.element))
	end
	if d.role == "Guardian" then
		damage = math.floor(damage * (1 - Config.RoleTraits.guardianToughness))
	end
	damage = math.max(1, damage)
	local soaked = 0
	if d.shield > 0 and state.time < d.shieldUntil then
		soaked = math.min(d.shield, damage)
		d.shield -= soaked
	else
		d.shield = 0
	end
	local taken = math.floor((damage - soaked) * (1 - (d.defense or 0)))
	d.hp = math.max(0, d.hp - taken)
	gainEnergy(d, Config.ENERGY_PER_HIT_TAKEN)
	return damage, soaked
end

-- Bosses hit harder after their time limit: x2, then doubling every 10 s.
local function bossRageMultiplier(state: State, enemy: Enemy): number
	local limit = enemy.info.timeLimit
	if not limit or limit <= 0 then
		return 1
	end
	local over = state.time - enemy.arriveAt - limit
	if over < 0 then
		return 1
	end
	return 2 ^ (math.floor(over / 10) + 1)
end

local function enemyAttackInterval(enemy: Enemy): number
	local interval = enemy.info.attackInterval
	if enemy.info.enrageBelow and enemy.hp < enemy.maxHp * enemy.info.enrageBelow then
		interval /= enemy.info.enrageSpeed
	end
	return interval
end

-- Next time an attack is due. Adding to the old due time keeps the leftover, so
-- attack rates come out exact; a fighter that sat idle (no target) restarts now.
local function nextDue(due: number, interval: number, now: number): number
	local nextTime = due + interval
	if nextTime < now then
		nextTime = now
	end
	return nextTime
end

-- Effects on dragons (CombatConfig: Slow, Weaken, Stun, Burn), from enemy data.
local function effectAmount(d: Fighter, kind: string, now: number): number
	local best = 0
	for _, e in d.effects do
		if e.kind == kind and now < e.untilT then
			best = math.max(best, e.amount or 1)
		end
	end
	return math.min(best, Config.EFFECT_MAX_AMOUNT)
end

local function isStunned(d: Fighter, now: number): boolean
	for _, e in (d.effects or {}) :: { Effect } do
		if e.kind == "Stun" and now < e.untilT then
			return true
		end
	end
	return false
end
stunCheck = isStunned

local function applyEffect(player: Player, state: State, slot: number, effect: any, hitDamage: number)
	local d = state.team[slot]
	if not d or d.hp <= 0 then
		return
	end
	local now = state.time
	if effect.kind == "Stun" and now < (d.stunImmuneUntil or 0) and not isStunned(d, now) then
		return -- just recovered from a stun: immune for a moment
	end
	-- The same kind never stacks: the newest hit refreshes the time, the stronger amount stays.
	local existing
	for _, e in d.effects do
		if e.kind == effect.kind then
			existing = e
		end
	end
	local untilT = now + effect.seconds
	if effect.kind == "Burn" then
		local ticks = math.max(1, math.floor(effect.seconds / Config.BURN_TICK))
		local perTick = math.max(1, math.floor(hitDamage * effect.amount / ticks))
		if existing then
			existing.perTick = math.max(existing.perTick :: number, perTick)
			existing.untilT = untilT
		else
			table.insert(d.effects, { kind = "Burn", untilT = untilT, perTick = perTick, nextTick = now + Config.BURN_TICK })
		end
	elseif existing then
		existing.amount = math.max(existing.amount or 0, effect.amount or 0)
		existing.untilT = untilT
	else
		table.insert(d.effects, { kind = effect.kind :: string, amount = effect.amount, untilT = untilT })
	end
	if effect.kind == "Stun" then
		d.stunImmuneUntil = untilT + Config.STUN_IMMUNE_SECONDS
	end
	remote:FireClient(player, "Effect", { dragon = slot, kind = effect.kind, seconds = effect.seconds })
end

-- Ticks burns, drops finished effects, and works out each dragon's slow and weaken.
local function updateEffects(player: Player, state: State, now: number)
	for slot, d in state.team do
		local keep = {}
		for _, e in d.effects do
			if e.kind == "Burn" and d.hp > 0 then
				while now + EPSILON >= (e.nextTick :: number) and (e.nextTick :: number) <= e.untilT + EPSILON do
					(e :: any).nextTick += Config.BURN_TICK
					local tick: number = if state.special and state.special.kind == "worldBoss" then math.max(1, math.floor((e.perTick :: number) * WorldBoss.DAMAGE_SCALE)) else e.perTick :: number
					d.hp = math.max(0, d.hp - tick)
					remote:FireClient(player, "DragonHit", {
						dragon = slot,
						damage = tick,
						blocked = 0,
						burn = true,
						hp = d.hp,
						maxHp = d.maxHp,
						shield = d.shield,
						energy = d.energy,
					})
				end
			end
			if now < e.untilT then
				table.insert(keep, e)
			end
		end
		d.effects = keep
		d.weaken = effectAmount(d, "Weaken", now)
		d.slow = effectAmount(d, "Slow", now)
	end
end

-- A boss skill lands: damage, its effect, and the banner event.
local function landBossSkill(player: Player, state: State, enemy: Enemy, skill: any, baseHit: number)
	local struck = {}
	for _, slot in pickTargets(state, skill.target) do
		local dealt, blocked = hurtDragon(state, slot, math.floor(baseHit * skill.multiplier), true, enemy.info.element)
		local d = state.team[slot]
		if skill.effect and dealt > blocked then -- a fully shielded hit applies nothing
			applyEffect(player, state, slot, skill.effect, dealt - blocked)
		end
		table.insert(struck, { dragon = slot, damage = dealt, blocked = blocked, hp = d.hp, maxHp = d.maxHp, shield = d.shield, energy = d.energy })
	end
	remote:FireClient(player, "BossSkill", { id = enemy.id, name = skill.name, target = skill.target, hits = struck })
end

local function enemyActs(player: Player, state: State, enemy: Enemy, now: number)
	-- The same wave the enemy's health came from: a Boss Rush, Secret or world boss
	-- fights at its own strength, not the player's current wave (BUG-052).
	local curve = state.curve or curveWave(state.data)
	local baseHit = Config.enemyDamage(curve, enemy.kind) * bossRageMultiplier(state, enemy)

	-- A wound-up boss skill lands when its warning time is over.
	local pending = enemy.windingUp
	if pending and now + EPSILON >= pending.landAt then
		enemy.windingUp = nil
		landBossSkill(player, state, enemy, pending.skill, baseHit)
		return
	elseif pending then
		return -- busy winding up
	end

	-- Boss skills on cooldown, with a banner.
	for s, skill in enemy.info.skills or {} do
		if now + EPSILON >= enemy.skillReady[s] then
			local cooldown = skill.cooldown
			if enemy.info.enrageBelow and enemy.hp < enemy.maxHp * enemy.info.enrageBelow then
				cooldown /= enemy.info.enrageSpeed
			end
			enemy.skillReady[s] = now + cooldown
			local windUp = (skill :: any).windUp
			if windUp and windUp > 0 then
				-- Optional warning first (`windUp` seconds), then the skill lands.
				enemy.windingUp = { skill = skill, landAt = now + windUp }
				remote:FireClient(player, "BossWarn", { id = enemy.id, name = skill.name, target = skill.target, seconds = windUp / state.speed })
				return
			end
			landBossSkill(player, state, enemy, skill, baseHit)
			return
		end
	end

	if now + EPSILON >= enemy.nextAttack then
		enemy.nextAttack = nextDue(enemy.nextAttack, enemyAttackInterval(enemy), now)
		for _, slot in pickTargets(state, enemy.info.target) do
			local dealt, blocked = hurtDragon(state, slot, math.floor(baseHit), enemy.info.tier ~= nil, enemy.info.element)
			local d = state.team[slot]
			if enemy.info.effect and dealt > blocked then -- a fully shielded hit applies nothing
				applyEffect(player, state, slot, enemy.info.effect, dealt - blocked)
			end
			remote:FireClient(player, "DragonHit", {
				dragon = slot,
				id = enemy.id,
				damage = dealt,
				blocked = blocked,
				hp = d.hp,
				maxHp = d.maxHp,
				shield = d.shield,
				energy = d.energy,
			})
		end
	end
end

-- Ends a Boss Rush run (won, lost or finished) and records the best stage.
local function endRush(player: Player, state: State, beaten: number)
	local special = state.special
	state.special = nil
	local data = state.data
	data.counters.rushBest = math.max(data.counters.rushBest or 0, beaten)
	remote:FireClient(player, "RushEnd", {
		beaten = beaten,
		total = #special.list,
		best = data.counters.rushBest,
		rewards = special.rewards,
	})
	Roster.push(player)
end

-- Today's date (UTC), for the daily Boss Rush ticket.
local function today(): string
	return os.date("!%Y-%m-%d") :: string
end

-- The world bosses already beaten, in Boss Rush order.
local function rushLineup(data: any): { string }
	local list = {}
	for _, id in Bosses.RushOrder do
		local boss = Bosses.List[id]
		if boss and boss.world < (data.worldsOpened or 1) then
			table.insert(list, id)
		end
	end
	return list
end

local function rushTickets(data: any): number
	if data.counters.rushDay == today() then
		return math.max(0, Config.BossRush.ticketsPerDay - (data.counters.rushUsed or 0))
	end
	return Config.BossRush.ticketsPerDay
end

-- Starts a Boss Rush run now (one ticket per day).
local function startBossRush(player: Player, state: State)
	local data = state.data
	if state.special or state.paused then
		return
	end
	local lineup = rushLineup(data)
	if #lineup == 0 or rushTickets(data) < 1 then
		return
	end
	if data.counters.rushDay ~= today() then
		data.counters.rushDay = today()
		data.counters.rushUsed = 0
	end
	data.counters.rushUsed = (data.counters.rushUsed or 0) + 1
	state.special = { kind = "rush", list = lineup, index = 1, rewards = { gold = 0, drops = {} } }
	state.restUntil = state.time -- the current wave ends; the first boss walks in now
	remote:FireClient(player, "WaveRestart", { wave = data.wave })
	Roster.push(player)
end

-- A Secret Key calls a world's secret boss at once (keys come from daily quests).
local function useSecretKey(player: Player, state: State, bossId: any)
	local data = state.data
	local boss = (type(bossId) == "string" and Bosses.List[bossId]) :: any
	if not boss or boss.tier ~= "Secret" or boss.world > (data.worldsOpened or 1) then
		return
	end
	if state.special or (data.counters.secretKeys or 0) < 1 then
		return
	end
	data.counters.secretKeys -= 1
	-- In the save too: if the player leaves (or the server stops) before the fight ends,
	-- the key comes back on the next join instead of being lost.
	data.counters.secretKeyInFight = true
	state.special = { kind = "secret", bossId = bossId, fromKey = true }
	state.restUntil = state.time
	remote:FireClient(player, "WaveRestart", { wave = data.wave })
	Roster.push(player)
end

-- The world boss fight is over (time up, squad down or boss beaten): rank and pay.
local function endWorldBoss(player: Player, state: State, now: number)
	local special = state.special
	state.special = nil
	local boss = state.enemies and state.enemies[1]
	local maxHp = if boss then boss.maxHp else 1
	local damage = if boss then boss.maxHp - math.max(0, boss.hp) else 0
	if boss then
		boss.hp = 0
		boss.dead = true -- the normal waves carry on after a short pause
	end
	state.restUntil = now + Config.KO_PAUSE -- set first: the normal waves always carry on
	local result = WorldBossService.finish(player, damage, maxHp) or {}
	result.bossId = special.bossId
	remote:FireClient(player, "WorldBossEnd", result)
	publishStats(player, state)
end

-- Starts this visit's world boss fight (once per visit, WorldBossService decides).
local function startWorldBoss(player: Player, state: State)
	if state.special or state.paused then
		return
	end
	local bossId, err = WorldBossService.begin(player)
	if not bossId then
		remote:FireClient(player, "WorldBossRefused", { error = err })
		return
	end
	state.special = { kind = "worldBoss", bossId = bossId }
	state.restUntil = state.time -- the current wave ends; the boss walks in now
	remote:FireClient(player, "WaveRestart", { wave = state.data.wave })
	Roster.push(player)
end

-- A special fight (Secret Boss or Boss Rush) was won.
local function specialCleared(player: Player, state: State, now: number)
	local special = state.special
	if special.kind == "worldBoss" then
		endWorldBoss(player, state, now)
		return
	elseif special.kind == "secret" then
		state.special = nil
		state.data.counters.secretKeyInFight = nil -- won: the key is spent for good
		remote:FireClient(player, "SecretBossBeaten", { bossId = special.bossId })
	else
		special.index += 1
		if special.index > #special.list then
			endRush(player, state, #special.list)
		end
	end
	state.restUntil = now + Config.WAVE_BREAK
	publishStats(player, state)
	remote:FireClient(player, "WaveCleared", { gold = 0, nextWave = state.data.wave, world = state.data.world })
end

local function waveCleared(player: Player, state: State, now: number)
	local data = state.data
	if state.special then
		specialCleared(player, state, now)
		return
	end
	local world = data.world or 1
	local cleared = data.wave
	local bonus = math.floor(Config.waveBonusGold(curveWave(data)) * PetService.buffs(data).Gold * (state.goldMultiplier or 1))
	data.gold += bonus
	if state.bossId and state.enemies[1] and state.enemies[1].info.tier == "Tutorial" then
		data.counters.tutorialBossDone = true
	end
	TutorialService.waveCleared(player, world, cleared, if state.bossId and state.enemies[1] then state.enemies[1].info.tier else nil)
	DailyService.progress(player, "wave", 1)

	-- Beating this world's boss: it opens the next world, except in the last world, which
	-- has none. Either way the first clear pays its reward once.
	local bossBeaten = cleared % Waves.PER_WORLD == 0 and state.bossId ~= nil and world >= (data.worldsOpened or 1)
	local lastWorld = world >= #Config.Curve.WORLD_HOURS
	local worldCleared = bossBeaten and not lastWorld
	data.counters.worldRewards = data.counters.worldRewards or {}
	local finalCleared = bossBeaten and lastWorld and not data.counters.worldRewards[tostring(world)]
	local worldReward = nil
	if worldCleared or finalCleared then
		if worldCleared then
			data.worldsOpened = world + 1
			data.world = world + 1
			data.wave = 1
		end
		-- The first clear of each world pays a small reward, once (recorded first).
		local key = tostring(world)
		if not data.counters.worldRewards[key] then
			data.counters.worldRewards[key] = true
			local reward = Config.WorldClear
			local gems = reward.gems[world] or 0
			worldReward = {}
			if gems > 0 then
				if monetization == nil then
					maxSpeed(player, data) -- loads the monetization module
				end
				local paid = false
				if monetization then
					local ok, result = pcall(monetization.addEarnedGems, player, gems, "WorldCleared")
					paid = ok and result == true
				end
				if paid then
					worldReward.gems = gems
				end
			end
			if reward.egg and Roster.giveEgg(player, reward.egg, math.min(world + 1, #Config.Curve.WORLD_HOURS), "WorldClear") then
				worldReward.egg = reward.egg
			end
		end
		task.defer(Roster.push, player) -- the world map and HUD show the new world
	end
	if worldCleared then
		-- (the squad already moved to the new world's wave 1)
	elseif state.farmUntilLevel and data.level < state.farmUntilLevel then
		-- After a loss, farm the last cleared wave until the next level-up, then retry
		-- (instead of fainting on the same wave again and again).
	elseif state.retryIn and state.retryIn > 1 then
		-- At the level cap no level-up can come: try the lost wave again after a few
		-- cleared waves instead (BUG-067).
		state.retryIn -= 1
		sendControls(player, state)
	else
		if state.farmUntilLevel or state.retryIn then
			state.farmUntilLevel, state.retryWave, state.retryIn = nil, nil, nil
			sendControls(player, state) -- the retry note goes away
		end
		data.wave += 1
	end
	local key = tostring(data.world)
	data.bestByWorld[key] = math.max(data.bestByWorld[key] or 0, data.wave)
	data.bestWave = math.max(data.bestWave, curveWave(data))
	-- A new world waits for its victory scene and banner before the first wave.
	state.restUntil = now + (if worldCleared or finalCleared then Config.WorldClear.pauseSeconds else Config.WAVE_BREAK)
	-- A hidden giant may appear after any wave past 40 (design doc section 10).
	local secretId = Bosses.forWorld(world, "Secret")
	if not worldCleared and not state.bossId and cleared >= Waves.SECRET_FROM_WAVE - 1 and secretId
		and math.random() * 100 < Waves.SECRET_CHANCE then
		state.special = { kind = "secret", bossId = secretId }
		remote:FireClient(player, "SecretBossAppears", { bossId = secretId, name = Bosses.List[secretId].name })
	end
	publishStats(player, state)
	remote:FireClient(player, "WaveCleared", {
		gold = bonus,
		nextWave = data.wave,
		world = data.world,
		worldCleared = (worldCleared or finalCleared) or nil,
		finalWorld = finalCleared or nil, -- the last world's boss: there is no next world
		rewards = worldReward, -- { gems?, egg? } when beating a world boss paid something (first clear)
	})
	if worldCleared or finalCleared then
		-- For the victory scene: the world beaten, the one opened (nil after the last), and
		-- what it paid.
		remote:FireClient(player, "WorldCleared", {
			cleared = world,
			nextWorld = if finalCleared then nil else world + 1,
			finalWorld = finalCleared or nil,
			bossId = state.bossId,
			rewards = worldReward or {}, -- { gems?, egg? } on the first clear only
			pauseSeconds = Config.WorldClear.pauseSeconds / state.speed,
		})
	end
end

local function step(player: Player, state: State)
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
			elseif useUltimate(player, state, i, true) then
				state.pendingUltimates[i] = nil
			end
		end
	end

	-- Gear attacks on their own timers (one per step, so banners don't pile up).
	local fired = false
	for i, d in state.team do
		if fired then
			break
		end
		for _, active in (d.actives or {}) :: { any } do
			if d.hp > 0 and now + EPSILON >= active.readyAt then
				if useGearSkill(player, state, i, active) then
					active.readyAt = now + active.cooldown
					d.gearReady[active.slot] = active.readyAt
					fired = true
					break
				end
			end
		end
	end

	updateEffects(player, state, now)

	-- Normal skills on their cooldowns (design doc 4.5).
	for i, d in state.team do
		if d.skill and d.hp > 0 and now + EPSILON >= d.skillReady and not isStunned(d, now) then
			if useSkill(player, state, i) then
				d.skillReady = now + d.skill.cooldown
			end
		end
	end

	-- Dragons act.
	for i, d in state.team do
		if d.shield > 0 and now >= d.shieldUntil then
			d.shield = 0
		end
		local stunned = isStunned(d, now)
		if stunned and d.nextAttack < now then
			d.nextAttack = now -- a stunned dragon just waits
		end
		local interval = d.interval / (1 - (d.slow or 0))
		if d.hp > 0 and not stunned and now + EPSILON >= d.nextAttack then
			if state.auto and d.energy >= Config.ENERGY_MAX and not TutorialService.holdAutoUltimate(player) and useUltimate(player, state, i) then
				d.nextAttack = nextDue(d.nextAttack, interval, now)
			else
				local target = firstTarget(state)
				if target then
					d.nextAttack = nextDue(d.nextAttack, interval, now)
					local damage, crit, element = hitEnemy(d, target, 1)
					gainEnergy(d, Config.ENERGY_PER_ATTACK)
					remote:FireClient(player, "Hit", {
						dragon = i,
						id = target.id,
						damage = damage,
						crit = crit,
						element = element,
						hp = target.hp,
						maxHp = target.maxHp,
						energy = d.energy,
					})
					checkKill(player, state, target)
					-- Breath dragons' basic attacks wash over the whole enemy line.
					if d.role == "Breath" then
						for _, other in targetable(state) do
							if other ~= target then
								local dmg, c, el = hitEnemy(d, other, Config.RoleTraits.breathSplash)
								remote:FireClient(player, "Hit", {
									dragon = i,
									id = other.id,
									damage = dmg,
									crit = c,
									element = el,
									splash = true,
									hp = other.hp,
									maxHp = other.maxHp,
									energy = d.energy,
								})
								checkKill(player, state, other)
							end
						end
					end
				end
			end
		end
	end

	-- Enemies act.
	local anyAlive = false
	for _, enemy in state.enemies do
		if enemy.hp > 0 then
			anyAlive = true
			if #aliveSlots(state) > 0 and now + EPSILON >= enemy.arriveAt then
				enemyActs(player, state, enemy, now)
			end
		end
	end

	local special = state.special
	local outcome = FightEnd.outcome(
		anyAlive,
		#aliveSlots(state) > 0,
		if special then special.kind else nil,
		special ~= nil and special.endsAt ~= nil and now >= special.endsAt
	)
	if outcome == "worldBossEnd" then
		-- Time up or squad down: the damage done so far counts.
		endWorldBoss(player, state, now)
	elseif outcome == "cleared" then
		-- Every enemy is down, even if the squad fell in the same step (FightEnd).
		waveCleared(player, state, now)
	elseif outcome == "specialLost" and state.special then
		-- A lost special fight costs nothing: the normal waves carry on.
		if state.special.kind == "rush" then
			endRush(player, state, state.special.index - 1)
		else
			-- A Secret Key fight that is lost gives the key back (BUG-053).
			local refunded = state.special.kind == "secret" and state.special.fromKey == true
			if refunded then
				state.data.counters.secretKeys = (state.data.counters.secretKeys or 0) + 1
				state.data.counters.secretKeyInFight = nil
			end
			state.special = nil
			remote:FireClient(player, "SecretBossEscaped", { keyReturned = refunded or nil })
			if refunded then
				task.defer(Roster.push, player) -- the key count on the Boss screen
			end
		end
		state.restUntil = now + Config.KO_PAUSE
		publishStats(player, state)
	elseif outcome == "teamDown" then
		-- Whole squad fainted: drop back one wave, level up a bit, try again.
		local lost = state.data.wave
		state.data.wave = math.max(1, state.data.wave - 1)
		-- At the level cap the next level can't come: retry after Config.RETRY_AFTER_WAVES
		-- cleared waves instead (BUG-067; every world's cap, the last one too).
		local atCap = state.data.level >= Config.levelCap(state.data.worldsOpened or 1)
		state.farmUntilLevel = if atCap then nil else state.data.level + 1
		state.retryIn = if atCap then Config.RETRY_AFTER_WAVES else nil
		state.retryWave = lost
		state.restUntil = now + Config.KO_PAUSE
		publishStats(player, state)
		remote:FireClient(player, "TeamDown", { wave = state.data.wave, lostWave = lost, retryAtLevel = state.farmUntilLevel, retryAfterWaves = state.retryIn })
		sendControls(player, state)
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
			Roster.ensureStarter(data)
			-- A Secret Key fight that never ended (left or server stopped): key back.
			if data.counters.secretKeyInFight then
				data.counters.secretKeyInFight = nil
				data.counters.secretKeys = (data.counters.secretKeys or 0) + 1
			end
			local speed = data.settings.speed
			local newState: State = {
				data = data, -- the live save: progress is read and written here
				time = 0,
				speed = if table.find(Config.SPEEDS, speed) and speed <= maxSpeed(player, data) then speed else 1,
				auto = data.settings.auto ~= false,
				paused = false,
			} :: any -- startWave fills in the team and the enemies
			states[player] = newState
			playerOf[data] = player
			Roster.update(player)
			Roster.push(player)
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
			-- Past the player's top speed, the speed button wraps back to 1x.
			state.speed = if value <= maxSpeed(player, state.data) then value else 1
		end
	elseif kind == "RetryNow" then
		-- "Try now" from the retry note: back to the lost wave at once.
		if (state.farmUntilLevel or state.retryIn) and state.retryWave and not state.special then
			state.data.wave = state.retryWave
			state.farmUntilLevel, state.retryWave, state.retryIn = nil, nil, nil
			state.restUntil = state.time
			remote:FireClient(player, "WaveRestart", { wave = state.data.wave })
		end
	elseif kind == "SetAuto" then
		if typeof(value) == "boolean" then
			state.auto = value
		end
	elseif kind == "StartBossRush" then
		startBossRush(player, state)
		return
	elseif kind == "UseSecretKey" then
		useSecretKey(player, state, value)
		return
	elseif kind == "StartWorldBoss" then
		startWorldBoss(player, state)
		return
	elseif kind == "SetPaused" then
		if typeof(value) == "boolean" then
			state.paused = value
		end
	elseif kind == "Ultimate" then
		if typeof(value) == "number" and state.team[value] and not state.paused then
			-- Fire now if possible; otherwise remember the tap and fire as soon as
			-- there is something to hit, so a quick second tap is never lost.
			if state.restUntil or not useUltimate(player, state, value, true) then
				local dragon = state.team[value]
				if dragon.hp > 0 and dragon.energy >= Config.ENERGY_MAX then
					state.pendingUltimates = state.pendingUltimates or {};
					(state.pendingUltimates :: any)[value] = true
				end
			end
		end
		return
	else
		return
	end
	state.data.settings.speed = state.speed
	state.data.settings.auto = state.auto
	sendControls(player, state)
end)

-- Travel is refused during a Secret Boss or Boss Rush fight (BUG-028).
Roster.setFightBusy(function(player: Player): boolean
	local state = states[player]
	return state ~= nil and state.special ~= nil
end)

-- A new starter fights at once: end the current wave and start it again.
Roster.onStarterChosen(function(player: Player)
	local state = states[player]
	if state then
		state.farmUntilLevel, state.retryWave, state.retryIn = nil, nil, nil -- a new world or starter starts fresh (BUG-026)
		state.restUntil = state.time
		sendControls(player, state) -- and the retry note goes away on the client too (BUG-064)
		remote:FireClient(player, "WaveRestart", { wave = state.data.wave })
	end
end)

-- A friend joined or left: the squad's damage changes at once.
FriendsService.onChanged(function(player: Player)
	local state = states[player]
	if not state or not state.team then
		return
	end
	for _, d in state.team do
		local stats = memberStats(state.data, d.uid, d.id)
		if d.hp > 0 then
			d.hp = math.min(stats.maxHp, d.hp + stats.maxHp - d.maxHp)
		end
		applyStats(d, stats)
	end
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
local sinceHatchCheck = 0
while true do
	local dt = task.wait(TICK)
	sinceHatchCheck += dt
	local checkHatch = sinceHatchCheck >= HATCH_CHECK_EVERY
	if checkHatch then
		sinceHatchCheck = 0
	end
	for player, state in states do
		if not player.Parent then
			continue
		end
		local due = (owed[player] or 0) + math.min(dt, 2) * state.speed
		local steps = 0
		while due >= TICK - EPSILON and steps < MAX_STEPS_PER_LOOP do
			due -= TICK
			steps += 1
			local ok, err = (xpcall :: any)(step, debug.traceback, player, state)
			if not ok then
				warn("[CombatService] fight step failed for", player.Name, err)
				break
			end
		end
		if steps >= MAX_STEPS_PER_LOOP then
			due = 0 -- too far behind: drop the rest instead of spiralling
		end
		owed[player] = math.max(0, due)
		if checkHatch then
			local ok, err = (pcall :: any)(Roster.update, player)
			if not ok then
				warn("[CombatService] hatching failed for", player.Name, err)
			end
		end
	end
end
