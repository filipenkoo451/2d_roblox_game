--!strict
-- Shop: packs, gems and passes. Prices are shown in Robux before the Roblox prompt opens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Format = require(UI:WaitForChild("Format"))
local Types = require(UI:WaitForChild("Types"))

local C = Theme.Colors

local SECTIONS = { "Packs", "Gems", "Passes" }

local function build(ctx: Context.Context, content: Frame)
	local kit, state = ctx.kit, ctx.store.state
	local section = if typeof(ctx.arg) == "string" then ctx.arg else SECTIONS[1]
	local refresh: () -> ()

	local tabs = {}
	for i, id in SECTIONS do
		tabs[id] = kit:button(content, (i - 1) * 106, 0, 102, 28, {
			text = string.upper(id),
			onTap = function()
				section = id
				refresh()
			end,
		})
	end

	local countdowns: { [TextLabel]: number } = {} -- limited packs on screen: when each one ends
	local grid = kit:grid(content, 0, 34, 570, 206, 281, 101, function(cell)
		local key = ""
		local root = kit:image(cell, "card", 0, 0, 281, 101)
		local plate = kit:image(root, "inset", 7, 7, 80, 87)
		local icon = kit:image(plate, "gem", 8, 11, 64, 64)
		local dragon, drawDragon = kit:dragon(plate, 8, 11, 64)
		local tag = kit:image(root, "pill", 3, 78, 88, 15, C.red)
		local tagText = kit:text(tag, "", 0, 0, 88, 15, { align = "center", outline = true })
		local name = kit:text(root, "", 94, 9, 182, 9, { color = C.gold, outline = true })
		local saving = kit:text(root, "", 94, 9, 180, 9, { align = "right", color = C.good, outline = true })
		local text = kit:text(root, "", 94, 21, 182, 44, { wrap = true, top = true })
		local buy = kit:button(root, 94, 67, 180, 28, {
			color = C.green,
			onTap = function()
				ctx.act("buyProduct", key)
			end,
		})
		return function(product: Types.Product)
			key = product.key
			name.Text = string.upper(product.name)
			text.Text = string.upper(product.text)
			dragon.Visible = product.art ~= nil
			icon.Visible = product.art == nil
			if product.art then
				drawDragon(product.art, "")
			else
				kit:setSprite(icon, product.icon)
			end
			local endsAt = product.endsAt
			countdowns[tagText] = endsAt :: any
			tag.Visible = product.tag ~= nil or endsAt ~= nil
			tagText.Text = if endsAt then Format.time(endsAt - ctx.now()) .. " LEFT" else product.tag or ""
			saving.Text = if product.saving then `SAVE {product.saving}%` else ""
			buy.setText(if product.owned then "OWNED" else Format.robux(product.price))
			buy.setEnabled(not product.owned)
		end
	end)
	local soon = kit:image(content, "card", 0, 34, 570, 206)
	kit:image(soon, "rays", 189, 0, 192, 192, C.main, { ImageTransparency = 0.5 })
	kit:image(soon, "shop", 237, 34, 96, 96)
	kit:text(soon, "THE MERCHANT IS UNPACKING", 0, 10, 570, 18, { size = 2, align = "center", color = C.gold, outline = true })
	kit:text(soon, "NOTHING TO BUY HERE YET. COME BACK SOON!", 0, 150, 570, 12, { align = "center", outline = true })

	function refresh()
		local list = {}
		table.clear(countdowns)
		for _, product in state.shop do
			if product.section == section and not (product.endsAt and product.endsAt <= ctx.now()) then
				table.insert(list, product)
			end
		end
		grid.set(list)
		soon.Visible = #list == 0
		grid.root.Visible = #list > 0
		for id, tab in tabs do
			tab.setColor(if id == section then C.amber else C.main)
		end
	end
	refresh()
	ctx.onTick(function()
		for label, endsAt in countdowns do
			local left = endsAt - ctx.now()
			if left <= 0 then
				refresh() -- it is over: take it off the shelf
				return
			end
			label.Text = Format.time(left) .. " LEFT"
		end
	end)
	return function(changed: Context.Changed?)
		if not changed or changed.shop then
			refresh()
		end
	end
end

local screen: Context.Screen = { title = "SHOP", icon = "shop", build = build }
return screen
