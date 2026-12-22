--!strict
-- Pets: small companions that buff the whole squad.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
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
		local spot = kit:image(scene, "slot", 25 + (i - 1) * 106, 56, 96, 96, C.purple)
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

local function build(ctx: Context.Context, content: Frame)
	local kit, state = ctx.kit, ctx.store.state
	if #state.pets == 0 and #state.petEgg.odds == 0 then
		return buildSoon(ctx, content)
	end
	local selected: string? = nil
	local showOdds = false
	local refresh: () -> ()

	local countText = kit:text(content, "", 2, 1, 330, 9, { color = C.gold })
	local grid = kit:grid(content, 0, 14, 340, 226, 64, 74, function(cell)
		local uid = ""
		local root = kit:tap(cell, "slot", 0, 0, 64, 74, nil, function()
			selected = uid
			showOdds = false
			refresh()
		end)
		local icon = kit:image(root, "pet", 16, 12, 32, 32)
		local star = kit:icon(root, "star", 50, 5, 1, C.gold)
		local count = kit:text(root, "", 0, 60, 60, 9, { align = "right", outline = true })
		local worn = kit:image(root, "check", 5, 5, 10, 8, C.good)
		local ring = kit:image(root, "select", -1, -1, 66, 76)
		return function(pet: Types.Pet)
			uid = pet.uid
			kit:setSprite(root, "slot", Theme.Rarity[pet.rarity])
			kit:setSprite(icon, pet.icon)
			star.Visible = pet.golden
			count.Text = if pet.count > 1 then "X" .. pet.count else ""
			worn.Visible = pet.equipped
			ring.Visible = pet.uid == selected and not showOdds
		end
	end)
	local empty = Parts.empty(kit, content, "NO PETS YET. BUY A PET EGG TO HATCH YOUR FIRST.", 40, 90, 260, 50)

	local card = kit:image(content, "card", 346, 0, 224, 164)
	local info = kit:box(card, 0, 0, 224, 164)
	local frame = kit:image(info, "slot", 8, 8, 76, 76)
	local picture = kit:image(frame, "pet", 6, 6, 64, 64)
	local name = kit:text(info, "", 90, 12, 128, 20, { outline = true, wrap = true, top = true })
	local rarity = kit:text(info, "", 90, 38, 128, 9)
	local buff = kit:text(info, "", 90, 54, 128, 24, { color = C.good, wrap = true, top = true })
	kit:text(info, "SAME PETS", 10, 94, 80, 9, { color = C.muted })
	local mergeBar = kit:bar(info, 90, 91, 126, 14, C.gold, true)
	local wear = kit:button(info, 8, 124, 102, 32, {
		onTap = function()
			ctx.act("togglePet", selected)
		end,
	})
	local merge = kit:button(info, 114, 124, 102, 32, {
		text = "GO GOLDEN",
		color = C.amber,
		onTap = function()
			ctx.act("mergePet", selected)
		end,
	})
	local oddsView = kit:box(card, 0, 0, 224, 164)
	kit:text(oddsView, "PET EGG CHANCES", 0, 10, 224, 9, { align = "center", color = C.gold })
	Parts.odds(kit, oddsView, 8, 28, 208, 18)(state.petEgg.odds)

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
		local pets = Parts.byRarity(state.pets)
		local pet: Types.Pet? = nil
		local equipped = 0
		for _, item in pets do
			if item.uid == selected then
				pet = item
			end
			if item.equipped then
				equipped += 1
			end
		end
		pet = pet or pets[1]
		selected = if pet then pet.uid else nil
		grid.set(pets)
		empty.Visible = #pets == 0
		countText.Text = "WITH THE SQUAD " .. equipped .. "/" .. state.petSlots
		oddsView.Visible = showOdds
		oddsButton.setText(if showOdds then "HIDE CHANCES" else "SHOW CHANCES")
		info.Visible = not showOdds and pet ~= nil
		setPrice(Format.short(state.petEgg.cost))
		buy.setEnabled(state.player.gold >= state.petEgg.cost)
		if not pet then
			return
		end
		kit:setSprite(frame, "slot", Theme.Rarity[pet.rarity])
		kit:setSprite(picture, pet.icon)
		name.Text = (if pet.golden then "GOLDEN " else "") .. string.upper(pet.name)
		rarity.Text = string.upper(pet.rarity)
		rarity.TextColor3 = Theme.Rarity[pet.rarity]
		buff.Text = pet.buff
		mergeBar.set(pet.count / state.petMerge);
		(mergeBar.label :: TextLabel).Text = if pet.golden then "MAX" else pet.count .. "/" .. state.petMerge
		wear.setText(if pet.equipped then "REST" else "BRING")
		wear.setColor(if pet.equipped then C.red else C.blue)
		wear.setEnabled(pet.equipped or equipped < state.petSlots)
		merge.setEnabled(not pet.golden and pet.count >= state.petMerge)
	end
	refresh()
	return function(changed: Context.Changed?)
		if not changed or changed.pets or changed.petEgg or changed.player then
			refresh()
		end
	end
end

local screen: Context.Screen = { title = "PETS", icon = "pet", build = build }
return screen
