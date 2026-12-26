--!strict
-- Gear bag and equipment: seven slots around the dragon, the bag on the right.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Format = require(UI:WaitForChild("Format"))
local Parts = require(UI:WaitForChild("Parts"))
local Types = require(UI:WaitForChild("Types"))

local C = Theme.Colors

local SLOT_AT = { { 6, 30 }, { 6, 76 }, { 6, 122 }, { 6, 168 }, { 200, 30 }, { 200, 76 }, { 200, 122 } }

local FUSE_COUNT = 3

local function build(ctx: Context.Context, content: Frame)
	local kit, state = ctx.kit, ctx.store.state
	local dragonUid: string? = if typeof(ctx.arg) == "string" then ctx.arg else state.team[1]
	local filter: string? = nil
	local selected: string? = nil
	local picked = false -- the player tapped this piece, so it stays chosen for the next dragon
	local refresh: () -> ()

	local function findGear(uid: string?): Types.Gear?
		for _, gear in state.gear do
			if gear.uid == uid then
				return gear
			end
		end
		return nil
	end

	local function step(by: number)
		local index = 1
		for i, dragon in state.dragons do
			if dragon.uid == dragonUid then
				index = i
			end
		end
		dragonUid = state.dragons[(index - 1 + by) % #state.dragons + 1].uid
		selected = if picked then selected else nil
		refresh()
	end

	-- Dragon with its slots ------------------------------------------------------------
	local left = kit:image(content, "card", 0, 0, 250, 240)
	local back = kit:button(left, 40, 3, 36, 24, { onTap = function()
		step(-1)
	end })
	kit:icon(back.root, "arrow", 14, 6, 1, nil, { Rotation = 180 })
	local forward = kit:button(left, 174, 3, 36, 24, { onTap = function()
		step(1)
	end })
	kit:icon(forward.root, "arrow", 15, 6)
	local name = kit:text(left, "", 76, 9, 98, 9, { align = "center", outline = true })
	local rarityText = kit:text(left, "", 50, 31, 150, 9, { align = "center" })
	local _, draw = kit:dragon(left, 69, 58, 112)
	kit:image(left, "heart", 54, 176, 16, 16)
	local hpText = kit:text(left, "", 73, 180, 50, 9)
	kit:image(left, "swords", 126, 176, 16, 16)
	local powerText = kit:text(left, "", 145, 180, 50, 9)
	kit:image(left, "essence", 60, 196, 14, 14)
	local essenceText = kit:text(left, "", 78, 199, 120, 9, { color = C.muted })
	local hint = kit:text(left, "", 6, 215, 238, 22, { align = "center", color = C.muted, wrap = true })

	type Slot = { root: ImageButton, icon: ImageLabel, lock: ImageLabel, level: TextLabel, ring: ImageLabel }
	local slots: { Slot } = {}
	for i, def in Theme.GearSlots do
		local at = SLOT_AT[i]
		local root = kit:tap(left, "slot", at[1], at[2], 44, 44, nil, function()
			local dragon = ctx.findDragon(dragonUid)
			if dragon and i <= dragon.gearSlots then
				filter = def.id
				selected = nil
				for _, gear in state.gear do
					if gear.wornBy == dragonUid and gear.slot == def.id then
						selected = gear.uid
					end
				end
				refresh()
			else
				hint.Text = "THE " .. string.upper(def.id) .. " SLOT NEEDS " .. Parts.a(state.gearUnlock[i]) .. " DRAGON"
				hint.TextColor3 = C.bad
			end
		end, { Name = def.id })
		slots[i] = {
			root = root,
			icon = kit:image(root, def.icon, 8, 6, 28, 28),
			lock = kit:icon(root, "lock", 17, 16),
			level = kit:text(root, "", 0, 32, 41, 9, { align = "right", outline = true }),
			ring = kit:image(root, "select", -1, -1, 46, 46),
		}
	end

	-- Bag -------------------------------------------------------------------------------
	local tabs: { { id: string?, root: ImageButton } } = {}
	local function addTab(i: number, id: string?, icon: string?)
		local root = kit:tap(content, "tile", 256 + (i - 1) * 39, 0, 37, 30, nil, function()
			filter = id
			selected = nil
			refresh()
		end)
		if icon then
			kit:image(root, icon, 6, 2, 25, 25)
		else
			kit:text(root, "ALL", 0, 10, 38, 9, { align = "center", outline = true })
		end
		tabs[i] = { id = id, root = root }
	end
	addTab(1, nil, nil)
	-- In the window's title bar, above the bag.
	local fullText = kit:text(content, "BAG FULL: SALVAGE OR FUSE SOME", 256, -17, 270, 9, { color = C.bad })
	for i, def in Theme.GearSlots do
		addTab(i + 1, def.id, def.icon)
	end

	-- Whether the dragon on the left has the slot this piece goes in.
	local function fitsDragon(gear: Types.Gear): boolean
		local dragon = ctx.findDragon(dragonUid)
		for i, def in Theme.GearSlots do
			if def.id == gear.slot then
				return dragon ~= nil and i <= dragon.gearSlots
			end
		end
		return false
	end
	local grid = kit:grid(content, 256, 34, 314, 93, 41, 45, function(cell)
		local uid = ""
		local root = kit:tap(cell, "slot", 0, 0, 41, 45, nil, function()
			selected, picked = uid, true
			refresh()
		end)
		local icon = kit:image(root, "saddle", 6, 5, 28, 28)
		local level = kit:text(root, "", 0, 33, 38, 9, { align = "right", outline = true })
		local worn = kit:image(root, "check", 4, 4, 10, 8, C.good)
		local dim = kit:box(root, 3, 3, 35, 39, { BackgroundColor3 = C.ink, BackgroundTransparency = 0.35, Visible = false })
		local ring = kit:image(root, "select", -1, -1, 43, 47)
		return function(gear: Types.Gear)
			uid = gear.uid
			kit:setSprite(root, "slot", Theme.Rarity[gear.rarity])
			kit:setGear(icon, gear.slot, gear.rarity)
			level.Text = if gear.level > 0 then "+" .. gear.level else ""
			worn.Visible = gear.wornBy ~= nil
			dim.Visible = not fitsDragon(gear)
			ring.Visible = gear.uid == selected
		end
	end)
	local empty = Parts.empty(kit, content, "NO GEAR HERE YET. BEAT WAVES AND BOSSES TO FIND SOME.", 276, 50, 270, 50)

	-- Chosen piece -----------------------------------------------------------------------
	local detail = kit:image(content, "card", 256, 131, 314, 109)
	local detailIcon = kit:image(detail, "slot", 6, 6, 44, 44)
	local detailPicture = kit:image(detailIcon, "saddle", 6, 6, 32, 32)
	local gearName = kit:text(detail, "", 56, 7, 250, 9, { outline = true })
	local gearStat = kit:text(detail, "", 56, 19, 250, 9, { color = C.good })
	local gearBonus = kit:text(detail, "", 56, 30, 250, 22, { color = C.muted, wrap = true, top = true })
	local gearAbility = kit:text(detail, "", 6, 51, 302, 22, { color = C.gold, wrap = true, top = true })

	local wear = kit:button(detail, 6, 73, 70, 33, {
		color = C.green,
		onTap = function()
			local gear = findGear(selected)
			if gear and gear.wornBy == dragonUid then
				ctx.act("unequipGear", selected)
			else
				ctx.act("equipGear", dragonUid, selected)
			end
		end,
	})
	local equipPointer = kit:pointer(wear.root, 70, 33, "top")
	local upgrade = kit:button(detail, 79, 73, 100, 33, {
		color = C.blue,
		onTap = function()
			ctx.act("upgradeGear", selected)
		end,
	})
	local upgradeLabel = kit:text(upgrade.root, "UPGRADE", 0, 4, 100, 9, { align = "center", outline = true })
	local upgradeGold = kit:image(upgrade.root, "coin", 4, 15, 10, 10)
	local upgradeGoldText = kit:text(upgrade.root, "", 16, 16, 44, 9, { outline = true, fit = true })
	local upgradeEssence = kit:image(upgrade.root, "essence", 60, 15, 10, 10)
	local upgradeEssenceText = kit:text(upgrade.root, "", 71, 16, 28, 9, { outline = true, fit = true })

	-- Fusing and salvaging can't be undone, so they take a second tap.
	local confirming: string? = nil
	local confirmingFor: string? = nil
	local function twoTaps(what: string, run: () -> ())
		if confirming == what then
			confirming = nil
			run()
		else
			confirming = what
			refresh()
		end
	end

	-- Three spare pieces of one slot and rarity make one of the next rarity. The chosen piece
	-- goes first, then the least upgraded ones. Worn pieces are never used.
	local function fuseSet(gear: Types.Gear): { string }
		local spare: { Types.Gear } = {}
		for _, other in state.gear do
			if other.slot == gear.slot and other.rarity == gear.rarity and not other.wornBy and other.uid ~= gear.uid then
				table.insert(spare, other)
			end
		end
		table.sort(spare, function(a: Types.Gear, b: Types.Gear)
			return if a.level ~= b.level then a.level < b.level else a.uid < b.uid
		end)
		local uids = if gear.wornBy then {} else { gear.uid }
		for _, other in spare do
			if #uids < FUSE_COUNT then
				table.insert(uids, other.uid)
			end
		end
		return uids
	end
	local known: { [string]: boolean }? = nil -- pieces before a fuse, to spot the new one
	local fuse = kit:button(detail, 182, 73, 58, 33, {
		color = C.amber,
		onTap = function()
			twoTaps("fuse", function()
				local gear = findGear(selected)
				if gear then
					local before = {}
					for _, other in state.gear do
						before[other.uid] = true
					end
					known = before
					ctx.act("fuseGear", fuseSet(gear))
				end
				refresh()
			end)
		end,
	})
	local fuseLabel = kit:text(fuse.root, "", 0, 4, 58, 9, { align = "center", outline = true })
	local fuseCount = kit:text(fuse.root, "", 0, 16, 58, 9, { align = "center", outline = true })
	local salvage = kit:button(detail, 243, 73, 65, 33, {
		color = C.red,
		onTap = function()
			twoTaps("salvage", function()
				ctx.act("salvageGear", selected)
				refresh()
			end)
		end,
	})
	local salvageLabel = kit:text(salvage.root, "", 0, 4, 65, 9, { align = "center", outline = true })
	local setSalvage = Parts.price(kit, salvage, "essence", 65, 15, 10)

	function refresh()
		local dragon = ctx.findDragon(dragonUid) or state.dragons[1]
		if not dragon then
			return
		end
		dragonUid = dragon.uid
		fullText.Visible = state.gearFull == true
		name.Text = Parts.cardName(dragon.name, 12)
		rarityText.Text = string.upper(dragon.rarity) .. " LV" .. dragon.level
		rarityText.TextColor3 = Theme.Rarity[dragon.rarity]
		draw(dragon.art, dragon.element, nil, dragon.tier)
		hpText.Text = Format.short(dragon.hp)
		powerText.Text = Format.short(dragon.power)
		essenceText.Text = Format.short(state.player.essence) .. " ESSENCE"
		hint.TextColor3 = C.muted
		hint.Text = if dragon.gearSlots < #slots then "RARER DRAGONS HAVE MORE SLOTS" else ""

		local worn: { [string]: Types.Gear } = {}
		for _, gear in state.gear do
			if gear.wornBy == dragon.uid then
				worn[gear.slot] = gear
			end
		end
		for i, def in Theme.GearSlots do
			local slot, gear = slots[i], worn[def.id]
			local open = i <= dragon.gearSlots
			kit:setSprite(slot.root, "slot", if gear then Theme.Rarity[gear.rarity] elseif open then C.main else C.empty)
			if gear then
				kit:setGear(slot.icon, def.id, gear.rarity)
			else
				kit:setSprite(slot.icon, def.icon)
			end
			slot.icon.ImageTransparency = if gear then 0 else 0.72
			slot.icon.Visible = open
			slot.lock.Visible = not open
			slot.level.Text = if gear and gear.level > 0 then "+" .. gear.level else ""
			slot.ring.Visible = open and filter == def.id
		end

		-- What this dragon can wear comes first, so the best of it is chosen when the screen opens.
		local list: { Types.Gear } = {}
		for _, wearable in { true, false } do
			for _, gear in Parts.byRarity(state.gear) do
				if (not filter or gear.slot == filter) and fitsDragon(gear) == wearable then
					table.insert(list, gear)
				end
			end
		end
		-- A fused piece shows itself as soon as it arrives.
		if known and not findGear(selected) then
			for _, other in list do
				if not known[other.uid] then
					selected = other.uid
				end
			end
			known = nil
		end
		-- The tutorial asks for a first piece to wear, so start on one that fits.
		local step = state.tutorial
		local guided = step ~= nil and step.id == "FirstGear"
		if guided and not selected then
			for _, other in list do
				for i, def in Theme.GearSlots do
					if not selected and def.id == other.slot and i <= dragon.gearSlots and not other.wornBy then
						selected = other.uid
					end
				end
			end
		end
		local gear: Types.Gear? = findGear(selected) or list[1]
		selected = if gear then gear.uid else nil
		if confirmingFor ~= selected then
			confirming, confirmingFor = nil, selected
		end
		grid.set(list)
		empty.Visible = #list == 0
		for _, tab in tabs do
			kit:setSprite(tab.root, "tile", if tab.id == filter then C.amber else C.main)
		end

		detail.Visible = gear ~= nil
		if not gear then
			return
		end
		local color = Theme.Rarity[gear.rarity]
		kit:setSprite(detailIcon, "slot", color)
		kit:setGear(detailPicture, gear.slot, gear.rarity)
		gearName.Text = string.upper(gear.name) .. (if gear.level > 0 then " +" .. gear.level else "")
		gearName.TextColor3 = color
		gearStat.Text = gear.stat
		gearBonus.Text = table.concat(gear.bonuses, " ")

		local slotIndex = 0
		for i, def in Theme.GearSlots do
			if def.id == gear.slot then
				slotIndex = i
			end
		end
		local fits = slotIndex <= dragon.gearSlots
		local wearing = gear.wornBy == dragon.uid
		if not fits then
			gearAbility.Text = "NEEDS " .. Parts.a(state.gearUnlock[slotIndex]) .. " DRAGON OR BETTER"
			gearAbility.TextColor3 = C.bad
		elseif Parts.rank(gear.rarity) > Parts.rank(dragon.rarity) then
			gearAbility.Text = "TOO RARE FOR " .. string.upper(dragon.name) .. ": WEAKER STATS, NO ABILITY"
			gearAbility.TextColor3 = C.orange
		else
			gearAbility.Text = if gear.ability then string.upper(gear.ability) .. ": " .. string.upper(gear.abilityText or "") else ""
			gearAbility.TextColor3 = C.gold
		end
		wear.setText(if wearing then "TAKE OFF" elseif gear.wornBy then "MOVE" else "EQUIP")
		wear.setColor(if wearing then C.grey else C.green)
		wear.setEnabled(wearing or fits)
		equipPointer.Visible = guided and fits and not wearing
		local maxed = gear.level >= gear.maxLevel
		local essence = gear.upgradeEssence or 0
		upgradeLabel.Text = if maxed then "MAX LEVEL" else "UPGRADE"
		upgradeGold.Visible, upgradeGoldText.Visible = not maxed, not maxed
		upgradeEssence.Visible, upgradeEssenceText.Visible = not maxed and essence > 0, not maxed and essence > 0
		upgradeGoldText.Text = Format.short(gear.upgradeCost)
		upgradeEssenceText.Text = Format.short(essence)
		upgrade.setEnabled(not maxed and state.player.gold >= gear.upgradeCost and state.player.essence >= essence)
		local top = Parts.rank(gear.rarity) >= #Theme.RarityOrder
		local ready = #fuseSet(gear)
		fuseLabel.Text = if confirming == "fuse" then "SURE?" else "FUSE"
		fuseCount.Text = if top then "MAX" else ready .. "/" .. FUSE_COUNT
		fuse.setEnabled(not top and ready >= FUSE_COUNT)
		salvageLabel.Text = if confirming == "salvage" then "SURE?" else "SALVAGE"
		setSalvage("+" .. Format.short(gear.salvage))
		salvage.setEnabled(gear.wornBy == nil)
	end
	refresh()
	return function(changed: Context.Changed?)
		if not changed or changed.gear or changed.gearFull or changed.dragons or changed.player or changed.tutorial then
			refresh()
		end
	end
end

local screen: Context.Screen = { title = "GEAR", icon = "helmet", build = build }
return screen
