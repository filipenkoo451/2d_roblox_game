--!strict
-- Pets: small companions that buff the whole squad.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Pets = require(Config:WaitForChild("Pets"))
local Theme = require(Config:WaitForChild("UiTheme"))
local Waves = require(Config:WaitForChild("Waves"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Format = require(UI:WaitForChild("Format"))
local Parts = require(UI:WaitForChild("Parts"))
local Types = require(UI:WaitForChild("Types"))

local C = Theme.Colors

-- Pets that will follow once the server sells pet eggs.
local function buildSoon(ctx: Context.Context, content: Frame)
	local kit = ctx.kit
	local scene = kit:image(content, "card", 0, 0, 570, 240)
	kit:text(scene, "THE PETS ARE STILL ASLEEP", 0, 14, 570, 18, { size = 2, align = "center", color = C.gold, outline = true })
	local pets: { ImageLabel } = {}
	for i, icon in { "pet_owl", "pet_fairy", "pet_wyvern", "pet_sprite", "pet_cat" } do
		local spot = kit:image(scene, "slot", 25 + (i - 1) * 106, 56, 96, 96, C.main)
		pets[i] = kit:image(spot, icon, 16, 16, 64, 64)
	end
	kit:text(scene, "SOON THEY WAKE UP AND MAKE YOUR WHOLE SQUAD STRONGER.", 85, 176, 400, 36, { align = "center", wrap = true })
	local step = 0
	ctx.onTick(function()
		step += 1
		for i, pet in pets do
			pet.Position = kit:at(0, 16, 0, if (step + i * 2) % 8 < 4 then 15 else 17)
		end
	end)
	return function(_: Context.Changed?) end
end

local BLACK = Color3.new(0, 0, 0)
local BUFFS: { Pets.Buff } = { "Power", "AttackSpeed", "Gold", "EggFind" }
local BUFF_NAMES = { Power = "POWER", AttackSpeed = "SPEED", Gold = "GOLD", EggFind = "EGG FIND" }

type Entry = { pet: Pets.Pet, own: Types.Pet? } -- own is nil for a pet not found yet

-- "WAVE", "20" or "WORLD", "2": when a slot opens.
local function opensAt(wave: number): (string, string)
	if wave > 1 and (wave - 1) % Waves.PER_WORLD == 0 then
		return "WORLD", tostring((wave - 1) // Waves.PER_WORLD + 1)
	end
	return "WAVE", tostring(wave)
end

local function build(ctx: Context.Context, content: Frame)
	local kit, state = ctx.kit, ctx.store.state
	if state.petEgg.cost <= 0 then
		return buildSoon(ctx, content)
	end
	local selected: string? = nil
	local showOdds = false
	local refresh: () -> ()

	local function choose(id: string?)
		selected = id
		showOdds = false
		refresh()
	end

	-- The pets that are with the squad, and what they add up to -----------------------------
	local top = kit:image(content, "card", 0, 0, 340, 54)
	type Slot = { root: ImageButton, icon: ImageLabel, lock: ImageLabel, word: TextLabel, number: TextLabel, id: string? }
	local slots: { Slot } = {}
	for i, wave in Pets.SLOT_WAVES do
		local root = kit:tap(top, "slot", 5 + (i - 1) * 47, 5, 44, 44, nil, function()
			local id = slots[i].id
			if id then
				choose(id)
			end
		end)
		local word, number = opensAt(wave)
		slots[i] = {
			id = nil,
			root = root,
			icon = kit:image(root, "pet", 6, 6, 32, 32),
			lock = kit:icon(root, "lock", 17, 5),
			word = kit:text(root, word, 0, 18, 44, 9, { align = "center", color = C.muted }),
			number = kit:text(root, number, 0, 29, 44, 9, { align = "center", color = C.muted }),
		}
	end
	local bonusTitle = kit:text(top, "SQUAD BONUS", 152, 7, 180, 9, { color = C.gold })
	local bonus = {}
	for i = 1, #Pets.SLOT_WAVES do
		bonus[i] = kit:text(top, "", 152, 7 + i * 11, 180, 9, { color = C.good })
	end
	local bonusHint = kit:text(top, "BRING A PET TO MAKE ALL DRAGONS STRONGER", 154, 9, 176, 36, { color = C.muted, wrap = true })

	-- Every pet there is; the ones not found yet are shadows -------------------------------
	local grid = kit:grid(content, 0, 58, 340, 182, 53, 58, function(cell)
		local id = ""
		local root = kit:tap(cell, "slot", 0, 0, 53, 58, nil, function()
			choose(id)
		end)
		local icon = kit:image(root, "pet", 9, 7, 36, 36)
		local star = kit:icon(root, "star", 40, 4, 1, C.gold)
		local count = kit:text(root, "", 0, 45, 49, 9, { align = "right", outline = true })
		local canMerge = kit:image(root, "plus", 39, 4, 10, 10, C.good)
		local worn = kit:image(root, "check", 4, 4, 10, 8, C.good)
		local ring = kit:image(root, "select", -1, -1, 55, 60)
		return function(entry: Entry)
			local pet, own = entry.pet, entry.own
			id = pet.id
			local color = Theme.Rarity[pet.rarity]
			kit:setSprite(root, "slot", if own then color else color:Lerp(C.ink, 0.3))
			kit:setPet(icon, id, own ~= nil and own.golden)
			if not own then
				icon.ImageColor3 = BLACK
			end
			icon.ImageTransparency = if own then 0 else 0.25
			star.Visible = own ~= nil and own.golden
			-- How many of the five for a golden one: "3/5".
			local ready = Parts.petReady(own)
			count.Text = if not own then "" elseif not own.golden then own.count .. "/" .. Pets.MERGE_COUNT elseif own.count > 1 then "X" .. own.count else ""
			count.TextColor3 = if ready then C.gold else C.white
			canMerge.Visible = ready
			worn.Visible = own ~= nil and own.equipped
			ring.Visible = id == selected and not showOdds
		end
	end)

	-- The chosen pet ------------------------------------------------------------------------
	local card = kit:image(content, "card", 346, 0, 224, 164)
	local info = kit:box(card, 0, 0, 224, 164)
	local frame = kit:image(info, "slot", 8, 8, 76, 76)
	local picture = kit:image(frame, "pet", 6, 6, 64, 64)
	local name = kit:text(info, "", 90, 10, 128, 20, { outline = true, wrap = true, top = true })
	local rarity = kit:text(info, "", 90, 36, 128, 9)
	local buff = kit:text(info, "", 90, 50, 128, 9, { color = C.good })
	local goldenTitle = kit:text(info, "AS GOLDEN PET", 90, 64, 128, 9, { color = C.muted })
	local goldenBuff = kit:text(info, "", 90, 75, 128, 9, { color = C.gold })
	local blurb = kit:text(info, "", 8, 88, 210, 22, { color = C.muted, wrap = true })
	local mergeText = kit:text(info, "", 8, 115, 136, 9)
	local mergeBar = kit:bar(info, 150, 112, 66, 14, C.gold, true)
	local wear = kit:button(info, 8, 130, 102, 28, {
		onTap = function()
			ctx.act("togglePet", selected)
		end,
	})
	local merge = kit:button(info, 114, 130, 102, 28, {
		text = "GO GOLDEN",
		color = C.amber,
		onTap = function()
			ctx.act("mergePet", selected)
		end,
	})
	local oddsView = kit:box(card, 0, 0, 224, 164)
	kit:text(oddsView, "PET EGG CHANCES", 0, 7, 224, 9, { align = "center", color = C.gold })
	Parts.odds(kit, oddsView, 8, 21, 208, 16)(Pets.odds())
	kit:text(oddsView, "PETS OF THE SAME RARITY ARE EQUALLY LIKELY", 6, 136, 212, 22, { align = "center", color = C.muted, wrap = true })

	-- The egg ---------------------------------------------------------------------------------
	local shop = kit:image(content, "card", 346, 170, 224, 70)
	kit:image(shop, "egg_pet", 6, 3, 64, 64)
	local buy = kit:button(shop, 76, 7, 140, 34, {
		color = C.green,
		onTap = function()
			ctx.act("buyPetEgg")
		end,
	})
	kit:text(buy.root, "HATCH PET EGG", 0, 5, 140, 9, { align = "center", outline = true })
	local setPrice = Parts.price(kit, buy, "coin", 140, 15, 12)
	local oddsButton = kit:button(shop, 76, 43, 140, 22, {
		text = "SHOW CHANCES",
		onTap = function()
			showOdds = not showOdds
			refresh()
		end,
	})

	function refresh()
		local owned: { [string]: Types.Pet } = {}
		for _, own in state.pets do
			owned[own.uid] = own
		end
		-- Owned pets first, best rarity first in both halves (the config lists them common first).
		local entries: { Entry } = {}
		for _, wantOwned in { true, false } do
			for i = #Pets.List, 1, -1 do
				local pet = Pets.List[i]
				local own = owned[pet.id]
				if (own ~= nil) == wantOwned then
					table.insert(entries, { pet = pet, own = own })
				end
			end
		end
		local chosen = entries[1]
		local equipped: { Pets.Equipped } = {}
		for _, entry in entries do
			if entry.pet.id == selected then
				chosen = entry
			end
			if entry.own and entry.own.equipped then
				table.insert(equipped, { id = entry.pet.id, golden = entry.own.golden })
			end
		end
		selected = chosen.pet.id
		grid.set(entries)

		for i, slot in slots do
			local with = equipped[i]
			local open = i <= state.petSlots
			slot.id = if with then with.id else nil
			local pet = if with then Pets.get(with.id) else nil
			kit:setSprite(slot.root, "slot", if pet then Theme.Rarity[pet.rarity] elseif open then C.main else C.empty)
			if with then
				kit:setPet(slot.icon, with.id, with.golden)
			else
				kit:setSprite(slot.icon, "pet")
			end
			slot.icon.ImageTransparency = if with then 0 else 0.8
			slot.icon.Visible = open
			slot.lock.Visible, slot.word.Visible, slot.number.Visible = not open, not open, not open
		end
		local total = Pets.teamBuffs(equipped) :: any
		local line = 0
		for _, text in bonus do
			text.Text = ""
		end
		for _, id in BUFFS do
			if total[id] > 1 and line < #bonus then
				line += 1
				bonus[line].Text = `+{math.round((total[id] - 1) * 1000) / 10}% {BUFF_NAMES[id]}`
			end
		end
		bonusTitle.Visible = line > 0
		bonusHint.Visible = line == 0

		oddsView.Visible = showOdds
		oddsButton.setText(if showOdds then "HIDE CHANCES" else "SHOW CHANCES")
		info.Visible = not showOdds
		if state.petSlots > 0 then
			setPrice(Format.short(state.petEgg.cost))
		else
			local word, number = opensAt(Pets.SLOT_WAVES[1])
			setPrice("AT " .. word .. " " .. number)
		end
		buy.setEnabled(state.petSlots > 0 and state.player.gold >= state.petEgg.cost)

		local pet, own = chosen.pet, chosen.own
		local golden = own ~= nil and own.golden
		local count = if own then own.count else 0
		kit:setSprite(frame, "slot", Theme.Rarity[pet.rarity])
		kit:setPet(picture, pet.id, golden)
		if not own then
			picture.ImageColor3 = BLACK
		end
		picture.ImageTransparency = if own then 0 else 0.45
		name.Text = (if golden then "GOLDEN " else "") .. string.upper(pet.name)
		rarity.Text = string.upper(pet.rarity)
		rarity.TextColor3 = Theme.Rarity[pet.rarity]
		buff.Text = Pets.buffText(pet, golden)
		goldenTitle.Visible, goldenBuff.Visible = not golden, not golden
		goldenBuff.Text = Pets.buffText(pet, true)
		blurb.Text = if own then string.upper(pet.blurb) else "NOT FOUND YET. HATCH PET EGGS TO MEET IT."
		mergeBar.set(if golden then 1 else count / Pets.MERGE_COUNT);
		(mergeBar.label :: TextLabel).Text = if golden then "GOLDEN" else count .. "/" .. Pets.MERGE_COUNT
		local with = own ~= nil and own.equipped
		local full = own ~= nil and #equipped >= state.petSlots
		wear.setText(if with then "REST" elseif full then "NO ROOM" else "BRING")
		wear.setColor(if with then C.red else C.blue)
		wear.setEnabled(with or (own ~= nil and #equipped < state.petSlots))
		local ready = Parts.petReady(own)
		mergeText.Text = if golden then "FULLY MERGED" elseif ready then "READY TO MERGE!" else `{Pets.MERGE_COUNT} SAME = 1 GOLDEN`
		mergeText.TextColor3 = if ready then C.good else C.gold
		merge.setEnabled(ready)
	end
	refresh()
	return function(changed: Context.Changed?)
		if not changed or changed.pets or changed.petEgg or changed.petSlots or changed.player then
			refresh()
		end
	end
end

local screen: Context.Screen = { title = "PETS", icon = "pet", build = build }
return screen
