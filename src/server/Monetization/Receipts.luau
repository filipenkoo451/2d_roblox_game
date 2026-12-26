--!strict
-- Exactly-once grants for developer products. Pure logic: the caller passes in the save
-- table and a save function. The purchase id and the grant are written to the same save,
-- so a crash either keeps both or neither, and a repeated receipt is recognised.

local Wallet = require(script.Parent:WaitForChild("Wallet"))

export type Outcome = "granted" | "retry"

local Receipts = {}

-- Roblox redelivers a receipt until it is confirmed, so an old id only matters while it
-- is unconfirmed. 200 purchases of headroom is far more than can be pending at once.
Receipts.KEEP = 200

function Receipts.has(data: Wallet.Data, purchaseId: string): boolean
	return table.find(data.receipts, purchaseId) ~= nil
end

function Receipts.findProduct(products: any, productId: number): (string?, any)
	if productId == 0 then
		return nil, nil -- placeholder id
	end
	for key, product in products.DeveloperProducts do
		if product.id == productId then
			return key, product
		end
	end
	return nil, nil
end

-- Adds what the product gives and remembers the purchase. Never yields.
-- Returns false when this purchase was already applied.
function Receipts.apply(data: Wallet.Data, product: any, purchaseId: string): boolean
	if Receipts.has(data, purchaseId) then
		return false
	end
	assert(product.gems or product.hatchTier or product.skips, "product grants nothing")
	if product.gems then
		Wallet.addBought(data, product.gems)
	end
	if product.hatchTier then
		Wallet.addSkips(data, { [product.hatchTier] = 1 })
	end
	if product.skips then
		Wallet.addSkips(data, product.skips)
	end
	table.insert(data.receipts, purchaseId)
	while #data.receipts > Receipts.KEEP do
		table.remove(data.receipts, 1)
	end
	return true
end

-- Applies the purchase if it is new, then confirms only once the save is durable.
-- A repeated receipt saves again before confirming, because the first save may have failed.
function Receipts.process(
	data: Wallet.Data,
	product: any,
	purchaseId: string,
	saveNow: () -> boolean,
	onApplied: (() -> ())?
): Outcome
	local isNew = Receipts.apply(data, product, purchaseId)
	if isNew and onApplied then
		onApplied()
	end
	return if saveNow() then "granted" else "retry"
end

return Receipts
