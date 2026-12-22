--!strict
-- Plays the real CombatService on a fake clock and tries to break it.

local FakeRoblox = require("../lib/FakeRoblox")
local Suite = require("../lib/Suite")
local test, equal, near, noErrors = Suite.test, Suite.equal, Suite.near, Suite.noErrors

local REMOTE = "CombatEvent"

local function begin(seed: number?)
	local world = FakeRoblox.start(seed)
	local player = world.join("Tester")
	world.advanceUntil(function() -- the save loads first
		return player:GetAttribute("DataLoaded") == true
	end, 10)
	-- A full squad, so every kind of dragon fights: the starter plus three more.
	local Roster = world.module("ServerScriptService", "Server", "Dragons", "Roster")
	local DataService = world.module("ServerScriptService", "Server", "Data", "DataService")
	Roster.ensureStarter(DataService.getData(player))
	assert(Roster.grantDragons(player, { "Frostnip", "Bramblefang", "Sproutwing" }, "Test"), "no squad")
	world.send(player, REMOTE, "Ready")
	world.advance(0.15) -- past the request cooldown
	return world, player
end

local function progress(player): string
	local parts = {}
	for _, name in { "Level", "XP", "Gold", "Wave", "BestWave" } do
		table.insert(parts, `{name}={player:GetAttribute(name)}`)
	end
	return table.concat(parts, " ")
end

-- Game seconds between one dragon's attacks inside a wave, at a given speed. Skips the
-- time it is slowed or stunned, and the extra hits of a Breath attack.
local function averageAttackGap(speed: number, dragon: number): number
	local world, player = begin(3)
	world.send(player, REMOTE, "SetSpeed", speed)
	world.advance(240)
	local total, count, last, slowedUntil = 0, 0, nil, 0
	for _, event in world.events do
		if event.kind == "Hit" and event.data.dragon == dragon then
			if event.data.splash then
				continue
			end
			if last and last >= slowedUntil then
				total += (event.at - last) * speed
				count += 1
			end
			last = event.at
		elseif event.kind == "Effect" then
			if event.data.dragon == dragon and (event.data.kind == "Slow" or event.data.kind == "Stun") then
				last = nil
				slowedUntil = event.at + event.data.seconds / speed
			end
		elseif event.kind ~= "Hit" and event.kind ~= "DragonHit" and event.kind ~= "Skill" then
			last = nil -- a kill, ultimate or new wave breaks the rhythm
		end
	end
	assert(count > 20, `only {count} attacks to measure`)
	return total / count
end

return function()
	test("a new player starts at wave 1 with nothing", function()
		local world, player = begin()
		equal(progress(player), "Level=1 XP=0 Gold=0 Wave=1 BestWave=1", "start")
		equal(#world.eventsOf("WaveStart"), 1, "waves started")
		noErrors(world)
	end)

	test("two hours of idle play: no errors, and all numbers stay sane", function()
		local world, player = begin()
		world.advance(7200)
		noErrors(world)
		local gold = 0
		for _, event in world.events do
			if event.kind == "EnemyDied" or event.kind == "WaveCleared" then
				gold += event.data.gold
			elseif event.kind == "Hit" or event.kind == "DragonHit" then
				local d = event.data
				assert(d.hp >= 0 and d.hp <= d.maxHp and d.damage > 0, "health or damage out of range")
				assert(d.energy >= 0 and d.energy <= 100, "energy out of range")
			end
		end
		equal(player:GetAttribute("Gold"), gold, "gold in the bank vs gold announced")
		assert(player:GetAttribute("BestWave") >= player:GetAttribute("Wave"), "best wave is below the current wave")
	end)

	test("each enemy dies and pays out exactly once", function()
		local world = begin()
		world.advance(1800)
		local died = {}
		for _, event in world.events do
			if event.kind == "WaveStart" then
				died = {}
			elseif event.kind == "EnemyDied" then
				assert(not died[event.data.id], `enemy {event.data.id} paid out twice`)
				died[event.data.id] = true
			end
		end
	end)

	test("a fainted squad drops one wave and never below wave 1", function()
		local world = begin()
		world.advance(7200)
		local downs, wave = 0, 1
		for _, event in world.events do
			if event.kind == "WaveStart" then
				wave = event.data.wave
			elseif event.kind == "TeamDown" then
				downs += 1
				equal(event.data.wave, math.max(1, wave - 1), "wave after fainting")
			end
		end
		assert(downs > 0, "the squad never fainted, so this test proved nothing")
	end)

	test("sending Ready again does not restart or duplicate the fight", function()
		local world, player = begin()
		world.advance(60)
		local before, waves = progress(player), #world.eventsOf("WaveStart")
		world.send(player, REMOTE, "Ready")
		equal(progress(player), before, "progress")
		equal(#world.eventsOf("WaveStart"), waves, "waves started")
	end)

	test("junk requests never error and never pay out", function()
		local world, player = begin()
		world.send(player, REMOTE, "SetPaused", true)
		world.advance(0.2)
		local before = progress(player)
		local junk: { any } = { 0 / 0, math.huge, -math.huge, -1, 0, 1.5, 5, 1e300, "1", "", true, {}, { 1 }, { speed = 99 } }
		for _, kind in { "SetSpeed", "SetAuto", "Ultimate", "Ready", "Gold", "AddGold", "LevelUp", "" } :: { any } do
			for _, value in junk do
				world.send(player, REMOTE, kind, value)
				world.advance(0.15)
			end
			world.send(player, REMOTE, kind)
			world.advance(0.15)
		end
		for _, kind in junk do
			world.send(player, REMOTE, kind, kind)
			world.advance(0.15)
		end
		world.send(player, REMOTE)
		equal(progress(player), before, "progress while paused")
		noErrors(world)
	end)

	test("speeds that aren't offered are refused", function()
		local world, player = begin()
		for _, speed in { 3, 100, 0, -1, 1.5, 0 / 0 } do
			world.send(player, REMOTE, "SetSpeed", speed)
			world.advance(0.2)
			local controls = world.eventsOf("Controls")
			equal(controls[#controls].data.speed, 1, `speed after asking for {speed}`)
		end
	end)

	test("an ultimate needs full energy", function()
		local world, player = begin()
		world.send(player, REMOTE, "SetAuto", false)
		for _ = 1, 10 do
			world.advance(0.11)
			for dragon = 1, 4 do
				world.send(player, REMOTE, "Ultimate", dragon)
			end
		end
		equal(#world.eventsOf("Ultimate"), 0, "ultimates in the first second")
	end)

	test("with auto off, ultimates wait for the player", function()
		local world, player = begin()
		world.send(player, REMOTE, "SetAuto", false)
		local lastEnergy = 0
		assert(world.advanceUntil(function()
			local hits = world.eventsOf("Hit")
			for i = #hits, 1, -1 do
				if hits[i].data.dragon == 3 then
					lastEnergy = hits[i].data.energy
					break
				end
			end
			return lastEnergy >= 100
		end, 120), "Gale never filled up")
		equal(#world.eventsOf("Ultimate"), 0, "ultimates before the tap")
		assert(world.advanceUntil(function()
			world.send(player, REMOTE, "Ultimate", 3)
			return #world.eventsOf("Ultimate") == 1
		end, 20), "the tap did nothing")
	end)

	test("pausing stops the fight, and unpausing resumes it", function()
		local world, player = begin()
		world.advance(5)
		world.send(player, REMOTE, "SetPaused", true)
		local before, events = progress(player), #world.events
		world.advance(60)
		equal(progress(player), before, "progress after a minute paused")
		equal(#world.events, events, "events sent while paused")
		world.send(player, REMOTE, "SetPaused", false)
		world.advance(30)
		assert(#world.events > events + 5, "the fight did not resume")
	end)

	test("request spam is limited to about 10 a second", function()
		local world, player = begin()
		local before = #world.eventsOf("Controls")
		for i = 1, 600 do
			world.send(player, REMOTE, "SetAuto", i % 2 == 0)
			world.advance(1 / 60)
		end
		assert(#world.eventsOf("Controls") - before <= 101, "more than 10 answers a second")
	end)

	test("two players fight separately, and one leaving doesn't disturb the other", function()
		local world, first = begin()
		world.advance(60)
		local second = world.join("Second")
		world.send(second, REMOTE, "Ready")
		world.advanceUntil(function()
			return second:GetAttribute("Gold") ~= nil
		end, 5)
		equal(second:GetAttribute("Gold"), 0, "the second player's gold")
		world.advance(30)
		world.leave(first)
		local gone, stayed = #world.eventsOf("Hit", first), #world.eventsOf("Hit", second)
		world.advance(30)
		equal(#world.eventsOf("Hit", first), gone, "hits sent to a player who left")
		assert(#world.eventsOf("Hit", second) > stayed, "the second player's fight stopped")
		noErrors(world)
	end)

	test("dragons attack at the same rate at 1x and 2x speed", function()
		near(averageAttackGap(2, 3), averageAttackGap(1, 3), 0.02, "Gale's seconds between attacks at 2x vs 1x")
	end)

	test("a lagging server doesn't slow the game down", function()
		local function goldAt(frameTime: number): number
			local world, player = begin(5)
			world.advance(300, frameTime)
			return player:GetAttribute("Gold")
		end
		local smooth, laggy = goldAt(1 / 60), goldAt(1 / 7)
		assert(laggy >= smooth * 0.9, `5 minutes earn {smooth} gold at 60 fps but {laggy} at 7 fps`)
	end)

	test("tapping two ultimates at once fires both", function()
		local world, player = begin()
		world.send(player, REMOTE, "SetAuto", false)
		local energy = {}
		world.onEvent(function(event)
			if event.data.energy then
				energy[event.data.dragon] = event.data.energy
			end
		end)
		assert(world.advanceUntil(function()
			local hits = world.eventsOf("Hit")
			return energy[2] == 100 and energy[3] == 100 and hits[#hits].at == world.now
				and hits[#hits].data.hp > 0
		end, 300), "the two dragons were never ready together")
		world.send(player, REMOTE, "Ultimate", 3)
		world.send(player, REMOTE, "Ultimate", 2)
		-- If the first one ends the wave, the second waits for the next enemies.
		world.advanceUntil(function()
			return #world.eventsOf("Ultimate") >= 2
		end, 5)
		equal(#world.eventsOf("Ultimate"), 2, "ultimates fired")
	end)

	test("hammering the ultimate button never beats the energy bar", function()
		local world, player = begin()
		world.send(player, REMOTE, "SetAuto", false)
		local energy = { 0, 0, 0, 0 }
		world.onEvent(function(event)
			local d = event.data
			if event.kind == "Ultimate" then
				assert(energy[d.dragon] >= 100, `dragon {d.dragon} fired with {energy[d.dragon]} energy`)
				energy[d.dragon] = 0
			elseif d.energy then
				energy[d.dragon] = d.energy
			end
		end)
		for _ = 1, 60 * 60 do
			for dragon = 1, 4 do
				world.send(player, REMOTE, "Ultimate", dragon)
				world.send(player, REMOTE, "Ultimate", dragon)
			end
			world.advance(1 / 60)
		end
		assert(#world.eventsOf("Ultimate") > 5, "no ultimates fired")
		noErrors(world)
	end)

	test("an error in one player's fight doesn't stop everyone else's", function()
		local world, player = begin()
		local other = world.join("Other")
		world.send(other, REMOTE, "Ready")
		world.advance(5)
		-- Stand in for any future bug that only one player hits.
		local setAttribute = player.SetAttribute
		rawset(player, "SetAttribute", function()
			error("simulated bug")
		end)
		world.advance(30)
		rawset(player, "SetAttribute", setAttribute)
		local before = #world.eventsOf("Hit", other)
		world.advance(30)
		assert(#world.eventsOf("Hit", other) > before, "the other player's fight froze for good")
	end)
end
