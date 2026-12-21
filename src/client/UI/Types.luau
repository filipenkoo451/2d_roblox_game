--!strict
-- The data the screens read and the requests they send. docs/design/ui/data-interface.md
-- explains how to connect it. The UI never changes game state itself.

export type Fighter = { hp: number, maxHp: number, energy: number } -- energy is 0 to 1

export type Dragon = {
	uid: string,
	name: string,
	art: string, -- key in shared/SpriteSheets
	rarity: string,
	element: string,
	role: string,
	level: number,
	maxLevel: number,
	stars: number, -- 0 to 5
	hp: number,
	power: number,
	levelCost: number, -- gold for the next level
	gearSlots: number, -- how many slots its rarity unlocks
}

export type Gear = {
	uid: string,
	name: string,
	slot: string, -- id from UiTheme.GearSlots
	rarity: string,
	level: number,
	maxLevel: number,
	stat: string, -- main stat, ready to show: "+120 HEALTH"
	bonuses: { string },
	ability: string?,
	abilityText: string?,
	wornBy: string?, -- dragon uid
	upgradeCost: number, -- gold
	salvage: number, -- essence you get back
}

export type Egg = { uid: string, rarity: string, name: string, hatchTime: number }

export type Nest = {
	unlocked: boolean,
	unlockText: string?, -- "WAVE 30"
	egg: Egg?,
	readyAt: number?, -- server time (workspace:GetServerTimeNow)
	skipCost: number?, -- gems, for the time left
}

export type Pet = {
	uid: string,
	name: string,
	icon: string, -- atlas name
	rarity: string,
	buff: string, -- "+8% GOLD"
	count: number,
	golden: boolean,
	equipped: boolean,
}

export type Odds = { { rarity: string, chance: number } } -- chance is 0 to 1

export type World = {
	id: number,
	name: string,
	element: string,
	unlocked: boolean,
	best: number,
	lockText: string?,
}

export type Product = {
	key: string,
	section: string, -- "Packs", "Gems" or "Passes"
	name: string,
	text: string,
	icon: string, -- atlas name
	price: number, -- Robux, from MarketplaceService so regional prices are right
	owned: boolean?,
	tag: string?, -- "ONE TIME"
}

export type State = {
	player: { level: number, xp: number, xpNeeded: number, gold: number, gems: number, essence: number, starDust: number, power: number },
	wave: { world: number, worldName: string, wave: number, best: number, boss: boolean },
	controls: { paused: boolean, speed: number, auto: boolean },
	social: { online: number, friendsBoost: number }, -- friendsBoost is 0 to 1
	worldBoss: { endsAt: number }?,
	dragons: { Dragon },
	team: { string }, -- dragon uids, front to back
	teamSize: number,
	gear: { Gear },
	gearUnlock: { string }, -- rarity a dragon needs for slot 1, 2, 3...
	eggs: { Egg },
	nests: { Nest },
	summon: {
		banner: string,
		costOne: number,
		costTen: number,
		tenGuarantee: string,
		odds: Odds, -- must be the table the server rolls with
		legendaryIn: number,
		mythicIn: number,
		dustNeeded: number,
		notice: string?, -- shown when this player can't spend bought gems on summons
	},
	pets: { Pet },
	petSlots: number,
	petEgg: { cost: number, odds: Odds },
	petMerge: number, -- how many of one pet make a golden one
	worlds: { World },
	shop: { Product },
	badges: { [string]: boolean }, -- red dot per menu: Dragons, Gear, Eggs, Pets, Worlds, Shop, Summon
}

-- Every request the UI can make. The server checks each one; a missing one does nothing.
export type Actions = {
	setPaused: ((boolean) -> ())?,
	setSpeed: (() -> ())?, -- next speed
	setAuto: ((boolean) -> ())?,
	ultimate: ((index: number) -> ())?,
	levelDragon: ((uid: string) -> ())?,
	toggleTeam: ((uid: string) -> ())?,
	equipGear: ((dragon: string, gear: string) -> ())?,
	unequipGear: ((gear: string) -> ())?,
	upgradeGear: ((gear: string) -> ())?,
	salvageGear: ((gear: string) -> ())?,
	placeEgg: ((egg: string) -> ())?,
	skipNest: ((nest: number) -> ())?,
	hatchNest: ((nest: number) -> ())?,
	summon: ((count: number) -> ())?,
	exchangeDust: (() -> ())?,
	buyPetEgg: (() -> ())?,
	togglePet: ((uid: string) -> ())?,
	mergePet: ((uid: string) -> ())?,
	travel: ((world: number) -> ())?,
	buyProduct: ((key: string) -> ())?,
	menuSeen: ((menu: string) -> ())?,
}

return {}
