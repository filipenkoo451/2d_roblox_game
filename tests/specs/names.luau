--!strict
-- Player-visible names stay fit for the age rating: no "hell" in world or gear set names.
-- The gear set keys stay as they are, because saves and the codex keep them.

local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal = Suite.test, Suite.equal

return function()
	test("Names: no world or gear set name players read says hell", function()
		local world = Player.server()
		local Worlds = world.module("ReplicatedStorage", "Shared", "Config", "Worlds")
		for i, w in Worlds.List do
			assert(not string.find(string.lower(w.name), "hell"), `world {i} is called {w.name}`)
			local shown = Worlds.gearSetName(w.gearSet)
			assert(not string.find(string.lower(shown), "hell"), `world {i}'s gear set reads {shown}`)
		end
		equal(Worlds.List[3].name, "Emberforge", "World 3's name")
		equal(Worlds.gearSetName("Hellforged"), "Emberforged", "World 3's gear set, as players read it")
		equal(Worlds.List[3].gearSet, "Hellforged", "the key saves keep")
		equal(Worlds.gearSetName("Glacier"), "Glacier", "a set without a new name")
	end)
end