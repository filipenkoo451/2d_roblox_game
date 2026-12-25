--!strict
-- World map: a window into every world. Travel to any you have unlocked; tap one to read what
-- makes its fights different.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Theme = require(Config:WaitForChild("UiTheme"))
local Waves = require(Config:WaitForChild("Waves"))
local Worlds = require(Config:WaitForChild("Worlds"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Kit = require(UI:WaitForChild("Kit"))
local Types = require(UI:WaitForChild("Types"))

local C = Theme.Colors

local CARD_W, CARD_H = 138, 96
local VIEW_W, VIEW_H = CARD_W - 8, CARD_H - 8
-- The part of the 960 x 270 background each card shows, at half size.
local CROP = Rect.new(300, 50, 300 + VIEW_W * 2, 50 + VIEW_H * 2)

local function build(ctx: Context.Context, content: Frame)
	local kit, state = ctx.kit, ctx.store.state
	local selected = state.wave.world
	local refresh: () -> ()
	local grid = kit:grid(content, 0, 0, 570, 198, CARD_W, CARD_H, function(cell)
		local id = 0
		local root = kit:tap(cell, "slot", 0, 0, CARD_W, CARD_H, nil, function()
			selected = id
			refresh()
		end)
		local function layer(): ImageLabel
			return Kit.make("ImageLabel", {
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Position = kit:at(0, 4, 0, 4),
				Size = kit:size(VIEW_W, VIEW_H),
				ImageRectOffset = CROP.Min,
				ImageRectSize = Vector2.new(CROP.Width, CROP.Height),
				ResampleMode = if kit.k >= 2 then Enum.ResamplerMode.Pixelated else Enum.ResamplerMode.Default,
			}, root)
		end
		local far, near = layer(), layer()
		local shade = kit:box(root, 4, 4, VIEW_W, VIEW_H, { BackgroundColor3 = C.ink })
		local band = kit:box(root, 4, 4, VIEW_W, 38, { BackgroundColor3 = C.ink, BackgroundTransparency = 0.4 })
		local number = kit:text(band, "", 0, 3, VIEW_W, 9, { align = "center", outline = true })
		local name = kit:text(band, "", 2, 13, VIEW_W - 4, 22, { align = "center", outline = true, wrap = true })
		local lock = kit:icon(root, "lock", 64, 45)
		local info = kit:text(root, "", 8, 62, CARD_W - 16, 24, { align = "center", outline = true, wrap = true })
		local best = kit:text(root, "", 6, 49, 126, 10, { align = "center", color = C.gold, outline = true })
		local go = kit:button(root, 8, 62, 122, 28, {
			onTap = function()
				ctx.act("travel", id)
			end,
		})
		local ring = kit:image(root, "select", -1, -1, CARD_W + 2, CARD_H + 2)
		return function(world: Types.World)
			id = world.id
			local look = Worlds.get(world.id)
			local here = state.wave.world == world.id
			far.Image, near.Image = look.far, look.near
			kit:setSprite(root, "slot", if world.unlocked then look.accent else C.grey)
			shade.BackgroundTransparency = if world.unlocked then 1 else 0.4
			number.Text = "WORLD " .. world.id
			number.TextColor3 = look.accent:Lerp(C.white, 0.35) -- dark accents stay readable
			name.Text = string.upper(world.name)
			lock.Visible = not world.unlocked
			best.Visible = world.unlocked
			-- `best` counts the wave of the boss itself, so it can't tell a beaten boss from a reached
			-- one. Only the last world, which opens nothing, goes on past it.
			local after = state.worlds[world.id + 1]
			best.Text = if after and after.unlocked or world.best > Waves.PER_WORLD then "CLEARED!" else "BEST WAVE " .. world.best
			info.Visible = not world.unlocked
			info.Text = string.upper(world.lockText or "LOCKED")
			go.root.Visible = world.unlocked
			go.setText(if here then "YOU ARE HERE" else "TRAVEL")
			go.setColor(if here then C.grey else C.green)
			go.setEnabled(not here)
			ring.Visible = world.id == selected
		end
	end)

	-- What the fights of the chosen world are like.
	local rule = kit:image(content, "card", 0, 202, 570, 38)
	kit:image(rule, "warn", 7, 7, 24, 24)
	local ruleName = kit:text(rule, "", 40, 8, 522, 9, { color = C.gold, outline = true })
	local ruleHint = kit:text(rule, "", 40, 21, 522, 9)

	function refresh()
		grid.set(state.worlds)
		local mechanic = Waves.Mechanics[selected]
		rule.Visible = mechanic ~= nil
		if mechanic then
			ruleName.Text = string.upper(`World {selected}: {mechanic.name}`)
			ruleHint.Text = string.upper(mechanic.hint)
		end
	end
	refresh()
	return function(changed: Context.Changed?)
		if not changed or changed.worlds or changed.wave then
			refresh()
		end
	end
end

local screen: Context.Screen = { title = "WORLDS", icon = "map", build = build }
return screen
