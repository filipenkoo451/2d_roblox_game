--!strict
-- Picks and pays for hatch skips. Pure, never yields.

local Wallet = require(script.Parent:WaitForChild("Wallet"))

local HatchSkip = {}

-- The cheapest tier that covers the time left, or nil if there is nothing to skip.
function HatchSkip.tierFor(products: any, secondsLeft: number): any?
	if not (secondsLeft > 0) then
		return nil
	end
	for _, tier in products.HatchTiers do
		if secondsLeft <= tier.maxSeconds then
			return tier
		end
	end
	return nil
end

-- The smallest unused skip that covers the time left, or nil.
function HatchSkip.ownedTier(products: any, data: Wallet.Data, secondsLeft: number): any?
	if not (secondsLeft > 0) then
		return nil
	end
	for _, tier in products.HatchTiers do
		if secondsLeft <= tier.maxSeconds and (data.hatchSkips[tier.key] or 0) > 0 then
			return tier
		end
	end
	return nil
end

return HatchSkip
