--!strict
-- Everything sold for Robux. Owned by Monetization. See docs/design/monetization/plan.md.
--
-- The ids belong to the game Dragon Hatchers (universe 10793338159), created 2026-12-23.
-- id = 0 means "not for sale": it can't be prompted and never matches a receipt.
-- robux is the planned price. UI must show the live price from
-- MarketplaceService:GetProductInfoAsync, because Roblox can change it by region.

export type Product = {
	id: number,
	robux: number,
	name: string,
	gems: number?, -- grants bought gems
	hatchTier: string?, -- grants one hatch skip of this tier
	skips: { [string]: number }?, -- grants several: tier key -> how many
}

-- What a one-time pack holds. Only fixed things: nothing random, and never Gold (it buys random eggs).
export type Pack = {
	dragonId: string, -- if this is ever "", the pack can't be sold
	gems: number,
	skips: { [string]: number }?, -- tier key -> how many
	endsAt: number?, -- unix time (UTC) after which the pack is no longer sold; nil = always sold
}

export type Pass = {
	id: number,
	robux: number,
	name: string,
	description: string,
}

local Products = {}

Products.DeveloperProducts = {
	Gems400 = { id = 3750569357, robux = 99, name = "Pouch of Gems", gems = 400 },
	Gems900 = { id = 3750569717, robux = 199, name = "Sack of Gems", gems = 900 },
	Gems2000 = { id = 3750569838, robux = 399, name = "Chest of Gems", gems = 2000 },
	Gems5500 = { id = 3750569983, robux = 999, name = "Dragon Hoard", gems = 5500 },
	Gems12000 = { id = 3750570115, robux = 1999, name = "Royal Vault", gems = 12000 },

	Hatch30m = { id = 3750570437, robux = 9, name = "Instant Hatch (up to 30 min)", hatchTier = "Up30m" },
	Hatch2h = { id = 3750570581, robux = 19, name = "Instant Hatch (up to 2 h)", hatchTier = "Up2h" },
	Hatch6h = { id = 3750570715, robux = 39, name = "Instant Hatch (up to 6 h)", hatchTier = "Up6h" },
	Hatch12h = { id = 3750570862, robux = 69, name = "Instant Hatch (up to 12 h)", hatchTier = "Up12h" },

	-- Shown with the packs. Can be bought again and again.
	HatcheryPack = { id = 3753137791, robux = 99, name = "Hatchery Pack", skips = { Up2h = 3, Up6h = 2, Up12h = 1 } },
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
		id = 2130331850,
		robux = 399,
		name = "VIP",
		description = "10 hours of offline earnings instead of 8, +10% Gold, and a VIP chat tag.",
	},
	ExtraNest = {
		id = 2132107866,
		robux = 249,
		name = "Extra Nest",
		description = "One more nest in your Hatchery, so one more egg can hatch at a time.",
	},
	AutoHatch = {
		id = 2129049682,
		robux = 199,
		name = "Auto-Hatch",
		description = "Eggs from your bag go into free nests on their own.",
	},
	Speed3x = {
		id = 2130697843,
		robux = 99,
		name = "3x Speed Early",
		description = "Use 3x speed right away. Everyone unlocks 3x speed for free at world 3.",
	},
	StarterPack = {
		id = 2128939245,
		robux = 199,
		name = "Starter Pack",
		description = "The Epic dragon Sunpetal and 500 Gems. One per player.",
	},
	-- Limited: Products.Packs says when it ends.
	LaunchPack = {
		id = 2133550201,
		robux = 399,
		name = "Launch Pack",
		description = "The Legendary dragon Blazehorn, 2,500 Gems and 5 Instant Hatches (up to 2 h). One per player. Sold until January 3, 2027.",
	},
	FrostPack = {
		id = 2133759076,
		robux = 299,
		name = "Frost Pack",
		description = "The Epic dragon Crystalmane and 1,200 Gems. One per player.",
	},
	GlacierPack = {
		id = 2133886771,
		robux = 699,
		name = "Glacier Pack",
		description = "The Legendary dragon Glaciarch and 4,000 Gems. One per player.",
	},
	-- Sold only while its season runs (Config/Season); the server checks the dates.
	Season1 = {
		id = 2132933701,
		robux = 499,
		name = "Season 1 Pass",
		description = "Raise Sugarmaw, a Mythic dragon that grows as you play, and unlock the pass rewards of all 30 levels. Season 1 ends on February 14, 2027.",
	},
} :: { [string]: Pass }

-- What each pass changes while it is owned or on a free trial.
Products.PassEffects = {
	VIP = { offlineCapHours = 10, goldMultiplier = 1.1 },
	ExtraNest = { extraNests = 1 },
	AutoHatch = { autoHatch = true },
	Speed3x = { maxSpeed = 3 },
} :: { [string]: { offlineCapHours: number?, goldMultiplier: number?, extraNests: number?, autoHatch: boolean?, maxSpeed: number? } }

-- What each pack pass gives. Granted once per player, and only when the pass is really bought
-- (never on a free trial).
Products.Packs = {
	StarterPack = { dragonId = "Sunpetal", gems = 500 },
	LaunchPack = {
		dragonId = "Blazehorn",
		gems = 2500,
		skips = { Up2h = 5 },
		endsAt = 1799020800, -- 2027-01-04 00:00 UTC, so January 3 is the last day
	},
	FrostPack = { dragonId = "Crystalmane", gems = 1200 },
	GlacierPack = { dragonId = "Glaciarch", gems = 4000 },
} :: { [string]: Pack }

return Products
