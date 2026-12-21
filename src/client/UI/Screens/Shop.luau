--!strict
-- Shop: packs, gems and passes. Prices are shown in Robux before the Roblox prompt opens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Format = require(UI:WaitForChild("Format"))
local Parts = require(UI:WaitForChild("Parts"))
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

	local grid = kit:grid(content, 0, 34, 570, 206, 138, 136, function(cell)
		local key = ""
		local root = kit:image(cell, "card", 0, 0, 138, 136)
		local name = kit:text(root, "", 0, 9, 138, 9, { align = "center", color = C.gold, outline = true })
		local icon = kit:image(root, "gem", 37, 16, 64, 64)
		local text = kit:text(root, "", 6, 80, 126, 22, { align = "center", color = C.muted, wrap = true })
		local tag = kit:image(root, "pill", 40, 62, 94, 14, C.red)
		local tagText = kit:text(tag, "", 0, 0, 94, 14, { align = "center", outline = true })
		local buy = kit:button(root, 8, 104, 122, 28, {
			color = C.green,
			onTap = function()
				ctx.act("buyProduct", key)
			end,
		})
		return function(product: Types.Product)
			key = product.key
			name.Text = string.upper(product.name)
			text.Text = string.upper(product.text)
			kit:setSprite(icon, product.icon)
			tag.Visible = product.tag ~= nil
			tagText.Text = product.tag or ""
			buy.setText(if product.owned then "OWNED" else Format.robux(product.price))
			buy.setEnabled(not product.owned)
		end
	end)
	local empty = Parts.empty(kit, content, "NOTHING HERE RIGHT NOW. COME BACK SOON.", 100, 100, 370, 40)

	function refresh()
		local list = {}
		for _, product in state.shop do
			if product.section == section then
				table.insert(list, product)
			end
		end
		grid.set(list)
		empty.Visible = #list == 0
		for id, tab in tabs do
			tab.setColor(if id == section then C.amber else C.purple)
		end
	end
	refresh()
	return function(changed: Context.Changed?)
		if not changed or changed.shop then
			refresh()
		end
	end
end

local screen: Context.Screen = { title = "SHOP", icon = "shop", build = build }
return screen
