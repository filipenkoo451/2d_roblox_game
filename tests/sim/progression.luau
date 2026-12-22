--!strict
-- Shows how far an idle player gets: `lune run tests/sim/progression [hours] [speed] [minutes]`.
-- `minutes` is how often they look in and tap "level up all" (default 1, 0 is never).
-- Uses the real server code, so it always matches the game's current numbers.

local process = require("@lune/process")
local FakeRoblox = require("../lib/FakeRoblox")

local hours = tonumber(process.args[1]) or 4
local speed = tonumber(process.args[2]) or 1
local levelEvery = tonumber(process.args[3]) or 1
local CHECKPOINTS = { 5, 15, 30, 60, 90, 120, 180, 240, 360, 480, 720, 1440 } -- minutes

local world = FakeRoblox.start(1)
local player = world.join("Sim")
world.send(player, "CombatEvent", "Ready")
world.advance(1)
world.send(player, "CombatEvent", "SetSpeed", speed)

local bossWins: { [number]: number } = {}
local faints = 0
local wave = 1
world.onEvent(function(event)
	if event.kind == "WaveStart" then
		wave = event.data.wave
	elseif event.kind == "TeamDown" then
		faints += 1
	elseif event.kind == "WaveCleared" and wave % 10 == 0 and not bossWins[wave] then
		bossWins[wave] = world.now / 60
	end
end)

print(`Idle for {hours} h at {speed}x, leveling the squad every {levelEvery} min`)
print("minutes  level  wave  best  gold      faints")
local nextLevels = 0
for _, minutes in CHECKPOINTS do
	if minutes > hours * 60 then
		break
	end
	while world.now < minutes * 60 - 0.01 do
		if levelEvery > 0 and world.now >= nextLevels then
			nextLevels = world.now + levelEvery * 60
			world.invoke(player, "CollectionRequest", "LevelAll", {})
		end
		world.advance(math.min(60, minutes * 60 - world.now))
		table.clear(world.events) -- keep long runs small
	end
	print(string.format("%7d  %5d  %4d  %4d  %-8d  %d", minutes, player:GetAttribute("Level"),
		player:GetAttribute("Wave"), player:GetAttribute("BestWave"), player:GetAttribute("Gold"), faints))
end
local bosses = {}
for bossWave, minutes in bossWins do
	table.insert(bosses, { wave = bossWave, minutes = minutes })
end
table.sort(bosses, function(a, b)
	return a.wave < b.wave
end)
for _, boss in bosses do
	print(string.format("boss wave %d first beaten after %.0f min", boss.wave, boss.minutes))
end
for _, err in world.errors do
	print("server error: " .. err)
end
