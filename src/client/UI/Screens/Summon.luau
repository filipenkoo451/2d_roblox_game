--!strict
-- Summon Altar. The odds are always visible and come from the table the server rolls with.
-- While the server or the tutorial keeps the altar closed, it shows the "opening soon" scene.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Arenas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Arenas"))
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Format = require(UI:WaitForChild("Format"))
local Parts = require(UI:WaitForChild("Parts"))
local Popups = require(UI:WaitForChild("Popups"))

local C = Theme.Colors

type Refresh = () -> ()

local function buildSoon(ctx: Context.Context, root: Frame): Refresh
	local kit = ctx.kit
	local summon, tutorial = ctx.store.state.summon, ctx.store.state.tutorial
	local scene = kit:image(root, "card", 0, 0, 570, 240)
	if Arenas.Backdrops.Altar ~= "" then
		kit:picture(scene, Arenas.Backdrops.Altar, nil, { Position = kit:at(0, 2, 0, 2), Size = kit:size(566, 236) })
	end
	local rays = kit:image(scene, "rays", 189, 4, 192, 192, C.purple, { ImageTransparency = 0.45 })
	kit:text(scene, "THE ALTAR AWAKENS SOON", 0, 10, 570, 18, { size = 2, align = "center", color = C.gold, outline = true })

	-- Shapes of the dragons that are still on their way, rarest nearest the portal.
	local shapes: { ImageLabel } = {}
	for i, at in { { 20, "Epic" }, { 112, "Mythic" }, { 360, "Secret" }, { 452, "Legendary" } } :: { { any } } do
		local x, rarity = at[1] :: number, at[2] :: string
		local shape = kit:image(scene, "dragon_shadow", x, 62, 98, 100, Theme.Rarity[rarity])
		kit:text(shape, "?", 0, 40, 98, 26, { size = 3, align = "center", outline = true })
		kit:text(scene, string.upper(rarity), x, 166, 98, 10, { align = "center", color = Theme.Rarity[rarity], outline = true })
		shapes[i] = shape
	end
	if Arenas.Backdrops.Altar ~= "" then
		kit:image(scene, "orb", 237, 54, 96, 96) -- the picture has the altar itself
	else
		kit:image(scene, "altar", 221, 38, 128, 128)
	end

	kit:text(scene, if summon.open and tutorial then "BEAT THE FIRST BOSS TO WAKE THE ALTAR. HATCH EGGS TO GROW YOUR SQUAD MEANWHILE." else "THE RAREST DRAGONS ARE STILL ON THEIR WAY HERE. HATCH EGGS TO GROW YOUR SQUAD MEANWHILE.", 16, 192, 336, 38, { color = C.white, wrap = true, outline = true })
	kit:button(scene, 364, 190, 196, 40, {
		text = "GO TO HATCHERY",
		icon = "egg_nest",
		iconSize = 32,
		color = C.amber,
		onTap = function()
			ctx.open("Eggs")
		end,
	})

	-- Stepped motion, like the 16-bit games it is drawn after.
	local step = 0
	ctx.onTick(function()
		step += 1
		rays.Rotation = step * 3 % 360
		for i, shape in shapes do
			local up = (step + i * 2) % 8 < 4
			shape.Position = kit:at(0, ({ 20, 112, 360, 452 })[i], 0, if up then 60 else 62)
		end
	end)
	return function() end
end

local function buildAltar(ctx: Context.Context, root: Frame): Refresh
	local kit, state = ctx.kit, ctx.store.state

	-- Altar and Star Dust.
	local left = kit:image(root, "card", 0, 0, 144, 240)
	kit:image(left, "altar", 8, 8, 128, 128)
	local banner = kit:image(left, "pill", 4, 128, 136, 18, C.purple)
	local bannerText = kit:text(banner, "", 0, 0, 136, 18, { align = "center", outline = true, color = C.gold })
	kit:image(left, "star_dust", 7, 152, 20, 20)
	kit:text(left, "STAR DUST", 31, 158, 106, 9)
	local dustBar = kit:bar(left, 8, 176, 128, 14, C.gold, true)
	local exchange = kit:button(left, 8, 196, 128, 36, {
		color = C.amber,
		onTap = function()
			Popups.chooseMythic(ctx)
		end,
	})
	kit:text(exchange.root, "CHOOSE A", 0, 7, 128, 9, { align = "center", outline = true })
	kit:text(exchange.root, "MYTHIC", 0, 18, 128, 9, { align = "center", outline = true })

	-- Odds and pity.
	local middle = kit:image(root, "card", 150, 0, 220, 240)
	kit:text(middle, "CHANCE", 12, 8, 60, 9, { color = C.gold })
	kit:text(middle, "EACH", 84, 8, 60, 9, { align = "right", color = C.gold })
	kit:text(middle, "10TH*", 148, 8, 60, 9, { align = "right", color = C.gold })
	local drawOdds = Parts.odds(kit, middle, 8, 20, 204, 16)
	local rule = kit:text(middle, "", 10, 134, 204, 34, { color = C.muted, wrap = true })
	local function promise(y: number, rarity: string): TextLabel
		kit:text(middle, "SURE " .. string.upper(rarity) .. " WITHIN", 10, y, 172, 9, { color = Theme.Rarity[rarity] })
		return kit:text(middle, "", 172, y, 38, 9, { align = "right" })
	end
	local legendaryText = promise(172, "Legendary")
	local mythicText = promise(186, "Mythic")
	kit:button(middle, 8, 202, 204, 32, {
		text = "EVERY DRAGON'S CHANCE",
		onTap = function()
			Popups.dragonOdds(ctx)
		end,
	})

	-- Buttons.
	local one = kit:button(root, 376, 0, 194, 66, {
		color = C.blue,
		onTap = function()
			ctx.act("summon", 1, state.summon.free > 0)
		end,
	}, { Name = "Summon1" })
	local oneText = kit:text(one.root, "", 0, 13, 194, 18, { size = 2, align = "center", outline = true })
	local setOne = Parts.price(kit, one, "gem", 194, 34, 18)
	local freeText = kit:text(one.root, "", 0, 40, 194, 9, { align = "center", outline = true })
	local ten = kit:button(root, 376, 72, 194, 66, {
		color = C.amber,
		onTap = function()
			ctx.act("summon", 10, false)
		end,
	}, { Name = "Summon10" })
	kit:text(ten.root, "SUMMON X10", 0, 13, 194, 18, { size = 2, align = "center", outline = true })
	local setTen = Parts.price(kit, ten, "gem", 194, 34, 18)
	local guarantee = kit:text(root, "", 373, 141, 200, 22, { align = "center", color = C.good, wrap = true })
	local note = kit:image(root, "card", 376, 168, 194, 72)
	local noteText = kit:text(note, "", 8, 6, 178, 60, { wrap = true, align = "center" })

	return function()
		local summon = state.summon
		local free = summon.free > 0
		local gems = summon.balance or state.player.gems
		drawOdds(summon.odds, summon.tenthOdds)
		rule.Text = "*" .. Parts.tenthRule(summon.tenthOdds)
		bannerText.Text = string.upper(summon.banner)
		legendaryText.Text = tostring(summon.legendaryIn)
		mythicText.Text = tostring(summon.mythicIn)
		dustBar.set(state.player.starDust / summon.dustNeeded);
		(dustBar.label :: TextLabel).Text = state.player.starDust .. "/" .. summon.dustNeeded
		exchange.setEnabled(state.player.starDust >= summon.dustNeeded)

		oneText.Text = if free then "FREE SUMMON" else "SUMMON X1"
		one.setColor(if free then C.green else C.blue)
		one.setEnabled(free or gems >= summon.costOne)
		setOne(if free then "" else Format.short(summon.costOne))
		freeText.Text = if free then summon.free .. " LEFT TODAY" else ""
		setTen(Format.short(summon.costTen))
		ten.setEnabled(gems >= summon.costTen)
		guarantee.Text = "X10 ALWAYS HAS " .. Parts.a(summon.tenGuarantee) .. " OR BETTER"
		noteText.Text = if summon.balance
			then "ONLY GEMS YOU EARN BY PLAYING WORK HERE. YOU HAVE " .. Format.short(summon.balance) .. " OF THEM."
			else "COPIES OF A DRAGON YOU OWN BECOME STARS. EVERY SUMMON GIVES 1 STAR DUST."
		noteText.TextColor3 = if summon.balance then C.orange else C.muted
	end
end

local function build(ctx: Context.Context, content: Frame)
	local state = ctx.store.state
	local open: boolean? = nil
	local root: Frame
	local refresh: Refresh
	local function update()
		-- The altar can open or close while the player is looking at it.
		local step = state.tutorial
		local now = state.summon.open and (step == nil or step.altarOpen)
		if now ~= open then
			open = now
			if root then
				root:Destroy()
			end
			root = ctx.kit:box(content, 0, 0, Context.WIDTH, Context.HEIGHT)
			refresh = ((if open then buildAltar else buildSoon) :: (Context.Context, Frame) -> Refresh)(ctx, root)
		end
		refresh()
	end
	update()
	return function(changed: Context.Changed?)
		if not changed or changed.summon or changed.player or changed.tutorial then
			update()
		end
	end
end

local screen: Context.Screen = { title = "SUMMON ALTAR", icon = "orb", build = build }
return screen
