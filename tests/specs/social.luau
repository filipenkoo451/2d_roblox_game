--!strict
-- Things players share: the friends boost and the global leaderboards.

local FakeRoblox = require("../lib/FakeRoblox")
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, near, noErrors = Suite.test, Suite.equal, Suite.near, Suite.noErrors
local ask = Player.ask

local function starter(world: any, name: string): any
	local player = Player.join(world, name)
	ask(world, player, "ChooseStarter", { dragonId = "Ember" })
	world.advance(1)
	return player
end

return function()
	test("each friend in the server gives 10% more damage, at most 30%, and leaving takes it back", function()
		local world = Player.server()
		for _, name in { "F1", "F2", "F3", "F4" } do
			world.befriend("Host", name)
		end
		local host = starter(world, "Host")
		starter(world, "Stranger")
		equal(host:GetAttribute("FriendBoost"), 0, "the boost with a stranger")

		local friends = {}
		for i, expected in { 0.1, 0.2, 0.3, 0.3 } do
			friends[i] = Player.join(world, "F" .. i)
			near(host:GetAttribute("FriendBoost"), expected, 1e-9, `the boost with {i} friends`)
			equal(host:GetAttribute("FriendsHere"), i, "friends counted")
			near(friends[i]:GetAttribute("FriendBoost"), 0.1, 1e-9, "the friend's own boost")
		end
		for i, friend in friends do
			world.leave(friend)
			world.advance(1)
			near(host:GetAttribute("FriendBoost"), math.min(0.3, 0.1 * (4 - i)), 1e-9, `the boost after {i} left`)
		end
		noErrors(world)
	end)

	test("the friends boost really makes hits stronger", function()
		local function averageHit(withFriends: boolean): number
			local world, m = Player.server()
			if withFriends then
				for _, name in { "F1", "F2", "F3" } do
					world.befriend("Host", name)
				end
			end
			local host = starter(world, "Host")
			for _, name in { "F1", "F2", "F3" } do
				Player.join(world, name)
			end
			m.Data.getData(host).level = 1
			local total, hits = 0, 0
			for _ = 1, 120 do
				world.advance(1)
				local data = m.Data.getData(host)
				data.level, data.wave = 1, 1 -- the same squad all the way
				data.team = { data.counters.starterUid }
			end
			for _, event in world.eventsOf("Hit", host) do
				if not event.data.crit then
					total += event.data.damage
					hits += 1
				end
			end
			assert(hits > 20, `only {hits} hits to compare`)
			noErrors(world)
			return total / hits
		end
		near(averageHit(true) / averageHit(false), 1.3, 0.1, "damage with 3 friends against alone")
	end)

	test("when Roblox can't say who is a friend, the game runs on without the boost", function()
		local world = Player.server()
		world.befriend("Host", "F1")
		world.friendsFail = true
		local host = starter(world, "Host")
		Player.join(world, "F1")
		world.advance(20)
		equal(host:GetAttribute("FriendBoost"), 0, "the boost")
		assert(#world.eventsOf("WaveCleared", host) > 0, "the fight goes on")
		noErrors(world)
	end)

	test("best waves reach the leaderboard, best first, with your own rank", function()
		local world, m = Player.server()
		local waves = { Low = 12, High = 48, Mid = 30 }
		local players = {}
		for name, wave in waves do
			players[name] = starter(world, name)
			m.Data.getData(players[name]).bestByWorld = { ["1"] = wave }
		end
		world.advance(70)
		local reply = ask(world, players.Mid, "GetLeaderboard", { board = "Wave1" })
		equal(reply.ok, true, "the request")
		local board = reply.leaderboard
		equal(#board.entries, 3, "players on the board")
		for i, name in { "High", "Mid", "Low" } do
			equal(board.entries[i].name, name, `place {i}`)
			equal(board.entries[i].rank, i, "its rank")
		end
		equal(board.mine.rank, 2, "your own rank")
		equal(#ask(world, players.Mid, "GetLeaderboard", { board = "Wave2" }).leaderboard.entries, 0, "a board nobody is on")
		noErrors(world)
	end)

	test("a better score is saved when leaving, and the next server sees it", function()
		local cloud = FakeRoblox.newCloud()
		local world, m = Player.server(cloud, "a")
		local player = starter(world, "Leaver")
		m.Data.getData(player).bestByWorld = { ["1"] = 21 }
		world.leave(player)
		world.advance(5)
		noErrors(world)
		local next = Player.server(cloud, "b")
		local other = starter(next, "Reader")
		local board = ask(next, other, "GetLeaderboard", { board = "Wave1" }).leaderboard
		equal(board.entries[1].value, 21, "the best wave")
		noErrors(next)
	end)

	test("scores are only written when they went up", function()
		local cloud = FakeRoblox.newCloud()
		local world, m = Player.server(cloud)
		local player = starter(world, "Idler")
		m.Data.getData(player).bestByWorld = { ["1"] = 49 }
		world.advance(65)
		local before = cloud.orderedCalls
		assert(before > 0, "nothing was written")
		world.send(player, "CombatEvent", "SetPaused", true)
		world.advance(300)
		equal(cloud.orderedCalls, before, "calls while nothing changes")
	end)

	test("bad leaderboard requests are refused, and a broken store never stops the game", function()
		local cloud = FakeRoblox.newCloud()
		local world = Player.server(cloud)
		local player = starter(world, "Cheater")
		for _, bad in { "Nope", 1, {}, true, "wave1" } :: { any } do
			equal(ask(world, player, "GetLeaderboard", { board = bad }).ok, false, `board {bad}`)
		end
		equal(ask(world, player, "GetLeaderboard", "Wave1").ok, false, "a request that isn't a table")
		cloud.failing = true
		equal(ask(world, player, "GetLeaderboard", { board = "Wave1" }).ok, true, "asking while the store is down")
		local waves = #world.eventsOf("WaveCleared", player)
		world.advance(200)
		assert(#world.eventsOf("WaveCleared", player) > waves, "the fight goes on")
		noErrors(world)
	end)

	test("without data stores the boards are empty and say so", function()
		local world = FakeRoblox.start(1, { noDataStores = true, studio = true })
		local player = starter(world, "Studio")
		local reply = ask(world, player, "GetLeaderboard", { board = "Wave1" })
		equal(reply.ok, true, "the request")
		equal(reply.leaderboard.enabled, false, "enabled")
		noErrors(world)
	end)

	test("huge late-game world boss damage still fits on the leaderboard", function()
		local cloud = FakeRoblox.newCloud()
		local world, m = Player.server(cloud)
		local player = starter(world, "Titan")
		m.Data.getData(player).counters.wbBestDamage = 5e21
		world.advance(70)
		local board = ask(world, player, "GetLeaderboard", { board = "WorldBoss" }).leaderboard
		equal(#board.entries, 1, "entries on the board")
	end)

	Suite.knownBug("BUG-057", "late-game players are still ranked by their real world boss damage", function()
		local world, m = Player.server()
		local damage = { Good = 3e19, Best = 6e27, Weak = 4e16 }
		local players = {}
		for name, best in damage do
			players[name] = starter(world, name)
			m.Data.getData(players[name]).counters.wbBestDamage = best
		end
		world.advance(70)
		local entries = ask(world, players.Good, "GetLeaderboard", { board = "WorldBoss" }).leaderboard.entries
		equal(#entries, 3, "entries on the board")
		for i, name in { "Best", "Good", "Weak" } do
			equal(entries[i].name, name, `place {i}`)
			near(entries[i].value / damage[name], 1, 0.01, `{name}'s damage on the board, as a share of the real one`)
		end
		noErrors(world)
	end)
end
