--!strict
-- The state the UI starts with in the real game: what the server already shares, and honest
-- empty values for systems that haven't been connected yet.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Dragons = require(Shared:WaitForChild("Config"):WaitForChild("Dragons"))
local Waves = require(Shared:WaitForChild("Config"):WaitForChild("Waves"))
local Worlds = require(Shared:WaitForChild("Config"):WaitForChild("Worlds"))
local Types = require(script.Parent:WaitForChild("Types"))

local LiveState = {}

-- The server shares the best wave of the current world only; beaten worlds are at their last wave.
local function worldList(current: number, opened: number, best: number): { Types.World }
	local list: { Types.World } = {}
	for id, world in Worlds.List do
		list[id] = {
			id = id,
			name = world.name,
			element = world.elements[1],
			unlocked = id <= opened,
			best = if id == current then best elseif id < opened then Waves.PER_WORLD else 0,
			lockText = `Beat the boss of world {id - 1}`,
		}
	end
	return list
end

-- The prototype squad uses older element and role names than Config/Dragons.
local ELEMENT = { Earth = "Nature", Wind = "Storm", Water = "Frost" } :: { [string]: string }
local ROLE = { Tank = "Guardian", Damage = "Striker", Support = "Mystic" } :: { [string]: string }

-- Rarity a dragon needs for gear slot 1, 2, 3...
local function gearUnlock(): { string }
	local unlock = {}
	for _, rarity in Dragons.RarityOrder do
		for slot = #unlock + 1, (Dragons.Rarity :: any)[rarity].gearSlots do
			unlock[slot] = rarity
		end
	end
	return unlock
end

local function squad(level: number): ({ Types.Dragon }, { string })
	local dragons: { Types.Dragon } = {}
	local team = {}
	for i, def in CombatConfig.Team do
		local stats = CombatConfig.dragonStats(i, level)
		local info = (Dragons.List :: any)[def.name]
		local rarity = if info then info.rarity else "Rare"
		dragons[i] = {
			uid = "squad" .. i,
			name = def.name,
			art = def.name,
			rarity = rarity,
			element = ELEMENT[def.element] or def.element,
			role = ROLE[def.role] or def.role,
			level = level,
			maxLevel = level, -- squad levels follow the player until dragons level on their own
			stars = 0,
			hp = stats.maxHp,
			power = stats.power,
			levelCost = 0,
			gearSlots = (Dragons.Rarity :: any)[rarity].gearSlots,
		}
		team[i] = "squad" .. i
	end
	return dragons, team
end

-- The parts of the state that come from the player's attributes.
function LiveState.fromAttributes(player: Player, old: Types.State?): { [string]: any }
	local function read(name: string, default: number): number
		return (player:GetAttribute(name) or default) :: number
	end
	local level = read("Level", 1)
	local parts: { [string]: any } = {}
	-- Once real dragon data is patched in, leave it alone.
	local prototype = not old or (old.team[1] ~= nil and string.sub(old.team[1], 1, 5) == "squad")
	if prototype and (not old or old.player.level ~= level) then
		parts.dragons, parts.team = squad(level)
		parts.fighting = parts.team
	end
	parts.player = {
		level = level,
		xp = read("XP", 0),
		xpNeeded = read("XPNeeded", 1),
		gold = read("Gold", 0),
		gems = read("Gems", 0),
		essence = if old then old.player.essence else 0,
		starDust = read("StarDust", 0),
	}
	local wave = read("Wave", 1)
	local world = read("World", 1)
	parts.wave = {
		world = world,
		worldName = Worlds.get(world).name,
		wave = wave,
		best = read("BestWave", 1),
		boss = CombatConfig.isBossWave(wave),
	}
	local opened = math.max(world, read("WorldsOpened", 1))
	if not old or old.wave.best ~= parts.wave.best or old.wave.world ~= world or not old.worlds[opened].unlocked then
		parts.worlds = worldList(world, opened, parts.wave.best)
	end
	return parts
end

function LiveState.initial(player: Player): Types.State
	local parts = LiveState.fromAttributes(player, nil)
	return {
		player = parts.player,
		wave = parts.wave,
		dragons = parts.dragons,
		team = parts.team,
		fighting = parts.team,
		teamSize = 4,
		controls = { paused = false, speed = 1, auto = true },
		social = { online = 1, friendsBoost = 0 },
		gear = {},
		gearUnlock = gearUnlock(),
		eggs = {},
		autoNest = player:GetAttribute("Pass_AutoHatch") == true,
		nests = {
			{ unlocked = true },
			{ unlocked = false, unlockText = "REACH WAVE 30" },
			{ unlocked = false, unlockText = "REACH WORLD 3" },
			{ unlocked = false, unlockText = "EXTRA NEST PASS" },
		},
		-- Closed until Purchases.luau gets the server's own odds, so a wrong table is never shown.
		summon = { open = false, banner = "", costOne = 0, costTen = 0, tenGuarantee = "Rare", odds = {}, tenthOdds = {}, dragonOdds = {}, free = 0, legendaryIn = 0, mythicIn = 0, dustNeeded = 1 },
		pets = {},
		petSlots = 1,
		petEgg = { cost = 0, odds = {} },
		petMerge = 5,
		worlds = parts.worlds,
		shop = {},
		needsStarter = false,
		badges = {},
	}
end

return LiveState
