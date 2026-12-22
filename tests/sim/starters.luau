--!nonstrict
-- How fast each starter gets through the first waves alone, before any egg hatches.
--     lune run tests/sim/starters [minutes]
local process = require("@lune/process")
local FakeRoblox = require("../lib/FakeRoblox")

local minutes = tonumber(process.args[1]) or 15
for _, starter in { "Ember", "Frostnip", "Sproutwing" } do
	for seed = 1, 3 do
		local world = FakeRoblox.start(seed)
		local player = world.join("Tester")
		world.advanceUntil(function()
			return player:GetAttribute("DataLoaded") == true
		end, 10)
		local Roster = world.module("ServerScriptService", "Server", "Dragons", "Roster")
		local DataService = world.module("ServerScriptService", "Server", "Data", "DataService")
		local data = DataService.getData(player)
		Roster.ensureStarter(data)
		if starter ~= "Ember" then
			assert(Roster.chooseStarter(player, starter), "starter not accepted")
		end
		world.send(player, "CombatEvent", "Ready")
		local reached = {}
		local best = 1
		for second = 1, minutes * 60 do
			world.advance(1)
			local now = player:GetAttribute("BestWave") or 1
			if now > best then
				best = now
				if best == 6 or best % 5 == 1 or best == 3 then
					table.insert(reached, `{best} at {second // 60}:{string.format("%02d", second % 60)}`)
				end
			end
		end
		local eggs = 0
		for _ in data.eggs do
			eggs += 1
		end
		print(`{starter} #{seed}: best wave {best}, level {player:GetAttribute("Level")}, eggs {eggs}. Waves: {table.concat(reached, ", ")}`)
	end
end
