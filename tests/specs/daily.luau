--!strict
-- Daily login gifts and quests: once a day, on the server's clock, never twice.

local FakeRoblox = require("../lib/FakeRoblox")
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors
local ask = Player.ask

local DAY = 86400


return function()
	test("the login gift pays once a day, even after a rejoin", function()
		local cloud = FakeRoblox.newCloud()
		local world, m = Player.server(cloud, "A")
		local player = Player.join(world, "Regular")
		local first = ask(world, player, "ClaimLogin")
		equal(first.ok, true, "the first gift")
		equal(first.reward.given.gems, 30, "gems on day 1")
		equal(ask(world, player, "ClaimLogin").error, "AlreadyClaimed", "a second gift")
		equal(m.Data.getData(player).login.claims, 1, "gifts taken")
		world.leave(player)
		world.advance(10)

		local world2 = Player.server(cloud, "B", world.now + 60)
		local again = Player.join(world2, "Regular")
		equal(ask(world2, again, "ClaimLogin").error, "AlreadyClaimed", "a gift after a rejoin")
		world2.leave(again)
		world2.advance(10)

		local world3 = Player.server(cloud, "C", world2.now + 3 * DAY)
		local later = Player.join(world3, "Regular")
		local second = ask(world3, later, "ClaimLogin")
		equal(second.ok, true, "a gift three days later")
		equal(second.reward.day, 2, "missed days don't reset the calendar")
		noErrors(world)
		noErrors(world2)
		noErrors(world3)
	end)

	test("quests pay once, and only when they are done", function()
		local world, m = Player.server()
		local player = Player.join(world, "Quester")
		local data = m.Data.getData(player)
		world.send(player, "CombatEvent", "SetPaused", true)
		local quests = ask(world, player, "GetState").state.daily.quests
		equal(#quests, 3, "quests today")
		equal(ask(world, player, "ClaimDailyBonus").error, "NotDone", "the bonus before the quests")
		for _, payload in { false, 5, {}, { questId = {} }, { questId = "Nope" } } :: { any } do
			equal(ask(world, player, "ClaimQuest", payload).ok, false, "a bad quest request")
		end
		for i, quest in quests do
			equal(ask(world, player, "ClaimQuest", { questId = quest.id }).error, "NotDone", `{quest.id} too early`)
			data.daily.quests[i].progress = data.daily.quests[i].goal
			equal(ask(world, player, "ClaimQuest", { questId = quest.id }).ok, true, `{quest.id} when done`)
			equal(ask(world, player, "ClaimQuest", { questId = quest.id }).error, "AlreadyClaimed", `{quest.id} twice`)
		end
		equal(ask(world, player, "ClaimDailyBonus").ok, true, "the bonus")
		equal(ask(world, player, "ClaimDailyBonus").error, "AlreadyClaimed", "the bonus twice")
		equal(data.counters.secretKeys, 1, "Secret Keys")
		noErrors(world)
	end)

	test("fighting moves the quest bars", function()
		local world = Player.server()
		local player = Player.join(world, "Fighter")
		world.advance(60)
		local moved = false
		for _, quest in ask(world, player, "GetState").state.daily.quests do
			moved = moved or quest.progress > 0
		end
		equal(moved, true, "a quest moved after a minute of fighting")
		noErrors(world)
	end)

	test("a login egg isn't lost when the egg bag is full", function()
		local world, m = Player.server()
		local player = Player.join(world, "Hoarder")
		local data = m.Data.getData(player)
		while m.Roster.giveEgg(player, "Common", 1, "Test") do
		end
		data.login = { lastDay = "", claims = 3 } -- the next gift is an egg
		local result = ask(world, player, "ClaimLogin")
		assert(not result.ok or result.reward.given.egg, "the gift was marked as taken, but no egg was given")
	end)

	test("weekly quests pay once, and the bonus needs all three", function()
		local world, m = Player.server()
		local player = Player.join(world, "Weekly")
		local data = m.Data.getData(player)
		world.send(player, "CombatEvent", "SetPaused", true)
		local quests = ask(world, player, "GetState").state.daily.weekly.quests
		equal(#quests, 3, "quests this week")
		for _, payload in { false, 5, {}, { questId = {} }, { questId = "Nope" } } :: { any } do
			equal(ask(world, player, "ClaimWeeklyQuest", payload).ok, false, "a bad quest request")
		end
		equal(ask(world, player, "ClaimQuest", { questId = quests[1].id }).ok, false, "a weekly quest claimed as a daily one")
		for i, quest in quests do
			equal(ask(world, player, "ClaimWeeklyBonus").error, "NotDone", "the bonus too early")
			equal(ask(world, player, "ClaimWeeklyQuest", { questId = quest.id }).error, "NotDone", `{quest.id} too early`)
			data.weekly.quests[i].progress = data.weekly.quests[i].goal
			local gems = player:GetAttribute("Gems")
			equal(ask(world, player, "ClaimWeeklyQuest", { questId = quest.id }).ok, true, `{quest.id} when done`)
			equal(player:GetAttribute("Gems") - gems, quest.reward.gems, `gems for {quest.id}`)
			equal(ask(world, player, "ClaimWeeklyQuest", { questId = quest.id }).error, "AlreadyClaimed", `{quest.id} twice`)
		end
		equal(ask(world, player, "ClaimWeeklyBonus").ok, true, "the bonus")
		equal(ask(world, player, "ClaimWeeklyBonus").error, "AlreadyClaimed", "the bonus twice")
		equal(data.counters.secretKeys, 1, "Secret Keys")
		noErrors(world)
	end)

	test("a full egg bag keeps the weekly bonus for later", function()
		local world, m = Player.server()
		local player = Player.join(world, "Hoarder")
		local data = m.Data.getData(player)
		ask(world, player, "GetState")
		for _, quest in data.weekly.quests do
			quest.claimed = true
		end
		while m.Roster.giveEgg(player, "Common", 1, "Test") do
		end
		equal(ask(world, player, "ClaimWeeklyBonus").error, "EggsFull", "the bonus with a full bag")
		data.eggs[(next(data.eggs))] = nil
		equal(ask(world, player, "ClaimWeeklyBonus").ok, true, "the bonus with room")
	end)

	-- The test clock starts on a Friday morning, UTC.
	test("weekly quests last the week, through rejoins, and change on Monday", function()
		local cloud = FakeRoblox.newCloud()
		local world, m = Player.server(cloud, "A")
		local player = Player.join(world, "Weekly")
		ask(world, player, "ChooseStarter", { dragonId = "Emberling" })
		world.advance(300)
		local weekly = ask(world, player, "GetState").state.daily.weekly
		local moved = 0
		for _, quest in m.Data.getData(player).weekly.quests do
			moved += quest.progress
		end
		assert(moved > 0, "five minutes of fighting moved no weekly quest")
		local left = weekly.resetsAt - (1_800_000_000 + world.now)
		assert(left > 2 * DAY and left < 3 * DAY, `resets in {left / DAY} days`)
		world.leave(player)
		world.advance(10)

		local sunday, m2 = Player.server(cloud, "B", 2 * DAY)
		local again = Player.join(sunday, "Weekly")
		local kept = 0
		for _, quest in m2.Data.getData(again).weekly.quests do
			kept += quest.progress
		end
		assert(kept >= moved, `progress on Sunday: {kept}, it was {moved}`)
		equal(ask(sunday, again, "GetState").state.daily.weekly.resetsAt, weekly.resetsAt, "the same reset")
		sunday.leave(again)
		sunday.advance(10)

		local monday, m3 = Player.server(cloud, "C", 3 * DAY)
		local later = Player.join(monday, "Weekly")
		monday.send(later, "CombatEvent", "SetPaused", true)
		equal(ask(monday, later, "GetState").state.daily.weekly.resetsAt, weekly.resetsAt + 7 * DAY, "the next reset")
		local fresh = 0
		for _, quest in m3.Data.getData(later).weekly.quests do
			fresh += quest.progress
		end
		assert(fresh < moved, `progress on Monday: {fresh}`)
		noErrors(world)
		noErrors(sunday)
		noErrors(monday)
	end)
end
