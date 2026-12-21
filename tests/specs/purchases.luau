--!strict
-- Purchases against the real save system: Robux must never be taken without the goods,
-- and never pay out twice. The monetization area has its own tests for the details.

local FakeRoblox = require("../lib/FakeRoblox")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors

local PRODUCT = 5001

local function server(cloud, jobId: string, startAt: number?)
	local world = FakeRoblox.start(1, { cloud = cloud, jobId = jobId, startAt = startAt })
	-- The real ids are 0 until the products exist on Roblox.
	world.module("ReplicatedStorage", "Shared", "Config", "Products").DeveloperProducts.Gems400.id = PRODUCT
	return world
end

local function join(world, name: string): any
	local player = world.join(name)
	world.send(player, "CombatEvent", "Ready")
	world.advance(2)
	return player
end

local function gems(save): number
	local wallet = save.data.monetization
	return if wallet then wallet.boughtGems + wallet.earnedGems else 0
end

return function()
	test("a purchase is saved before Roblox is told it worked", function()
		local cloud = FakeRoblox.newCloud()
		local world = server(cloud, "A")
		local player = join(world, "Buyer")
		local receipt = world.receipt(player, PRODUCT, "p1")
		equal(receipt.decision, nil, "the answer before the save finished")
		world.advance(2)
		equal(receipt.decision, "PurchaseGranted", "the answer")
		equal(gems(world.saved(player)), 400, "Gems in the save")
		equal(player:GetAttribute("Gems"), 400, "Gems on the HUD")
		world.advance(30)
		equal(player:GetAttribute("Gems"), 400, "Gems on the HUD after more fighting")
		noErrors(world)
	end)

	test("a purchase during an outage waits, then pays exactly once", function()
		local cloud = FakeRoblox.newCloud()
		local world = server(cloud, "A")
		local player = join(world, "Buyer")
		cloud.failing = true
		local first = world.receipt(player, PRODUCT, "p1")
		world.advance(3)
		equal(first.decision, "NotProcessedYet", "the answer during the outage")
		cloud.failing = false
		world.leave(player)
		world.advance(10)

		local second = server(cloud, "B", world.now)
		local again = join(second, "Buyer")
		local retry = second.receipt(again, PRODUCT, "p1")
		second.advance(2)
		equal(retry.decision, "PurchaseGranted", "the answer on the retry")
		equal(gems(second.saved(again)), 400, "Gems after both receipts")
	end)

	test("a server crash right after a purchase loses nothing", function()
		local cloud = FakeRoblox.newCloud()
		local world = server(cloud, "A")
		local player = join(world, "Buyer")
		local receipt = world.receipt(player, PRODUCT, "p1")
		world.advance(1)
		equal(receipt.decision, "PurchaseGranted", "the answer")
		-- The server is gone. The save is read again once its lock is old.
		local second = server(cloud, "B", 400)
		local again = join(second, "Buyer")
		equal(again:GetAttribute("Gems"), 400, "Gems after the crash")
	end)

	test("a receipt that arrives before the save has loaded still pays", function()
		local cloud = FakeRoblox.newCloud()
		cloud.latency = 1
		local world = server(cloud, "A")
		local player = world.join("Buyer")
		local receipt = world.receipt(player, PRODUCT, "p1")
		world.advance(5)
		equal(receipt.decision, "PurchaseGranted", "the answer")
		equal(gems(world.saved(player)), 400, "Gems in the save")
	end)

	test("buying requests from a cheater never give anything for free", function()
		local world = server(FakeRoblox.newCloud(), "A")
		local player = join(world, "Cheater")
		local junk: { any } = {
			0 / 0, -1, "x", {}, { key = "Gems400", amount = 1e9 }, { key = 5 }, { count = -10, bannerId = "Standard" },
			{ count = 10, bannerId = "Standard", free = true }, { dragonId = "x", bannerId = "Standard" },
			{ eggUid = "x", with = "Gems" }, { eggUid = {}, with = "Skip" },
		}
		for _, action in { "Summon", "ExchangeDust", "QuoteHatchSkip", "SkipHatch", "BuyGems", "BuyPass", "GetState", "addEarnedGems", 5 } :: { any } do
			for _, payload in junk do
				world.invoke(player, "MonetizationRequest", action, payload)
				world.advance(0.25)
			end
		end
		equal(player:GetAttribute("Gems"), 0, "Gems")
		noErrors(world)
	end)
end
