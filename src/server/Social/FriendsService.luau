--!strict
--!nolint DeprecatedApi
-- Friends boost (design doc 14): +10% damage for each Roblox friend in the same server,
-- up to +30% (numbers in CombatConfig.FriendsBoost). Counted when anyone joins or
-- leaves; shown to the HUD as the player attributes FriendsHere and FriendBoost.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig"))

local FriendsService = {}

local friendsOf: { [Player]: { [number]: boolean } } = {} -- who each player is friends with here
local listeners: { (Player) -> () } = {}

-- Called with a player whose boost changed (CombatService refreshes the squad).
function FriendsService.onChanged(fn: (Player) -> ())
	table.insert(listeners, fn)
end

local function count(player: Player): number
	local n = 0
	for _ in (friendsOf[player] or {}) :: { [any]: boolean } do
		n += 1
	end
	return n
end

-- The damage bonus now: 0.1 per friend here, at most 0.3.
function FriendsService.boost(player: Player?): number
	if not player then
		return 0
	end
	local b = Config.FriendsBoost
	return math.min(b.max, b.perFriend * count(player))
end

local function publish(player: Player)
	if player.Parent ~= Players then
		return
	end
	player:SetAttribute("FriendsHere", count(player))
	player:SetAttribute("FriendBoost", FriendsService.boost(player))
	for _, fn in listeners do
		task.spawn(fn, player)
	end
end

-- IsFriendsWith yields and can fail; a failure counts as "not friends".
local function areFriends(a: Player, b: Player): boolean
	local ok, result = pcall(function()
		return a:IsFriendsWith(b.UserId)
	end)
	return ok and result == true
end

local function joined(player: Player)
	friendsOf[player] = friendsOf[player] or {}
	for _, other in Players:GetPlayers() do
		if other ~= player and friendsOf[other] and areFriends(player, other) then
			if friendsOf[player] and friendsOf[other] then -- either may have left meanwhile
				friendsOf[player][other.UserId] = true
				friendsOf[other][player.UserId] = true
				publish(other)
			end
		end
	end
	publish(player)
end

Players.PlayerAdded:Connect(joined)
for _, player in Players:GetPlayers() do
	task.spawn(joined, player)
end

Players.PlayerRemoving:Connect(function(player)
	friendsOf[player] = nil
	for other, set in friendsOf do
		if set[player.UserId] then
			set[player.UserId] = nil
			publish(other)
		end
	end
end)

return FriendsService
