--!strict
-- Hatchery: four nests with timers, and the bag of eggs waiting for one.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Products = require(Config:WaitForChild("Products"))
local Theme = require(Config:WaitForChild("UiTheme"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Format = require(UI:WaitForChild("Format"))
local Parts = require(UI:WaitForChild("Parts"))
local Popups = require(UI:WaitForChild("Popups"))
local Types = require(UI:WaitForChild("Types"))

local C = Theme.Colors

-- Gems to finish an egg with this much time left. The server charges by the same table.
local function skipCost(secondsLeft: number): number
	for _, tier in Products.HatchTiers do
		if secondsLeft <= tier.maxSeconds then
			return tier.gems
		end
	end
	return Products.HatchTiers[#Products.HatchTiers].gems
end

local function build(ctx: Context.Context, content: Frame)
	local kit, state = ctx.kit, ctx.store.state

	type NestView = { root: ImageLabel, egg: ImageLabel, title: TextLabel, bar: any, button: any, setPrice: (string) -> (), price: Frame, lock: ImageLabel, info: TextLabel }
	local nests: { NestView } = {}
	for i = 1, 4 do
		local root = kit:image(content, "card", (i - 1) * 144, 0, 138, 156)
		local title = kit:text(root, "", 0, 8, 138, 9, { align = "center" })
		local egg = kit:image(root, "egg_common", 37, 22, 64, 64)
		kit:image(root, "nest", 37, 44, 64, 64) -- in front, so the egg sits in it
		local lock = kit:icon(root, "lock", 59, 52, 2)
		local info = kit:text(root, "", 8, 112, 122, 34, { align = "center", color = C.muted, wrap = true })
		local bar = kit:bar(root, 8, 108, 122, 12, C.orange, true)
		local button = kit:button(root, 8, 123, 122, 28, {
			onTap = function()
				local nest = state.nests[i]
				local inside = nest and nest.egg
				if not inside then
					return
				elseif ctx.now() >= (nest.readyAt or 0) then
					ctx.act("hatchNest", i)
				else
					ctx.act("quoteSkip", i, function(quote: Types.SkipQuote)
						if content.Parent then -- the window may have closed while the server answered
							Popups.skip(ctx, i, inside, quote)
						end
					end)
				end
			end,
		})
		local price = kit:box(button.root, 0, 0, 122, 24)
		kit:text(price, "SKIP", 14, 9, 40, 9, { outline = true })
		kit:image(price, "gem", 54, 5, 14, 14)
		local priceText = kit:text(price, "", 71, 9, 48, 9, { outline = true })
		nests[i] = {
			root = root,
			egg = egg,
			title = title,
			bar = bar,
			button = button,
			price = price,
			setPrice = function(amount)
				priceText.Text = amount
			end,
			lock = lock,
			info = info,
		}
	end

	local bagText = kit:text(content, "", 2, 162, 560, 9, { color = C.gold })
	local bag = kit:grid(content, 0, 174, 570, 66, 60, 60, function(cell)
		local uid = ""
		local root = kit:tap(cell, "slot", 0, 0, 60, 60, nil, function()
			if not state.autoNest then
				ctx.act("placeEgg", uid)
			end
		end)
		local icon = kit:image(root, "egg_common", 14, 4, 32, 32)
		local time = kit:text(root, "", 0, 46, 60, 9, { align = "center" })
		kit:image(root, "hourglass", 24, 34, 12, 12)
		return function(egg: Types.Egg)
			uid = egg.uid
			kit:setSprite(root, "slot", Theme.Rarity[egg.rarity])
			kit:setEgg(icon, egg.rarity)
			time.Text = Format.time(egg.hatchTime)
		end
	end, { ScrollingDirection = Enum.ScrollingDirection.X })
	local empty = Parts.empty(kit, content, "NO EGGS YET. WAVES DROP THEM, AND BOSSES ALWAYS DO.", 60, 180, 450, 44)

	-- Only what moves with the clock.
	local function tick()
		for i, view in nests do
			local nest = state.nests[i]
			local egg = nest and nest.egg
			if egg then
				local left = (nest.readyAt or 0) - ctx.now()
				local ready = left <= 0
				view.bar.set(1 - left / math.max(1, egg.hatchTime), if ready then C.good else C.orange)
				view.bar.label.Text = if ready then (if state.autoNest then "HATCHING" else "READY!") else Format.time(left)
				view.button.root.Visible = not (ready and state.autoNest)
				view.button.setText(if ready then "HATCH!" else "")
				view.button.setColor(if ready then C.green else C.purple)
				view.price.Visible = not ready
				view.setPrice(Format.short(skipCost(left)))
				kit:setEgg(view.egg, egg.rarity, if ready then 2 else 1)
				-- A ready egg wobbles to be noticed.
				view.egg.Rotation = if ready then (if math.floor(ctx.now() * 4) % 2 == 0 then -5 else 5) else 0
			end
		end
	end

	local function refresh()
		local free = 0
		for i, view in nests do
			local nest = state.nests[i]
			local open = nest ~= nil and nest.unlocked
			local egg = nest and nest.egg
			if open and not egg then
				free += 1
			end
			view.egg.Visible = egg ~= nil
			view.bar.root.Visible = egg ~= nil
			view.button.root.Visible = egg ~= nil
			view.lock.Visible = not open
			view.info.Visible = egg == nil
			view.info.Text = if open then (if state.autoNest then "WAITING FOR AN EGG" else "TAP AN EGG BELOW") else (nest and nest.unlockText or "LOCKED")
			view.title.Text = if egg then string.upper(egg.rarity) else "NEST " .. i
			view.title.TextColor3 = if egg then Theme.Rarity[egg.rarity] else C.muted
		end
		bag.set(Parts.byRarity(state.eggs))
		empty.Visible = #state.eggs == 0
		bagText.Text = "EGG BAG " .. #state.eggs .. (if #state.eggs > 0 and free > 0 and not state.autoNest then "   TAP ONE TO START HATCHING" elseif #state.eggs > 0 and state.autoNest then "   THE NEXT FREE NEST TAKES ONE" elseif #state.eggs > 0 then "   ALL NESTS ARE BUSY" else "")
		tick()
	end
	refresh()
	ctx.onTick(tick)
	return function(changed: Context.Changed?)
		if not changed or changed.eggs or changed.nests then
			refresh()
		end
	end
end

local screen: Context.Screen = { title = "HATCHERY", icon = "egg_nest", build = build }
return screen
