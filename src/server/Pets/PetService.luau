--!strict
-- Pets (design doc section 7, rules in docs/design/pets/pets.md, numbers in Config/Pets).
-- Pet eggs are bought with Gold and rolled here on the server; equipped pets buff the
-- whole squad. Save: data.pets = { [petId] = { count, golden } }, data.petTeam = { petId }.
-- Nothing here yields.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pets = require(Shared:WaitForChild("Config"):WaitForChild("Pets"))
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local DataService = require(script.Parent.Parent:WaitForChild("Data"):WaitForChild("DataService"))

local PetService = {}

local push: (Player) -> () = function() end
local notify: (Player, string, any) -> () = function() end
-- Roster wires these so pet news goes out on CollectionEvent with the rest.
function PetService.setNotifier(n: (Player, string, any) -> (), p: (Player) -> ())
	notify, push = n, p
end

-- What the equipped pets multiply ({ Power, AttackSpeed, Gold, EggFind }, 1 = none).
function PetService.buffs(data): { [string]: number }
	local equipped: { Pets.Equipped } = {}
	for _, id in (data.petTeam or {}) :: { string } do
		local owned = (data.pets or {})[id]
		if owned and (owned.count > 0 or owned.golden) then
			table.insert(equipped, { id = id, golden = owned.golden == true })
		end
	end
	return Pets.teamBuffs(equipped) :: any
end

function PetService.slots(data): number
	return Pets.slots(data.bestWave or 1)
end

-- Gold for one pet egg: EGG_COST_KILLS normal kills at the best wave reached.
function PetService.eggCost(data): number
	return Pets.eggCost(CombatConfig.enemyGold(math.max(1, data.bestWave or 1), "Dewblob"))
end

function PetService.buyEgg(player: Player): (boolean, string?, any)
	local data = DataService.getData(player)
	if not data then
		return false, "Loading", nil
	end
	if PetService.slots(data) < 1 then
		return false, "Locked", nil -- the Pet Nest opens with the first pet slot
	end
	local cost = PetService.eggCost(data)
	if data.gold < cost then
		return false, "NotEnoughGold", nil
	end
	data.gold -= cost
	local pet = Pets.roll(math.random(), math.random())
	data.pets[pet.id] = data.pets[pet.id] or { count = 0, golden = false }
	local owned = data.pets[pet.id]
	local isNew = owned.count == 0 and not owned.golden
	owned.count += 1
	-- A new pet takes a free slot by itself.
	if isNew and #data.petTeam < PetService.slots(data) and not table.find(data.petTeam, pet.id) then
		table.insert(data.petTeam, pet.id)
	end
	player:SetAttribute("Gold", data.gold)
	local result = { petId = pet.id, name = pet.name, rarity = pet.rarity, isNew = isNew, count = owned.count }
	notify(player, "PetHatched", result)
	push(player)
	return true, nil, result
end

function PetService.toggle(player: Player, petId: any): (boolean, string?)
	local data = DataService.getData(player)
	if not data or type(petId) ~= "string" or not data.pets[petId] then
		return false, "NotOwned"
	end
	local at = table.find(data.petTeam, petId)
	if at then
		table.remove(data.petTeam, at)
	elseif #data.petTeam < PetService.slots(data) then
		table.insert(data.petTeam, petId)
	else
		return false, "SlotsFull"
	end
	push(player)
	return true, nil
end

function PetService.merge(player: Player, petId: any): (boolean, string?)
	local data = DataService.getData(player)
	local owned = data and type(petId) == "string" and data.pets[petId]
	if not owned then
		return false, "NotOwned"
	end
	if owned.golden then
		return false, "AlreadyGolden"
	end
	if owned.count < Pets.MERGE_COUNT then
		return false, "NotEnough"
	end
	owned.count -= Pets.MERGE_COUNT
	owned.golden = true
	push(player)
	return true, nil
end

-- What the client may see.
function PetService.snapshot(data): any
	local list = {}
	for id, owned in (data.pets or {}) :: { [string]: any } do
		list[id] = { count = owned.count, golden = owned.golden == true, equipped = table.find(data.petTeam, id) ~= nil }
	end
	return {
		pets = list,
		petTeam = table.clone(data.petTeam or {}),
		petSlots = PetService.slots(data),
		petEggCost = PetService.eggCost(data),
	}
end

return PetService
