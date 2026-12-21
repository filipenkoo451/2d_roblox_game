--!strict
-- Summon Altar. The odds are always visible and come from the table the server rolls with.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Format = require(UI:WaitForChild("Format"))
local Parts = require(UI:WaitForChild("Parts"))

local C = Theme.Colors

local function build(ctx: Context.Context, content: Frame)
	local kit, state = ctx.kit, ctx.store.state
	local summon = state.summon

	-- Altar and Star Dust.
	local left = kit:image(content, "card", 0, 0, 144, 240)
	kit:image(left, "altar", 8, 8, 128, 128)
	local banner = kit:image(left, "pill", 4, 128, 136, 18, C.purple)
	local bannerText = kit:text(banner, "", 0, 0, 136, 18, { align = "center", outline = true, color = C.gold })
	kit:image(left, "star_dust", 7, 152, 20, 20)
	kit:text(left, "STAR DUST", 31, 158, 106, 9)
	local dustBar = kit:bar(left, 8, 176, 128, 14, C.gold, true)
	local exchange = kit:button(left, 8, 196, 128, 36, {
		color = C.amber,
		onTap = function()
			ctx.act("exchangeDust")
		end,
	})
	kit:text(exchange.root, "CHOOSE A", 0, 7, 128, 9, { align = "center", outline = true })
	kit:text(exchange.root, "MYTHIC", 0, 18, 128, 9, { align = "center", outline = true })

	-- Odds and pity.
	local middle = kit:image(content, "card", 150, 0, 220, 240)
	kit:text(middle, "CHANCE PER SUMMON", 0, 9, 220, 9, { align = "center", color = C.gold })
	Parts.odds(kit, middle, 8, 24, 204, 18, summon.odds)
	local closed = Parts.empty(kit, middle, "THE ALTAR IS NOT OPEN YET", 20, 60, 180, 40)
	kit:text(middle, "SURE LEGENDARY WITHIN", 10, 162, 180, 9, { color = Theme.Rarity.Legendary })
	local legendaryText = kit:text(middle, "", 10, 174, 200, 9)
	kit:text(middle, "SURE MYTHIC WITHIN", 10, 196, 180, 9, { color = Theme.Rarity.Mythic })
	local mythicText = kit:text(middle, "", 10, 208, 200, 9)

	-- Buttons.
	local function summonButton(y: number, h: number, count: number, color: Color3)
		local button = kit:button(content, 376, y, 194, h, {
			color = color,
			onTap = function()
				ctx.act("summon", count)
			end,
		}, { Name = "Summon" .. count })
		kit:text(button.root, "SUMMON X" .. count, 0, 13, 194, 18, { size = 2, align = "center", outline = true })
		return button, Parts.price(kit, button, "gem", 194, 34, 18)
	end
	local one, setOne = summonButton(0, 66, 1, C.blue)
	local ten, setTen = summonButton(72, 66, 10, C.amber)
	local guarantee = kit:text(content, "", 376, 142, 194, 20, { align = "center", color = C.good, wrap = true })
	local note = kit:image(content, "card", 376, 168, 194, 72)
	local noteText = kit:text(note, "", 8, 6, 178, 60, { color = C.muted, wrap = true, align = "center" })

	local function refresh()
		summon = state.summon
		local gems = state.player.gems
		bannerText.Text = string.upper(summon.banner)
		legendaryText.Text = summon.legendaryIn .. " SUMMONS"
		mythicText.Text = summon.mythicIn .. " SUMMONS"
		dustBar.set(state.player.starDust / summon.dustNeeded);
		(dustBar.label :: TextLabel).Text = state.player.starDust .. "/" .. summon.dustNeeded
		exchange.setEnabled(state.player.starDust >= summon.dustNeeded)
		setOne(Format.short(summon.costOne))
		setTen(Format.short(summon.costTen))
		-- Never sell a roll whose odds are not on screen.
		local open = #summon.odds > 0
		closed.Visible = not open
		one.setEnabled(open and gems >= summon.costOne)
		ten.setEnabled(open and gems >= summon.costTen)
		guarantee.Text = "X10 ALWAYS HAS " .. Parts.a(summon.tenGuarantee) .. " OR BETTER"
		noteText.Text = summon.notice or "COPIES OF A DRAGON YOU OWN BECOME STARS. EVERY SUMMON GIVES 1 STAR DUST."
		noteText.TextColor3 = if summon.notice then C.orange else C.muted
	end
	refresh()
	return function(changed: Context.Changed?)
		if not changed or changed.summon or changed.player then
			refresh()
		end
	end
end

local screen: Context.Screen = { title = "SUMMON ALTAR", icon = "orb", build = build }
return screen
