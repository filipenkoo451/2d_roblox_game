--!strict
-- Helpers for specs that talk to the server the way a player's client does.

local FakeRoblox = require("./FakeRoblox")

local Player = {}

function Player.server(cloud: any?, jobId: string?, startAt: number?): (any, any)
	local world = FakeRoblox.start(1, { cloud = cloud, jobId = jobId, startAt = startAt })
	return world, {
		Roster = world.module("ServerScriptService", "Server", "Dragons", "Roster"),
		Gear = world.module("ServerScriptService", "Server", "Gear", "GearService"),
		Data = world.module("ServerScriptService", "Server", "Data", "DataService"),
		Pets = world.module("ServerScriptService", "Server", "Pets", "PetService"),
		PetConfig = world.module("ReplicatedStorage", "Shared", "Config", "Pets"),
	}
end

function Player.join(world: any, name: string): any
	local player = world.join(name)
	world.send(player, "CombatEvent", "Ready")
	world.advance(2)
	return player
end

-- One request, spaced out so the rate limit never gets in the way.
function Player.ask(world: any, player: any, action: any, payload: any?): any
	world.advance(0.3)
	return world.invoke(player, "CollectionRequest", action, payload)
end

return Player
