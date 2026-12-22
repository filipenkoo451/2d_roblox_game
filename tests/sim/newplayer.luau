--!nonstrict
-- The first minutes of a new player who does what the game tells them: hatches every egg,
-- fills the squad, levels it with Gold, equips and upgrades gear, claims the gift and
-- fires every ultimate.
--     lune run tests/sim/newplayer [minutes] [speed] [starter|all] [runs] [seconds]
-- `seconds` is how often the player taps "level up all"; 0 is a player who never finds it.
local process = require("@lune/process")
local FakeRoblox = require("../lib/FakeRoblox")

local minutes = tonumber(process.args[1]) or 30
local speed = tonumber(process.args[2]) or 1
local only = if process.args[3] == "all" then nil else process.args[3]
local runs = tonumber(process.args[4]) or 3
local levelEvery = tonumber(process.args[5]) or 10

local function clock(seconds: number): string
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

for _, starter in { "Ember", "Frostnip", "Sproutwing" } do
	if only and only ~= starter then
		continue
	end
	for seed = 1, runs do
		local world = FakeRoblox.start(seed)
		local player = world.join("Tester")
		world.advanceUntil(function()
			return player:GetAttribute("DataLoaded") == true
		end, 10)
		local data = world.module("ServerScriptService", "Server", "Data", "DataService").getData(player)
		local Gear = world.module("ServerScriptService", "Server", "Gear", "GearService")
		local Dragons = world.module("ReplicatedStorage", "Shared", "Config", "Dragons")
		local function ask(action, payload)
			world.advance(0.3)
			return world.invoke(player, "CollectionRequest", action, payload)
		end
		local function statSum(item): number
			local sum = 0
			for _, value in Gear.itemStats(item) do
				sum += value
			end
			return sum
		end

		ask("ChooseStarter", { dragonId = starter })
		world.send(player, "CombatEvent", "Ready")
		world.advance(0.3)
		world.send(player, "CombatEvent", "SetSpeed", speed)

		local faints, firstFaint = 0, nil
		local reached: { string } = {}
		local steps: { string } = {}
		local best = 1
		local seen: { [string]: boolean } = {}
		world.onEvent(function(event)
			if event.kind == "TeamDown" then
				faints += 1
				firstFaint = firstFaint or `wave {event.data.wave} at {clock(world.now)}`
			elseif event.kind == "Gift" then
				table.insert(steps, `{event.data.item} {clock(world.now)}`)
			end
		end)

		local nextLevels = 0
		while world.now < minutes * 60 do
			-- Levels before gear: they are what the squad needs most.
			if levelEvery > 0 and world.now >= nextLevels then
				nextLevels = world.now + levelEvery
				ask("LevelAll", {})
			end
			-- Ultimates, a couple of times each second at most.
			for slot = 1, #data.team do
				world.send(player, "CombatEvent", "Ultimate", slot)
				world.advance(0.25)
			end
			world.advance(1)
			if not data.counters.loginDay and not seen.login then
				seen.login = true
				ask("ClaimLogin")
			end
			for uid in data.eggs do
				ask("PlaceEgg", { eggUid = uid })
				break
			end
			-- Squad: the four strongest dragons, toughest in front.
			local owned = {}
			for uid, dragon in data.dragons do
				local hp, power = Dragons.baseStats(dragon.id)
				table.insert(owned, { uid = uid, hp = hp, value = hp * power * (1 + 0.2 * dragon.stars) ^ 2 })
			end
			table.sort(owned, function(a, b)
				return a.value > b.value
			end)
			local four = table.move(owned, 1, math.min(4, #owned), 1, {})
			table.sort(four, function(a, b)
				return a.hp > b.hp
			end)
			local team = {}
			for _, entry in four do
				table.insert(team, entry.uid)
			end
			if table.concat(team, ",") ~= table.concat(data.team, ",") then
				ask("SetTeam", { team = team })
			end
			-- Gear: the best free piece for every slot of the squad.
			local worn = {}
			for _, dragon in data.dragons do
				for _, uid in dragon.gear or {} do
					worn[uid] = true
				end
			end
			for _, dragonUid in data.team do
				local dragon = data.dragons[dragonUid]
				for _, slot in Gear.slotsFor(dragon.rarity) do
					local current = dragon.gear and dragon.gear[slot]
					local pick, value = nil, if current then statSum(data.gear[current]) else -1
					for uid, item in data.gear do
						if item.slot == slot and not worn[uid] and statSum(item) > value then
							pick, value = uid, statSum(item)
						end
					end
					if pick then
						worn[pick] = true
						ask("EquipGear", { dragonUid = dragonUid, gearUid = pick })
					elseif current then
						ask("UpgradeGear", { gearUid = current })
					end
				end
			end
			local now = player:GetAttribute("BestWave") or 1
			while best < now do
				best += 1
				if best == 3 or best == 6 or best == 11 or best == 16 or best == 21 or best == 31 then
					table.insert(reached, `{best} at {clock(world.now)}`)
				end
			end
			table.clear(world.events)
		end
		local dragons, gear = 0, 0
		for _ in data.dragons do
			dragons += 1
		end
		for _ in data.gear do
			gear += 1
		end
		local levels = {}
		for _, uid in data.team do
			table.insert(levels, tostring(data.dragons[uid].level or data.level))
		end
		print(`{starter} #{seed}: best wave {best}, level {data.level} (squad {table.concat(levels, " ")}), {data.gold} gold, {dragons} dragons, {gear} gear, tutorial step {data.counters.tutorial}, {faints} faints (first: {firstFaint or "none"})`)
		print(`    waves {table.concat(reached, ", ")}`)
		print(`    gifts {table.concat(steps, ", ")}`)
		for i = 1, math.min(3, #world.errors) do
			print("    server error: " .. world.errors[i])
		end
	end
end
