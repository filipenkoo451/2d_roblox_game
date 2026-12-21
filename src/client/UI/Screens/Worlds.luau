--!strict
-- World map: travel to any world you have unlocked.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Types = require(UI:WaitForChild("Types"))

local C = Theme.Colors

local function build(ctx: Context.Context, content: Frame)
	local kit, state = ctx.kit, ctx.store.state
	local grid = kit:grid(content, 0, 0, 570, 240, 138, 118, function(cell)
		local id = 0
		local root = kit:image(cell, "slot", 0, 0, 138, 118)
		local number = kit:text(root, "", 0, 9, 138, 9, { align = "center", color = C.muted })
		local icon = kit:image(root, "fire", 53, 18, 32, 32)
		local lock = kit:icon(root, "lock", 59, 24, 2)
		local name = kit:text(root, "", 6, 52, 126, 22, { align = "center", outline = true, wrap = true })
		local info = kit:text(root, "", 6, 80, 126, 28, { align = "center", color = C.muted, wrap = true })
		local best = kit:text(root, "", 6, 76, 126, 9, { align = "center", color = C.gold })
		local go = kit:button(root, 8, 87, 122, 26, {
			onTap = function()
				ctx.act("travel", id)
			end,
		})
		return function(world: Types.World)
			id = world.id
			local here = state.wave.world == world.id
			kit:setSprite(root, "slot", if world.unlocked then Theme.Element[world.element] else C.grey)
			kit:setSprite(icon, string.lower(world.element))
			icon.Visible = world.unlocked
			lock.Visible = not world.unlocked
			number.Text = "WORLD " .. world.id
			name.Text = string.upper(world.name)
			name.TextColor3 = if world.unlocked then C.white else C.muted
			best.Visible = world.unlocked
			best.Text = "BEST WAVE " .. world.best
			info.Visible = not world.unlocked
			info.Text = string.upper(world.lockText or "LOCKED")
			go.root.Visible = world.unlocked
			go.setText(if here then "YOU ARE HERE" else "TRAVEL")
			go.setColor(if here then C.grey else C.green)
			go.setEnabled(not here)
		end
	end)
	grid.set(state.worlds)
	return function(changed: Context.Changed?)
		if not changed or changed.worlds or changed.wave then
			grid.set(state.worlds)
		end
	end
end

local screen: Context.Screen = { title = "WORLDS", icon = "map", build = build }
return screen
