--!strict
-- Checks the numbers in the shared config for gaps, dead levels and bad curves.

local FakeRoblox = require("../lib/FakeRoblox")
local Suite = require("../lib/Suite")
local test, equal = Suite.test, Suite.equal

return function()
	local world = FakeRoblox.start()
	local Config = world.module("ReplicatedStorage", "Shared", "CombatConfig")
	local Sprites = world.module("ReplicatedStorage", "Shared", "PixelSprites")

	test("dragon stats never go down with level", function()
		for i, dragon in Config.Team do
			for level = 2, 200 do
				local before, after = Config.dragonStats(i, level - 1), Config.dragonStats(i, level)
				assert(after.power >= before.power and after.maxHp >= before.maxHp, `{dragon.name} got weaker at level {level}`)
			end
		end
	end)

	test("every level-up makes every dragon stronger", function()
		for i, dragon in Config.Team do
			for level = 2, 200 do
				local before, after = Config.dragonStats(i, level - 1).power, Config.dragonStats(i, level).power
				assert(after > before, `{dragon.name} has {before} power at level {level - 1} and still {after} at level {level}`)
			end
		end
	end)

	test("enemy health, damage and rewards never go down with waves", function()
		for kind in Config.Enemies do
			for wave = 2, 400 do
				for _, stat in { "enemyHp", "enemyDamage", "enemyGold", "enemyXp" } do
					local before, after = Config[stat](wave - 1, kind), Config[stat](wave, kind)
					assert(after >= before and after > 0, `{stat} of {kind} drops from {before} to {after} at wave {wave}`)
				end
			end
		end
	end)

	test("every enemy and boss has a picture", function()
		local Sheets = world.module("ReplicatedStorage", "Shared", "SpriteSheets")
		local Enemies = world.module("ReplicatedStorage", "Shared", "Config", "Enemies")
		local Bosses = world.module("ReplicatedStorage", "Shared", "Config", "Bosses")
		for _, list in { Enemies.Mobs, Bosses.List } do
			for id, enemy in list do
				assert(Sheets[enemy.sprite], `{id} has no picture called {enemy.sprite}`)
			end
		end
	end)

	test("every 10th wave is a boss wave and no other", function()
		for wave = 1, 100 do
			equal(Config.isBossWave(wave), wave % 10 == 0, `wave {wave}`)
		end
	end)

	test("sprites are clean rectangles that only use colours in their palette", function()
		for name, sprite in Sprites.Sprites do
			for y, row in sprite.rows do
				equal(#row, #sprite.rows[1], `{name} row {y} width`)
				for char in row:gmatch("[^%.]") do
					assert(sprite.palette[char], `{name} row {y} uses "{char}", which has no colour`)
				end
			end
		end
	end)

	test("every dragon has a picture", function()
		local Sheets = world.module("ReplicatedStorage", "Shared", "SpriteSheets")
		for _, dragon in Config.Team do
			assert(Sheets[dragon.name] or Sprites.Palettes[dragon.name], `{dragon.name} has no sprite sheet and no palette`)
		end
	end)
end
