--!strict
-- Requests a cheater could make up, found in the security check before launch (2026-12-25).

local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal, noErrors = Suite.test, Suite.equal, Suite.noErrors

local function count(list: any): number
	local n = 0
	for _ in list do
		n += 1
	end
	return n
end

return function()
	test("Security: fusing a list with a hole never fuses two pieces", function()
		local world, m = Player.server()
		local player = Player.join(world, "Fuser")
		local data = m.Data.getData(player)
		local a = m.Gear.give(player, "Common", "Test", "Helm")
		local c = m.Gear.give(player, "Common", "Test", "Helm")
		assert(a and c, "no gear given")
		local before = count(data.gear)
		local holed: { any } = { a, nil, c } -- a literal: # is 3
		assert(#holed == 3, `the test list has # {#holed}`)
		local answer = Player.ask(world, player, "FuseGear", { gearUids = holed })
		equal(answer.ok, false, "fusing { a, nil, c }")
		equal(count(data.gear), before, "no piece spent")
		equal(data.gear[a] ~= nil and data.gear[c] ~= nil, true, "both pieces still there")
		noErrors(world)
	end)
end
