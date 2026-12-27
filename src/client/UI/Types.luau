--!strict
-- The data the screens read and the requests they send. docs/design/ui/data-interface.md
-- explains how to connect it. The UI never changes game state itself.

export type Fighter = { hp: number, maxHp: number, energy: number } -- energy is 0 to 1

-- A big boss skill that lands in `seconds`. target is the skill's target from Config/Bosses.
export type SkillWarning = { name: string, target: string, seconds: number }

export type Dragon = {
	uid: string,
	name: string,
	art: string, -- key in shared/SpriteSheets
	rarity: string,
	element: string,
	role: string,
	level: number,
	maxLevel: number,
	stage: string?, -- evolution stage, a name from CombatConfig.Evolution
	stars: number, -- 0 to 5
	tier: number?, -- merged: 1 Golden, 2 Diamond, 3 Rainbow
	copies: number?, -- how many of it the player has had, for the next merge
	copyLimit: number?, -- the most copies the player can get now; nil = no limit
	hp: number,
	power: number,
	levelCost: number, -- gold for the next level; 0 while dragons level with the player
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
	stats: { [string]: number }?, -- all of its numbers, 0.12 = +12%
	set: string?, -- its world set
	bonuses: { string },
	ability: string?,
	abilityText: string?,
	wornBy: string?, -- dragon uid
	upgradeCost: number, -- gold
	upgradeEssence: number?, -- Gear Essence
	salvage: number, -- essence you get back
}

export type Egg = { uid: string, rarity: string, name: string, hatchTime: number }

export type Nest = {
	unlocked: boolean,
	unlockText: string?, -- "WAVE 30"
	egg: Egg?,
	readyAt: number?, -- server time (workspace:GetServerTimeNow)
}

-- Everything else about a pet comes from Config/Pets.
export type Pet = {
	uid: string, -- the pet's id in Config/Pets; players own each kind once, with a count
	count: number, -- spare copies, used for the golden version
	golden: boolean,
	equipped: boolean,
}

export type Odds = { { rarity: string, chance: number } } -- chance is 0 to 1

-- One dragon's chance. `tenth` is its chance on the last roll of a 10-summon (see State.summon).
export type DragonOdds = { id: string, name: string, art: string, element: string, rarity: string, chance: number, tenth: number? }

-- What finishing an egg now costs and what could be inside. The player sees this before paying.
export type SkipQuote = {
	gems: number,
	robux: number?, -- nil hides the Robux button
	ownsSkip: boolean, -- has an unused skip that covers this egg
	odds: { DragonOdds }, -- one entry when the dragon inside is already known
}

export type World = {
	id: number,
	name: string,
	element: string,
	unlocked: boolean,
	best: number, -- best wave in this world
	lockText: string?,
}

export type Product = {
	key: string,
	section: string, -- "Packs", "Gems", "Passes", or "Season" (sold on the season screen)
	name: string,
	text: string,
	icon: string, -- atlas name
	art: string?, -- a dragon to show instead of the icon
	price: number, -- Robux, from MarketplaceService so regional prices are right
	owned: boolean?,
	tag: string?, -- "ONE TIME"
	endsAt: number?, -- a limited pack: server time when it ends; shown as a countdown instead of the tag
	saving: number?, -- percent cheaper than the same Gems and skips bought on their own (a dragon isn't counted)
}

-- `icon` is an atlas name (coin, gem, essence, key, ticket, shard, star_dust, chest, ...). With a
-- `rarity`, "egg" and a gear slot id such as "Helm" show the real pictures.
export type Reward = { icon: string, text: string, rarity: string?, dragon: string? } -- dragon: its id, shown instead of the icon

-- The running event and season pass, as the server sends it. Rewards and prices: Config/Season.
export type Season = {
	id: string,
	endsAt: number, -- server time
	canes: number, -- to spend
	level: number,
	progress: number, -- canes towards the next level
	perLevel: number,
	ownsPass: boolean,
	claimed: { [string]: { [string]: boolean } }, -- by track ("free", "pass"), then by level as text
	bought: { [string]: number }, -- by shop item id
	look: number, -- 1 baby, 2 young, 3 adult, 4 final
	flavor: string?,
}
export type SeasonClaim = { track: string, level: number }

-- What the daily rewards are made of, as in Config/Daily. `gold` is an amount the server paid.
export type Payout = { gems: number?, goldMinutes: number?, gold: number?, egg: string?, secretKeys: number? }

export type QuestPage = {
	resetsAt: number, -- when new quests come
	quests: { { id: string, text: string, goal: number, progress: number, done: boolean, claimed: boolean, reward: Payout } },
	allDone: { reward: Payout, claimed: boolean }, -- once every quest is claimed
}

-- Today's quests and gift (both change at `resetsAt`), and this week's quests.
export type Daily = QuestPage & {
	login: { canClaim: boolean, day: number, claimedToday: boolean, calendar: { Payout } }, -- day: today's gift
	weekly: QuestPage?, -- nil hides them
}

export type State = {
	player: { level: number, xp: number, xpNeeded: number, gold: number, gems: number, essence: number, starDust: number },
	wave: { world: number, worldName: string, wave: number, best: number, boss: boolean },
	-- After a loss: the wave the squad tries again once the player reaches `level`, or at the
	-- level cap `after` this many cleared waves; false or nil hides it.
	retry: { wave: number, level: number?, after: number?, boss: boolean } | false | nil,
	controls: { paused: boolean, speed: number, auto: boolean },
	social: { online: number, friendsBoost: number }, -- friendsBoost is 0 to 1
	worldBoss: WorldBossVisit?, -- nil hides it
	dragons: { Dragon },
	team: { string }, -- dragon uids, front to back
	teamSize: number,
	fighting: { string }, -- dragon uids in the running fight; team changes join at the next wave
	gear: { Gear },
	gearUnlock: { string }, -- rarity a dragon needs for slot 1, 2, 3...
	eggs: { Egg },
	eggsFull: boolean?, -- no room for one more
	eggsRefused: { [string]: boolean }?, -- quest rewards the server refused for that: "ClaimQuest:<id>", "ClaimWeeklyQuest:<id>", "ClaimDailyBonus", "ClaimWeeklyBonus"
	gearFull: boolean?, -- the gear bag is at its limit
	nests: { Nest },
	autoNest: boolean, -- Auto-Hatch pass: eggs go into free nests by themselves
	summon: {
		open: boolean, -- false shows the "opening soon" scene
		banner: string,
		costOne: number,
		costTen: number,
		tenGuarantee: string,
		odds: Odds, -- must be the table the server rolls with
		tenthOdds: Odds, -- the 10th roll of a 10-summon when the 9 before it were all low
		dragonOdds: { DragonOdds },
		free: number, -- free summons left today
		legendaryIn: number,
		mythicIn: number,
		dustNeeded: number,
		balance: number?, -- gems this player may summon with, when bought gems are not allowed
	},
	pets: { Pet },
	petSlots: number, -- how many pets may come along; 0 until the first slot opens
	petEgg: { cost: number }, -- Gold; 0 while the server sells none
	worlds: { World },
	shop: { Product },
	-- Boss Rush; nil hides it. lineup: how many bosses of Bosses.RushOrder the player has beaten.
	-- best: most bosses beaten in one run. stage: the boss being fought while a run is on.
	rush: { tickets: number, nextTicketAt: number?, lineup: number, best: number, stage: number? }?,
	-- Secret bosses; nil hides them. fragments are by boss id; `needed` of them hatch the dragon.
	secret: { keys: number, fragments: { [string]: number }, needed: number }?,
	season: Season?, -- the winter event; nil hides it (a patch says false, because it can't hold nil)
	daily: Daily?, -- login gifts and quests; nil hides them
	-- The guided first ten minutes; nil hides the guide. id is nil once it is done.
	tutorial: { step: number, id: string?, hint: string?, done: boolean, altarOpen: boolean }?,
	-- What one tap on "level up all" would do for the squad with the Gold there is now; nil hides it.
	levelAll: { levels: number, gold: number }?,
	codex: { worlds: { CodexWorld } }?, -- nil hides the codex
	leaderboard: Leaderboard?, -- the board asked for last
	needsStarter: boolean, -- true until the player has picked their first dragon
	badges: { [string]: boolean }, -- red dot per menu: Dragons, Gear, Eggs, Pets, Worlds, Shop, Summon, Bosses, Quests, Codex, Ranks, Season
}

-- One world of the codex: what was ever owned, and the rewards for half and all of it.
export type CodexPart = { have: number, total: number, owned: { string } } -- dragon ids, or "<gear set>:<slot>"
export type CodexReward = {
	kind: string, -- "dragons" or "gear"
	tier: string, -- "half" or "full"
	need: number,
	reward: { gems: number, egg: string?, gear: string? },
	ready: boolean,
	claimed: boolean,
}
export type CodexWorld = { dragons: CodexPart, gear: CodexPart, rewards: { CodexReward } }

export type Leaderboard = {
	board: string, -- "Wave1" to "Wave8" or "WorldBoss"
	entries: { { rank: number, userId: number, name: string, value: number } },
	mine: { value: number, rank: number? }?,
	enabled: boolean?, -- false: the boards can't be read right now
}

-- The server world boss. Times are on the UI's clock.
export type WorldBossVisit = {
	here: boolean,
	endsAt: number,
	nextAt: number,
	bossId: string,
	canFight: boolean,
	rewardsLeft: number?, -- full rewards left today; after that a fight pays 1 Uncommon gear piece
	rewardsPerDay: number?,
	fought: boolean?, -- the one fight of this visit is used
	lastRank: string?,
	lastDamage: number?,
	board: { { name: string, damage: number, rank: string? } }, -- this server, best first
}

export type WorldBossResult = { rank: string?, damage: number, share: number, bossId: string, rewards: { Reward } }

-- For the warning when a boss walks in.
export type BossIntro = { id: string?, name: string, title: string?, tier: string, element: string }

-- Every request the UI can make. The server checks each one; a missing one does nothing.
export type Actions = {
	setPaused: ((boolean) -> ())?,
	setSpeed: (() -> ())?, -- next speed
	setAuto: ((boolean) -> ())?,
	ultimate: ((index: number) -> ())?,
	retryWave: (() -> ())?, -- fight the wave in State.retry right away
	chooseStarter: ((dragonId: string) -> ())?, -- id from Dragons.StarterIds
	levelDragon: ((uid: string) -> ())?,
	mergeDragon: ((uid: string) -> ())?, -- one tier up; the app shows the scene (showMerge)
	startWorldBoss: (() -> ())?,
	claimCodex: ((world: number, kind: string, tier: string) -> ())?,
	loadLeaderboard: ((board: string) -> ())?, -- answers by patching `leaderboard`
	levelAll: (() -> ())?, -- the squad, for as long as the Gold lasts
	toggleTeam: ((uid: string) -> ())?,
	equipGear: ((dragon: string, gear: string) -> ())?,
	unequipGear: ((gear: string) -> ())?,
	upgradeGear: ((gear: string) -> ())?,
	salvageGear: ((gear: string) -> ())?,
	fuseGear: ((gear: { string }) -> ())?, -- 3 of the same slot and rarity
	placeEgg: ((egg: string) -> ())?,
	quoteSkip: ((nest: number, show: (SkipQuote) -> ()) -> ())?, -- asks the price, then calls show
	skipNest: ((nest: number, with: string) -> ())?, -- "Skip", "Gems" or "Robux"
	summon: ((count: number, free: boolean) -> ())?,
	exchangeDust: ((dragonId: string) -> ())?,
	buyPetEgg: (() -> ())?,
	togglePet: ((uid: string) -> ())?,
	mergePet: ((uid: string) -> ())?,
	swapTeam: ((outUid: string, inUid: string) -> ())?, -- the new dragon takes the old one's place
	setTeam: ((team: { string }) -> ())?, -- the whole squad at once ("Equip best")
	claimQuest: ((id: string) -> ())?,
	claimWeeklyQuest: ((id: string) -> ())?,
	claimWeeklyBonus: (() -> ())?,
	claimDailyBonus: (() -> ())?,
	setVolumes: ((music: number, effects: number) -> ())?, -- 0 to 1, a moment after the last change
	setAmbient: ((on: boolean) -> ())?, -- save it; the settings window has switched the world already
	claimLogin: (() -> ())?,
	claimSeason: ((track: string, level: number) -> ())?,
	claimSeasonAll: (() -> ())?,
	buySeasonItem: ((itemId: string) -> ())?,
	chooseFlavor: ((flavor: string) -> ())?,
	startRush: (() -> ())?,
	useSecretKey: ((boss: string) -> ())?,
	hatchFragments: ((boss: string) -> ())?,
	travel: ((world: number) -> ())?,
	buyProduct: ((key: string) -> ())?,
	menuSeen: ((menu: string) -> ())?,
}

return {}
