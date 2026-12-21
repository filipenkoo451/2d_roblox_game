--!strict
-- Server boot: starts the services in order. Combat runs in its own script and
-- waits for each player's save through DataService.

local ServerScriptService = game:GetService("ServerScriptService")

local Server = ServerScriptService:WaitForChild("Server")
local DataService = require(Server:WaitForChild("Data"):WaitForChild("DataService"))

DataService.start()

-- Monetization (owned by the monetization area) plugs into the save system here.
-- It starts only once its module exists, so the game runs without it.
local monetizationFolder = Server:FindFirstChild("Monetization")
local monetizationModule = monetizationFolder and monetizationFolder:FindFirstChild("MonetizationService")
if monetizationModule and monetizationModule:IsA("ModuleScript") then
	local MonetizationService = (require :: any)(monetizationModule)
	MonetizationService.start({
		getData = DataService.getData,
		saveNow = DataService.saveNow,
		-- grantDragons, getEgg and skipHatch are added by the egg system (see Eggs/EggService).
	})
end
