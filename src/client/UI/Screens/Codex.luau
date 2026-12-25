--!strict
-- Codex: every dragon and gear piece of a world, owned or missing, where it comes from, and the
-- rewards for collecting half and all of them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Codex = require(Config:WaitForChild("Codex"))
local Dragons = require(Config:WaitForChild("Dragons"))
local Gear = require(Config:WaitForChild("Gear"))
local Theme = require(Config:WaitForChild("UiTheme"))
local Waves = require(Config:WaitForChild("Waves"))
local Worlds = require(Config:WaitForChild("Worlds"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Format = require(UI:WaitForChild("Format"))
local Parts = require(UI:WaitForChild("Parts"))
local Types = require(UI:WaitForChild("Types"))

local C = Theme.Colors
local BLACK = Color3.new(0, 0, 0)
local EMPTY = C.muted -- light enough to see the black shape on it
local SHOWN_GEAR = "Epic" -- a gear piece counts in any rarity; the picture needs one
local RIGHT = 394
local RIGHT_W = Context.WIDTH - RIGHT

type Entry = { key: string, owned: boolean }

-- The chance (0 to 1) that an egg from this world holds this dragon. The server falls back to
-- the next lower rarity when a rarity has no dragons, so this does too.
local function eggChance(world: number, id: string, min: any): number
	local total = 0
	for rarity, percent in Waves.oddsFor(world, min) do
		for i = table.find(Dragons.RarityOrder, rarity) or 1, 1, -1 do
			local pool = Dragons.pool(world, Dragons.RarityOrder[i] :: any)
			if #pool > 0 then
				total += if table.find(pool, id) then percent / 100 / #pool else 0
				break
			end
		end
	end
	return total
end

local function build(ctx: Context.Context, content: Frame)
	local kit, state = ctx.kit, ctx.store.state
	local world = if type(ctx.arg) == "number" then ctx.arg else math.clamp(state.wave.world, 1, #Worlds.List)
	local selected = ""
	local refresh: () -> ()

	local drawTabs = Parts.worldTabs(kit, content, function(picked)
		world, selected = picked, ""
		refresh()
	end)
	local worldName = kit:text(content, "", 356, 10, 214, 9, { align = "right", outline = true })

	-- Dragons and gear -----------------------------------------------------------------------
	local dragonsTitle = kit:text(content, "", 2, 34, 380, 9, { color = C.gold })
	local gearTitle = kit:text(content, "", 2, 167, 380, 9, { color = C.gold })

	local function cellBase(cell: Frame, w: number, h: number): (ImageButton, ImageLabel, ImageLabel, (Entry) -> ())
		local key = ""
		local slot = kit:tap(cell, "slot", 0, 0, w, h, nil, function()
			selected = key
			refresh()
		end)
		local check = kit:image(slot, "check", w - 15, 5, 10, 8, C.good, { ZIndex = 2 })
		local ring = kit:image(slot, "select", -1, -1, w + 2, h + 2, nil, { ZIndex = 2 })
		return slot, check, ring, function(entry)
			key = entry.key
			check.Visible = entry.owned
			ring.Visible = entry.key == selected
		end
	end
	local dragonGrid = kit:grid(content, 0, 46, 390, 117, 61, 57, function(cell)
		local slot, _, _, base = cellBase(cell, 61, 57)
		local _, draw = kit:dragon(slot, 6, 3, 49)
		return function(entry: Entry)
			local dragon = Dragons.List[entry.key]
			base(entry)
			kit:setSprite(slot, if entry.owned then "slot" else "tile", if entry.owned then Theme.Rarity[dragon.rarity] else EMPTY)
			draw(entry.key, dragon.element, not entry.owned)
		end
	end)
	local gearGrid = kit:grid(content, 0, 179, 390, 61, 52, 60, function(cell)
		local slot, _, _, base = cellBase(cell, 52, 60)
		local picture = kit:image(slot, "helmet", 6, 9, 40, 40)
		return function(entry: Entry)
			base(entry)
			kit:setSprite(slot, if entry.owned then "slot" else "tile", if entry.owned then Worlds.get(world).accent else EMPTY)
			kit:setGear(picture, string.match(entry.key, ":(.+)$") or "Helm", SHOWN_GEAR)
			picture.ImageColor3 = if entry.owned then C.white else BLACK
		end
	end)

	-- A world whose dragons are not in the game yet.
	local soon = kit:text(content, "NEW DRAGONS ARE ON THE WAY!", 0, 98, 390, 9, { align = "center", color = C.muted })

	-- The chosen one, and where it comes from --------------------------------------------------
	local detail = kit:image(content, "card", RIGHT, 32, RIGHT_W, 106)
	local name = kit:text(detail, "", 6, 8, RIGHT_W - 12, 9, { outline = true })
	local kindText = kit:text(detail, "", 6, 20, 90, 9)
	local ownedText = kit:text(detail, "", 90, 20, RIGHT_W - 96, 9, { align = "right" })
	local sources: { { label: TextLabel, chance: TextLabel } } = {}
	for i = 1, 2 do
		sources[i] = {
			label = kit:text(detail, "", 6, 26 + i * 13, 90, 9),
			chance = kit:text(detail, "", 90, 26 + i * 13, RIGHT_W - 96, 9, { align = "right", color = C.gold }),
		}
	end
	local note = kit:text(detail, "", 6, 68, RIGHT_W - 12, 33, { color = C.muted, wrap = true, top = true })

	-- Rewards ------------------------------------------------------------------------------------
	local rewards = kit:image(content, "card", RIGHT, 142, RIGHT_W, 98)
	type Row = { root: Frame, icon: ImageLabel, count: TextLabel, gems: TextLabel, extra: ImageLabel, done: ImageLabel, claim: any }
	local rows: { Row } = {}
	for i = 1, 4 do
		local root = kit:box(rewards, 0, 3 + (i - 1) * 23, RIGHT_W, 22)
		local row: Row
		row = {
			root = root,
			icon = kit:image(root, "dragon", 5, 3, 16, 16),
			count = kit:text(root, "", 23, 7, 42, 9),
			gems = kit:text(root, "", 84, 7, 26, 9),
			extra = kit:image(root, "chest", 107, 2, 18, 18),
			done = kit:image(root, "check", 144, 7, 12, 10, C.good),
			claim = kit:button(root, 126, 0, 46, 22, {
				text = "CLAIM",
				color = C.green,
				onTap = function()
					local kind, tier = if i <= 2 then "dragons" else "gear", if i % 2 == 1 then "half" else "full"
					ctx.act("claimCodex", world, kind, tier)
				end,
			}),
		}
		kit:image(root, "gem", 66, 3, 16, 16)
		rows[i] = row
	end

	local function entriesOf(keys: { string }, part: Types.CodexPart): { Entry }
		local list: { Entry } = {}
		for i, key in keys do
			list[i] = { key = key, owned = table.find(part.owned, key) ~= nil }
		end
		return list
	end

	local function showDetail(entry: Entry?)
		detail.Visible = entry ~= nil
		if not entry then
			return
		end
		ownedText.Text = if entry.owned then "OWNED" else "MISSING"
		ownedText.TextColor3 = if entry.owned then C.good else C.muted
		local enemy: number?, boss: number? = nil, nil
		local dragon = Dragons.List[entry.key]
		local what = if dragon then "EGG" else "GEAR"
		if dragon then
			name.Text = string.upper(dragon.displayName)
			kindText.Text = string.upper(dragon.rarity)
			kindText.TextColor3 = Theme.Rarity[dragon.rarity]
			if table.find(Dragons.StarterIds, entry.key) then
				note.Text = "THE STARTER DRAGON YOU CHOSE."
			elseif dragon.rarity == "Secret" then
				note.Text = "HATCHES FROM THE SHARDS OF THIS WORLD'S SECRET BOSS."
			else
				enemy, boss = eggChance(world, entry.key), eggChance(world, entry.key, (Waves.BossDrops :: any).World.eggMin)
				note.Text = `{Waves.eggChance(world)}% OF ENEMIES HERE DROP AN EGG. BIG BOSSES ALWAYS DO.`
			end
		else
			local set, slot = string.match(entry.key, "^(.+):(.+)$")
			local info = Gear.Slots[slot :: any]
			name.Text = string.upper(if info then info.name else entry.key)
			kindText.Text = string.upper(if set then Worlds.gearSetName(set) else "")
			kindText.TextColor3 = Worlds.get(world).accent:Lerp(C.white, 0.35)
			local chance = Gear.slotChance(world, slot :: any)
			enemy, boss = chance, chance
			note.Text = `{Waves.gearChance(world)}% OF ENEMIES HERE DROP GEAR. BOSSES ALWAYS DO.`
		end
		local chances: { number? } = { enemy, boss }
		for i, source in sources do
			local chance = chances[i]
			source.label.Visible, source.chance.Visible = chance ~= nil, chance ~= nil
			if chance then
				source.label.Text = (if i == 1 then "ENEMY " else "BOSS ") .. what
				source.chance.Text = if chance > 0 then Format.chance(chance) else "NEVER"
			end
		end
	end

	function refresh()
		local codex = state.codex
		local page = if codex then codex.worlds[world] else nil
		local dots: { [number]: boolean } = {}
		if codex then
			for i, other in codex.worlds do
				for _, reward in other.rewards do
					dots[i] = dots[i] or reward.ready
				end
			end
		end
		drawTabs(world, dots)
		local look = Worlds.get(world)
		worldName.Text = string.upper(look.name)
		worldName.TextColor3 = look.accent:Lerp(C.white, 0.35)
		if not page then
			return
		end

		-- Only the starter this player chose counts, and that one is always owned.
		local starter: string? = nil
		for _, id in Dragons.StarterIds do
			starter = if table.find(page.dragons.owned, id) then id else starter
		end
		local dragons, gear = entriesOf(Codex.dragonsOf(world, starter), page.dragons), entriesOf(Codex.gearOf(world), page.gear)
		soon.Visible = #dragons == 0
		if selected == "" then
			local first = dragons[1] or gear[1]
			selected = if first then first.key else ""
		end
		dragonsTitle.Text = if #dragons == 0 then "DRAGONS" else `DRAGONS {page.dragons.have}/{page.dragons.total}`
		gearTitle.Text = string.upper(`{Worlds.gearSetName(look.gearSet)} gear {page.gear.have}/{page.gear.total}`)
		dragonGrid.set(dragons)
		gearGrid.set(gear)

		local shown: Entry? = nil
		for _, list in { dragons, gear } do
			for _, entry in list do
				if entry.key == selected then
					shown = entry
				end
			end
		end
		showDetail(shown)

		for i, row in rows do
			local kind, tier = if i <= 2 then "dragons" else "gear", if i % 2 == 1 then "half" else "full"
			local part = if kind == "dragons" then page.dragons else page.gear
			kit:setSprite(row.icon, if kind == "dragons" then "dragon" else "helmet")
			for _, reward in page.rewards do
				if reward.kind == kind and reward.tier == tier then
					row.root.Visible = reward.need > 0
					row.count.Text = math.min(part.have, reward.need) .. "/" .. reward.need
					row.count.TextColor3 = if part.have >= reward.need then C.good else C.white
					row.gems.Text = tostring(reward.reward.gems)
					local egg, piece = reward.reward.egg, reward.reward.gear
					row.extra.Visible = egg ~= nil or piece ~= nil
					if egg then
						kit:setReward(row.extra, { icon = "egg", rarity = egg })
					elseif piece then
						kit:setReward(row.extra, { icon = "Helm", rarity = piece })
					end
					row.done.Visible = reward.claimed
					row.claim.root.Visible = not reward.claimed
					row.claim.setEnabled(reward.ready)
				end
			end
		end
	end
	refresh()
	return function(changed: Context.Changed?)
		if not changed or changed.codex then
			refresh()
		end
	end
end

local screen: Context.Screen = { title = "CODEX", icon = "book", build = build }
return screen
