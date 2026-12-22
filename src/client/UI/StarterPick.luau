--!strict
-- The very first screen: pick 1 of the 3 starter dragons. App shows it while
-- state.needsStarter is true. The choice is for good, so it takes two taps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Dragons = require(Config:WaitForChild("Dragons"))
local Theme = require(Config:WaitForChild("UiTheme"))
local Context = require(script.Parent:WaitForChild("Context"))
local Kit = require(script.Parent:WaitForChild("Kit"))

local C = Theme.Colors
local CARD_W, CARD_H, GAP = 190, 206, 10
local BUSY_SECONDS = 4 -- lets the player try again if the server never answers

local ROLE_TEXT = {
	Striker = "HITS ONE ENEMY VERY HARD",
	Breath = "BURNS A WHOLE WAVE",
	Guardian = "TAKES HITS FOR THE SQUAD",
	Mystic = "HEALS THE SQUAD",
} :: { [string]: string }

local StarterPick = {}

function StarterPick.build(ctx: Context.Context, gui: Instance): Frame
	local kit = ctx.kit
	local chosen: string? = nil
	local busy = false

	local layer = kit:box(gui, 0, 0, 0, 0, {
		Name = "StarterPick",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.ink,
		BackgroundTransparency = 0.12,
		Active = true, -- the battle and menus behind it can't be tapped
		ZIndex = 9,
	})
	local count = #Dragons.StarterIds
	local width = count * CARD_W + (count - 1) * GAP
	local stage = kit:box(layer, 0, 0, width, 320, { AnchorPoint = Vector2.new(0.5, 0.5), Position = kit:at(0.5, 0, 0.5, 0) })
	kit:text(stage, "PICK YOUR DRAGON", 0, 4, width, 18, { size = 2, align = "center", color = C.gold, outline = true })
	kit:text(stage, "YOUR FIRST FRIEND, FOR GOOD", 0, 28, width, 10, { align = "center", outline = true })

	local confirm: Kit.Button
	local cards: { { id: string, ring: ImageLabel, rays: ImageLabel, picture: ImageLabel } } = {}
	local function select(id: string)
		if busy then
			return
		end
		chosen = id
		for _, card in cards do
			local on = card.id == id
			card.ring.Visible = on
			card.rays.Visible = on
			if on then
				kit:pop(card.picture, 0.85)
			end
		end
		confirm.setText("START WITH " .. string.upper((Dragons.List :: any)[id].displayName))
		confirm.setEnabled(true)
	end

	for i, id in Dragons.StarterIds do
		local info = (Dragons.List :: any)[id]
		local color = Theme.Element[info.element]
		local x = (i - 1) * (CARD_W + GAP)
		local root = kit:tap(stage, "slot", x, 48, CARD_W, CARD_H, color, function()
			select(id)
		end, { Name = id })
		local window = kit:box(root, 4, 4, CARD_W - 8, 134, { ClipsDescendants = true })
		local rays = kit:image(window, "rays", (CARD_W - 8 - 192) / 2, -26, 192, 192, color, { ImageTransparency = 0.35, Visible = false })
		-- Placed by its centre, so it grows evenly when it pops.
		local picture, draw = kit:dragon(window, 0, 0, 128, "full", { AnchorPoint = Vector2.new(0.5, 0.5), Position = kit:at(0.5, 0, 0.5, 2) })
		draw(id, info.element)
		kit:text(root, string.upper(info.displayName), 0, 138, CARD_W, 18, { size = 2, align = "center", outline = true })
		local tag = string.upper(info.element .. " " .. info.role)
		local left = math.floor((CARD_W - 17 - #tag * Theme.TEXT) / 2)
		kit:image(root, string.lower(info.element), left, 159, 14, 14)
		kit:text(root, tag, left + 17, 162, #tag * Theme.TEXT + 4, 9, { color = color, outline = true })
		kit:text(root, ROLE_TEXT[info.role] or "", 6, 176, CARD_W - 12, 24, { align = "center", wrap = true })
		local ring = kit:image(root, "select", -1, -1, CARD_W + 2, CARD_H + 2, nil, { Visible = false })
		cards[i] = { id = id, ring = ring, rays = rays, picture = picture }
	end

	confirm = kit:button(stage, (width - 360) / 2, 266, 360, 44, {
		text = "TAP A DRAGON TO MEET IT",
		color = C.green,
		onTap = function()
			if not chosen or busy then
				return
			end
			busy = true
			confirm.setEnabled(false)
			layer:SetAttribute("Picked", chosen) -- App shows it once the server agrees
			ctx.act("chooseStarter", chosen)
			task.delay(BUSY_SECONDS, function()
				if layer.Parent then
					busy = false
					confirm.setEnabled(true)
				end
			end)
		end,
	}, { Name = "Confirm" })
	confirm.setEnabled(false)

	-- The rays pulse instead of turning: Roblox doesn't clip rotated images to their card.
	local step = 0
	ctx.onTick(function()
		step += 1
		for _, card in cards do
			card.rays.ImageTransparency = if step % 4 < 2 then 0.35 else 0.5
		end
	end)
	return layer
end

return StarterPick
