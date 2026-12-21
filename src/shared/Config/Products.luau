--!strict
-- Everything sold for Robux. Owned by Monetization. See docs/design/monetization/plan.md.
--
-- id = 0 is a placeholder: the product does not exist on Roblox yet, can't be prompted
-- and never matches a receipt. Real ids go in only after Filip approves creating them.
-- robux is the planned price. UI must show the live price from
-- MarketplaceService:GetProductInfoAsync, because Roblox can change it by region.

export type Product = {
	id: number,
	robux: number,
	name: string,
	gems: number?, -- grants bought gems
	hatchTier: string?, -- grants one hatch skip of this tier
}

export type Pass = {
	id: number,
	robux: number,
	name: string,
	description: string,
}

local Products = {}

Products.DeveloperProducts = {
	Gems400 = { id = 0, robux = 99, name = "Pouch of Gems", gems = 400 },
	Gems900 = { id = 0, robux = 199, name = "Sack of Gems", gems = 900 },
	Gems2000 = { id = 0, robux = 399, name = "Chest of Gems", gems = 2000 },
	Gems5500 = { id = 0, robux = 999, name = "Dragon Hoard", gems = 5500 },
	Gems12000 = { id = 0, robux = 1999, name = "Royal Vault", gems = 12000 },

	Hatch30m = { id = 0, robux = 9, name = "Instant Hatch (up to 30 min)", hatchTier = "Up30m" },
	Hatch2h = { id = 0, robux = 19, name = "Instant Hatch (up to 2 h)", hatchTier = "Up2h" },
	Hatch6h = { id = 0, robux = 39, name = "Instant Hatch (up to 6 h)", hatchTier = "Up6h" },
	Hatch12h = { id = 0, robux = 69, name = "Instant Hatch (up to 12 h)", hatchTier = "Up12h" },
} :: { [string]: Product }

-- Cheapest first. A skip works on any egg with this much time left or less.
Products.HatchTiers = {
	{ key = "Up30m", maxSeconds = 30 * 60, gems = 25, product = "Hatch30m" },
	{ key = "Up2h", maxSeconds = 2 * 3600, gems = 60, product = "Hatch2h" },
	{ key = "Up6h", maxSeconds = 6 * 3600, gems = 150, product = "Hatch6h" },
	{ key = "Up12h", maxSeconds = 12 * 3600, gems = 250, product = "Hatch12h" },
}

Products.Passes = {
	VIP = {
		id = 0,
		robux = 399,
		name = "VIP",
		description = "10 hours of offline earnings instead of 8, +10% Gold, and a VIP chat tag.",
	},
	ExtraNest = {
		id = 0,
		robux = 249,
		name = "Extra Nest",
		description = "One more nest in your Hatchery, so one more egg can hatch at a time.",
	},
	AutoHatch = {
		id = 0,
		robux = 199,
		name = "Auto-Hatch",
		description = "Eggs from your bag go into free nests on their own.",
	},
	Speed3x = {
		id = 0,
		robux = 99,
		name = "3x Speed Early",
		description = "Use 3x speed right away. Everyone unlocks 3x speed for free at world 3.",
	},
	StarterPack = {
		id = 0,
		robux = 199,
		name = "Starter Pack",
		description = "A set Epic dragon, shown before you buy, and 500 Gems. One per player.",
	},
} :: { [string]: Pass }

-- What each pass changes while it is owned or on a free trial.
Products.PassEffects = {
	VIP = { offlineCapHours = 10, goldMultiplier = 1.1 },
	ExtraNest = { extraNests = 1 },
	AutoHatch = { autoHatch = true },
	Speed3x = { maxSpeed = 3 },
} :: { [string]: { offlineCapHours: number?, goldMultiplier: number?, extraNests: number?, autoHatch: boolean?, maxSpeed: number? } }

-- Granted once, and only when the pass is really bought (never on a free trial).
-- dragonId is "" until the dragon area picks the Epic; the pass stays unsellable until then.
Products.StarterPack = {
	dragonId = "",
	gems = 500,
}

return Products
