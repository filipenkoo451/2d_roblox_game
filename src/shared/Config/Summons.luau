--!strict
-- Summon Altar numbers. The server rolls with these exact weights and the UI shows
-- odds computed from the same table, so shown odds and real odds can't drift apart.
-- Owned by Monetization. See docs/design/monetization/plan.md.

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Secret"

export type Banner = {
	name: string,
	weights: { [string]: number }, -- integer weights, must add up to TOTAL_WEIGHT
	pityGroup: string, -- banners in the same group share pity counters
	startsAt: number?, -- unix time (UTC); nil = always open
	endsAt: number?,
	normalWeights: { [string]: number }?, -- boosted banners: the usual rates, shown next to the boosted ones
	featured: { [string]: string }?, -- rarity -> dragon id that gets FEATURED_SHARE of that rarity
}

local Summons = {}

Summons.RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" } :: { string }
Summons.TOTAL_WEIGHT = 10000 -- 1 weight = 0.01%

Summons.COST_SINGLE = 100
Summons.COST_TEN = 900
Summons.TEN_PULL_MINIMUM = "Rare" -- the 10th roll of a 10-summon is lifted to this if the first 9 were all lower

-- Pity: on the Nth summon without this rarity or better, a lower roll is lifted to this rarity.
Summons.PITY = {
	{ rarity = "Mythic", at = 300 },
	{ rarity = "Legendary", at = 80 },
}

Summons.FEATURED_SHARE = 0.5

Summons.DUST_PER_SUMMON = 1
Summons.DUST_EXCHANGE_COST = 600
Summons.DUST_EXCHANGE_RARITY = "Mythic"

Summons.FREE_PER_DAY = 1 -- free single summons per UTC day, on the standard banner
Summons.FREE_BANNER = "Standard"

Summons.Banners = {
	Standard = {
		name = "Summon Altar",
		pityGroup = "Standard",
		weights = {
			Common = 5000,
			Uncommon = 2800,
			Rare = 1500,
			Epic = 550,
			Legendary = 130,
			Mythic = 18,
			Secret = 2,
		},
	},
} :: { [string]: Banner }

return Summons
