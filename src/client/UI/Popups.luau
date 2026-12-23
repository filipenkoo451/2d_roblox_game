--!strict
-- The small windows on top of a screen: every dragon's odds, the Star Dust choice and the
-- "finish this egg" payment.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local UI = script.Parent
local Context = require(UI:WaitForChild("Context"))
local Format = require(UI:WaitForChild("Format"))
local Parts = require(UI:WaitForChild("Parts"))
local Types = require(UI:WaitForChild("Types"))
local Kit = require(UI:WaitForChild("Kit"))

local C = Theme.Colors
local Popups = {}

function Popups.dragonOdds(ctx: Context.Context)
	local kit, summon = ctx.kit, ctx.store.state.summon
	local body = ctx.dialog("ALL ODDS", 460, 250)
	kit:text(body, "EACH", 292, 0, 64, 10, { align = "right", color = C.muted })
	kit:text(body, "10TH*", 366, 0, 68, 10, { align = "right", color = C.muted })
	local grid = kit:grid(body, 0, 13, 444, 166, 438, 15, function(cell)
		local name = kit:text(cell, "", 4, 0, 180, 15)
		local rarity = kit:text(cell, "", 190, 0, 90, 15)
		local each = kit:text(cell, "", 284, 0, 72, 15, { align = "right" })
		local tenth = kit:text(cell, "", 362, 0, 72, 15, { align = "right" })
		cell.BackgroundColor3 = C.white
		return function(entry: Types.DragonOdds)
			name.Text = string.upper(entry.name)
			rarity.Text = string.upper(entry.rarity)
			rarity.TextColor3 = Theme.Rarity[entry.rarity]
			each.Text = Format.chance(entry.chance)
			tenth.Text = if entry.tenth then Format.chance(entry.tenth) else ""
		end
	end)
	-- Whole rarities first, then every dragon in them.
	local rows: { Types.DragonOdds } = {}
	for i, entry in summon.odds do
		table.insert(rows, { id = entry.rarity, name = "Any " .. entry.rarity, art = "", element = "", rarity = entry.rarity, chance = entry.chance, tenth = summon.tenthOdds[i].chance })
	end
	for _, entry in summon.dragonOdds do
		table.insert(rows, entry)
	end
	grid.set(rows)
	kit:text(body, "*" .. Parts.tenthRule(summon.tenthOdds), 4, 184, 436, 22, { color = C.muted, wrap = true })
end

-- Pick a Mythic first, then confirm, because Star Dust can't be refunded.
function Popups.chooseMythic(ctx: Context.Context)
	local kit, summon = ctx.kit, ctx.store.state.summon
	local mythics = {}
	for _, entry in summon.dragonOdds do
		if entry.rarity == "Mythic" then
			table.insert(mythics, entry)
		end
	end
	local body, close = ctx.dialog("CHOOSE A MYTHIC", 400, 226)
	local chosen: Types.DragonOdds? = nil
	local claim: Kit.Button
	local grid: Kit.Grid
	grid = kit:grid(body, 0, 2, 384, 144, 123, 100, function(cell)
		local entry: Types.DragonOdds
		local root = kit:tap(cell, "slot", 0, 0, 123, 100, C.purple, function()
			chosen = entry
			claim.setText("CLAIM " .. string.upper(entry.name))
			claim.setEnabled(true)
			grid.set(mythics)
		end)
		local _, draw = kit:dragon(root, 29, 8, 64)
		local name = kit:text(root, "", 2, 80, 119, 10, { align = "center", outline = true })
		return function(item: Types.DragonOdds)
			entry = item
			draw(item.art, item.element)
			name.Text = string.upper(item.name)
			kit:setSprite(root, "slot", if chosen and chosen.id == item.id then C.gold else Theme.Rarity.Mythic)
		end
	end)
	claim = kit:button(body, 0, 150, 384, 34, {
		text = "TAP THE DRAGON YOU WANT",
		color = C.amber,
		onTap = function()
			if chosen then
				close()
				ctx.act("exchangeDust", chosen.id)
			end
		end,
	})
	claim.setEnabled(false)
	grid.set(mythics)
end

function Popups.skip(ctx: Context.Context, nest: number, egg: Types.Egg, quote: Types.SkipQuote)
	local kit = ctx.kit
	local body, close = ctx.dialog("FINISH THIS EGG NOW", 420, 218)
	local card = kit:image(body, "card", 0, 0, 120, 132)
	kit:setEgg(kit:image(card, "egg_common", 28, 14, 64, 64), egg.rarity)
	kit:image(card, "nest", 28, 36, 64, 64)
	kit:text(card, string.upper(egg.rarity), 0, 110, 120, 10, { align = "center", color = Theme.Rarity[egg.rarity] })

	local known = #quote.odds == 1
	local inside = kit:image(body, "card", 126, 0, 278, 132)
	kit:text(inside, if known then "INSIDE THIS EGG" else "ONE OF THESE HATCHES", 0, 8, 278, 10, { align = "center", color = C.gold })
	kit:grid(inside, 6, 22, 266, 104, if known then 260 else 129, if known then 98 else 50, function(cell)
		local _, draw = kit:dragon(cell, if known then 12 else 0, 1, if known then 96 else 48, if known then "full" else "bust")
		local textX, textY = if known then 120 else 51, if known then 32 else 8
		local name = kit:text(cell, "", textX, textY, if known then 136 else 78, 20, { wrap = true })
		local chance = kit:text(cell, "", textX, textY + 24, 76, 10, { color = C.good })
		return function(entry: Types.DragonOdds)
			draw(entry.art, entry.element)
			name.Text = string.upper(entry.name)
			chance.Text = if known then string.upper(entry.rarity) else Format.chance(entry.chance)
			chance.TextColor3 = if known then Theme.Rarity[entry.rarity] else C.good
		end
	end).set(quote.odds)

	-- One button per way to pay that this player has.
	type Way = { with: string, color: Color3, enabled: boolean, gems: boolean, text: string }
	local ways: { Way } = {}
	if quote.ownsSkip then
		table.insert(ways, { with = "Skip", color = C.green, enabled = true, gems = false, text = "USE MY SKIP" })
	end
	table.insert(ways, { with = "Gems", color = C.blue, enabled = ctx.store.state.player.gems >= quote.gems, gems = true, text = Format.short(quote.gems) })
	if quote.robux then
		table.insert(ways, { with = "Robux", color = C.green, enabled = true, gems = false, text = Format.robux(quote.robux) })
	end
	local w = (404 - (#ways - 1) * 6) // #ways
	for i, way in ways do
		local button = kit:button(body, (i - 1) * (w + 6), 138, w, 38, {
			color = way.color,
			text = if way.gems then nil else way.text,
			onTap = function()
				close()
				ctx.act("skipNest", nest, way.with)
			end,
		})
		if way.gems then
			Parts.price(kit, button, "gem", w, 10)(way.text)
		end
		button.setEnabled(way.enabled)
	end
end

return Popups
