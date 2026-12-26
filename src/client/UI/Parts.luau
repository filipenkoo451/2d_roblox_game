--!strict
-- Pieces shared by several screens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CombatConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig"))
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local Worlds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Worlds"))
local Dragons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Dragons"))
local Pets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Pets"))
local Season = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Season"))
local Format = require(script.Parent:WaitForChild("Format"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Types = require(script.Parent:WaitForChild("Types"))

local C = Theme.Colors
local Parts = {}

-- Who a boss skill hits, by its target in Config/Bosses.
Parts.Targets = { Front = "FRONT DRAGON", Back = "BACK DRAGON", All = "ALL DRAGONS", Random = "RANDOM DRAGON" } :: { [string]: string }

Parts.NAME_LETTERS = 20 -- the longest Roblox name

-- Whether the player can get this many copies of a dragon. Starters and some event dragons
-- have too few sources for a merge.
function Parts.canReach(dragon: Types.Dragon, copies: number): boolean
	return dragon.copyLimit == nil or copies <= math.max(dragon.copyLimit, dragon.copies or 1)
end

-- The next merge tier of a dragon (nil at the top, or when it can't get the copies), and
-- whether it has the copies for it.
function Parts.nextMerge(dragon: Types.Dragon): (any, boolean)
	local tier = CombatConfig.MergeTiers[(dragon.tier or 0) + 1]
	if not tier or not Parts.canReach(dragon, tier.copies) then
		return nil, false
	end
	return tier, (dragon.copies or 1) >= tier.copies
end

-- "GOLDEN EMBERLING"
function Parts.fullName(dragon: Types.Dragon): string
	local tier = CombatConfig.MergeTiers[dragon.tier or 0]
	return string.upper((if tier then tier.name .. " " else "") .. dragon.name)
end

-- Display names can hold any alphabet, so cut between characters, not bytes.
function Parts.playerName(name: string): string
	local cut = utf8.offset(name, Parts.NAME_LETTERS + 1)
	return string.upper(if cut then string.sub(name, 1, cut - 1) else name)
end

function Parts.rank(rarity: string): number
	return table.find(Theme.RarityOrder, rarity) or 0
end

-- Sorted copy, best rarity first, then highest level.
function Parts.byRarity<T>(items: { T }): { T }
	local sorted = table.clone(items)
	table.sort(sorted, function(a: any, b: any)
		local ra, rb = Parts.rank(a.rarity), Parts.rank(b.rarity)
		if ra ~= rb then
			return ra > rb
		end
		if (a.level or 0) ~= (b.level or 0) then
			return (a.level or 0) > (b.level or 0)
		end
		return a.uid < b.uid
	end)
	return sorted
end

-- Table of every rarity and its exact chance, with an optional second column. Paid random items
-- must show this. Returns the function that redraws it.
function Parts.odds(kit: Kit.Kit, parent: Instance, x: number, y: number, w: number, rowH: number): (odds: Types.Odds, second: Types.Odds?) -> ()
	local root = kit:box(parent, x, y, w, rowH * #Theme.RarityOrder)
	return function(odds, second)
		root:ClearAllChildren()
		for i, entry in odds do
			local row = kit:box(root, 0, (i - 1) * rowH, w, rowH)
			if i % 2 == 1 then
				row.BackgroundColor3 = C.white
				row.BackgroundTransparency = 0.94
			end
			local right = if second then w - 64 else w
			kit:text(row, string.upper(entry.rarity), 4, 0, 76, rowH, { color = Theme.Rarity[entry.rarity] })
			kit:text(row, Format.chance(entry.chance), right - 64, 0, 60, rowH, { align = "right" })
			if second then
				kit:text(row, Format.chance(second[i].chance), w - 64, 0, 60, rowH, { align = "right" })
			end
		end
	end
end

-- A row of tabs, one per world, in that world's colour. Returns the function that redraws it.
function Parts.worldTabs(kit: Kit.Kit, parent: Instance, onPick: (world: number) -> ()): (selected: number?, dots: { [number]: boolean }?) -> ()
	local tabs: { { root: ImageButton, dot: ImageLabel, ring: ImageLabel } } = {}
	for i, world in Worlds.List do
		local root = kit:tap(parent, "tile", (i - 1) * 44, 0, 42, 28, world.accent, function()
			onPick(i)
		end)
		kit:text(root, tostring(i), 0, 7, 42, 14, { size = 2, align = "center", outline = true })
		local ring = kit:image(root, "select", -1, -1, 44, 30)
		tabs[i] = { root = root, ring = ring, dot = kit:icon(root, "dot", 34, -1) }
	end
	return function(selected, dots)
		for i, tab in tabs do
			tab.ring.Visible = i == selected
			tab.dot.Visible = dots ~= nil and dots[i] == true
		end
	end
end

-- When the 10th-summon column applies: its lowest possible rarity is the guarantee.
function Parts.tenthRule(tenthOdds: Types.Odds): string
	for _, entry in tenthOdds do
		if entry.chance > 0 then
			return "10TH SUMMON OF AN X10, IF THE FIRST 9 ARE ALL BELOW " .. string.upper(entry.rarity)
		end
	end
	return ""
end

-- Currency amount with its icon, centred on a button face. Words get no icon ("MAX",
-- "BEAT WORLD 1'S BOSS"): only an amount starts with a digit or a plus.
function Parts.price(kit: Kit.Kit, button: Kit.Button, icon: string, w: number, y: number, iconSize: number?): (amount: string) -> ()
	local size = iconSize or 14
	local image = kit:image(button.root, icon, 0, y, size, size)
	local label = kit:text(button.root, "", 0, y + (size - 9) / 2 + 1, w, 9, { outline = true })
	return function(amount)
		image.Visible = string.find(amount, "^%+?%d") ~= nil
		local iconRoom = if image.Visible then size + 3 else 0
		local left = math.floor((w - iconRoom - #amount * Theme.TEXT) / 2)
		image.Position = kit:at(0, left, 0, y)
		label.Position = kit:at(0, left + iconRoom, 0, y + (size - 9) / 2 + 1)
		label.Text = amount
	end
end

-- Pictures and short texts for a daily reward, the best part first.
-- Whether a quest page has something to claim.
function Parts.questsReady(page: Types.QuestPage): boolean
	local claimed = 0
	for _, quest in page.quests do
		if quest.done and not quest.claimed then
			return true
		end
		claimed += if quest.claimed then 1 else 0
	end
	return #page.quests > 0 and claimed == #page.quests and not page.allDone.claimed
end

function Parts.rewards(payout: Types.Payout): { Types.Reward }
	local list: { Types.Reward } = {}
	if payout.egg then
		table.insert(list, { icon = "egg", rarity = payout.egg, text = payout.egg .. " egg" })
	end
	if payout.secretKeys then
		table.insert(list, { icon = "key", text = if payout.secretKeys == 1 then "Secret Key" else payout.secretKeys .. " Secret Keys" })
	end
	if payout.gems then
		table.insert(list, { icon = "gem", text = payout.gems .. " Gems" })
	end
	if payout.goldMinutes then
		table.insert(list, { icon = "coin", text = payout.goldMinutes .. " min of Gold" })
	end
	if payout.gold then
		table.insert(list, { icon = "coin", text = Format.short(payout.gold) .. " Gold" })
	end
	return list
end

-- The same for a season reward.
function Parts.seasonRewards(reward: Season.Reward): { Types.Reward }
	local list: { Types.Reward } = {}
	local dragon = reward.dragon or reward.star
	if dragon then
		local info = (Dragons.List :: any)[dragon]
		table.insert(list, { icon = "dragon", dragon = dragon, text = if reward.star then "1 star" elseif info then info.displayName else dragon })
	end
	for _, item in Parts.rewards({ egg = reward.egg, secretKeys = reward.secretKeys, gems = reward.gems }) do
		table.insert(list, item)
	end
	if reward.canes then
		table.insert(list, { icon = "cane", text = reward.canes .. " Canes" })
	end
	if reward.goldMinutes then
		table.insert(list, { icon = "coin", text = reward.goldMinutes .. " min Gold" })
	end
	return list
end

-- Enough of the same pet to merge them into its golden one.
function Parts.petReady(pet: Types.Pet?): boolean
	return pet ~= nil and not pet.golden and pet.count >= Pets.MERGE_COUNT
end

-- The season rewards that can be claimed now, lowest level first.
function Parts.seasonReady(season: Types.Season): { Types.SeasonClaim }
	local list: { Types.SeasonClaim } = {}
	for level = 1, season.level do
		for _, track in { "pass", "free" } do
			local open = track == "free" or season.ownsPass
			if open and not season.claimed[track][tostring(level)] then
				local claim: Types.SeasonClaim = { track = track, level = level }
				table.insert(list, claim)
			end
		end
	end
	return list
end

-- A dragon's name for a small card: "CINNAMON SUGARMAW" becomes "SUGARMAW" where only `letters` fit.
-- The player level stops at a cap that rises with every opened world. Whether it is reached, and
-- the world whose boss raises it (nil in the last world, where nothing does).
function Parts.levelCap(state: Types.State): (boolean, number?)
	local opened = 1
	for _, world in state.worlds do
		if world.unlocked then
			opened = math.max(opened, world.id)
		end
	end
	if state.player.level < CombatConfig.levelCap(opened) then
		return false, nil
	end
	return true, if opened < #Worlds.List then opened else nil
end

function Parts.cardName(name: string, letters: number): string
	local short = if #name > letters then string.match(name, "(%S+)$") or name else name
	return string.upper(short)
end

-- "A RARE", "AN EPIC".
function Parts.a(rarity: string): string
	local word = string.upper(rarity)
	return (if string.find("AEIOU", string.sub(word, 1, 1), 1, true) then "AN " else "A ") .. word
end

function Parts.empty(kit: Kit.Kit, parent: Instance, text: string, x: number, y: number, w: number, h: number): TextLabel
	return kit:text(parent, text, x, y, w, h, { align = "center", color = C.muted, wrap = true })
end

return Parts
