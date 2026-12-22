--!strict
-- Full-screen reveals: an egg cracking open, and the results of a summon.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local Pets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Pets"))
local Kit = require(script.Parent:WaitForChild("Kit"))

local C = Theme.Colors
local MIDDLE = Vector2.new(0.5, 0.5)
local AWAY_SECONDS = 8
local Reveal = {}

export type Prize = { name: string, art: string, rarity: string, element: string, isNew: boolean? }

local function colorOf(rarity: string): Color3
	if rarity == "Secret" then
		return Color3.fromHSV(os.clock() * 0.4 % 1, 0.55, 1)
	end
	return Theme.Rarity[rarity] or C.white
end

-- Dark full-screen layer that swallows taps. Returns the layer and a function that arms closing.
local function backdrop(kit: Kit.Kit, gui: ScreenGui): (TextButton, (onClose: (() -> ())?) -> ())
	local layer = Kit.make("TextButton", {
		Name = "Reveal",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.ink,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 10,
	}, gui)
	return layer, function(onClose)
		local hint = kit:text(layer, "TAP TO CONTINUE", 0, 0, 200, 10, { align = "center", color = C.muted }, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = kit:at(0.5, 0, 1, -12),
		})
		hint.Name = "Hint"
		layer.Activated:Connect(function()
			layer:Destroy()
			if onClose then
				onClose()
			end
		end)
	end
end

local function sunburst(kit: Kit.Kit, layer: Instance, y: number, rarity: string, scale: number): ImageLabel
	local rays = kit:image(layer, "rays", 0, 0, 96 * scale, 96 * scale, colorOf(rarity), { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, y) })
	local spin: RBXScriptConnection
	spin = RunService.RenderStepped:Connect(function(dt)
		if not rays.Parent then
			spin:Disconnect()
			return
		end
		rays.Rotation = (rays.Rotation + dt * 24) % 360
		if rarity == "Secret" then
			rays.ImageColor3 = colorOf(rarity)
		end
	end)
	-- RenderStepped stops firing for us once the layer is gone.
	layer.Destroying:Once(function()
		spin:Disconnect()
	end)
	return rays
end

function Reveal.hatch(kit: Kit.Kit, gui: ScreenGui, prize: Prize, eggIcon: string?): GuiObject
	local layer, allowClose = backdrop(kit, gui)
	local size = if eggIcon then 96 else 128
	local egg = kit:image(layer, eggIcon or "egg_common", 0, 0, size, size, nil, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, -10) })

	local function stage(n: number)
		if not eggIcon then
			kit:setEgg(egg, prize.rarity, n)
		end
	end
	stage(1)

	task.spawn(function()
		-- Three wobbles, each harder than the last. The shell cracks on the second.
		for i = 1, 3 do
			if i == 2 then
				stage(2)
			end
			task.wait(0.35)
			for _, angle in { -1, 1, -1, 0 } do
				if not layer.Parent then
					return
				end
				egg.Rotation = angle * 5 * i
				task.wait(0.05)
			end
		end
		if not eggIcon and Theme.EGG_SHEET ~= "" then
			stage(3) -- the hatchling peeks out
			kit:pop(egg, 0.9)
			task.wait(0.6)
			if not layer.Parent then
				return
			end
		end
		egg:Destroy()

		-- Every dragon is drawn at its own size, so the big ones tower over the cubs.
		local size = Kit.dragonSize(prize.art)
		local lift = (size - 128) / 2
		sunburst(kit, layer, -10 - lift, prize.rarity, 3)
		local picture, draw = kit:dragon(layer, 0, 0, size, "full", { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, -14 - lift) })
		draw(prize.art, prize.element)
		kit:pop(picture, 0.5)
		local function line(text: string, y: number, size: number, color: Color3)
			kit:text(layer, text, 0, 0, 400, size * 8 + 4, { size = size, align = "center", color = color, outline = true }, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, y) })
		end
		line(if prize.isNew then "NEW DRAGON!" elseif eggIcon == "orb" then "SUMMONED!" else "IT HATCHED!", if lift > 0 then -150 else -104, 2, C.white)
		line(string.upper(prize.name), 74, 3, C.white)
		line(string.upper(prize.rarity), 98, 2, colorOf(prize.rarity))

		local white = kit:box(layer, 0, 0, 0, 0, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, BackgroundTransparency = 0, ZIndex = 5 })
		TweenService:Create(white, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
		task.wait(0.5)
		if layer.Parent then
			allowClose()
		end
		-- Eggs hatch by themselves, so don't hold up a player who is away.
		if not eggIcon then
			task.wait(AWAY_SECONDS)
			layer:Destroy()
		end
	end)
	return layer
end

function Reveal.summon(kit: Kit.Kit, gui: ScreenGui, prizes: { Prize }): GuiObject
	if #prizes == 1 then
		return Reveal.hatch(kit, gui, prizes[1], "orb")
	end
	local layer, allowClose = backdrop(kit, gui)
	local best = 1
	for _, prize in prizes do
		best = math.max(best, table.find(Theme.RarityOrder, prize.rarity) or 1)
	end
	sunburst(kit, layer, 0, Theme.RarityOrder[best], 3)
	kit:text(layer, "SUMMON RESULTS", 0, 0, 400, 20, { size = 2, align = "center", color = C.gold, outline = true }, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, -122) })

	local cellW, cellH, gap, perRow = 100, 98, 5, 5
	local rows = math.ceil(#prizes / perRow)
	task.spawn(function()
		for i, prize in prizes do
			if not layer.Parent then
				return
			end
			local row = (i - 1) // perRow
			local inRow = math.min(perRow, #prizes - row * perRow)
			local x = ((i - 1) % perRow - (inRow - 1) / 2) * (cellW + gap)
			local y = (row - (rows - 1) / 2) * (cellH + gap) + 4
			local color = colorOf(prize.rarity)
			local cell = kit:image(layer, "slot", 0, 0, cellW, cellH, color, { AnchorPoint = MIDDLE, Position = kit:at(0.5, x, 0.5, y) })
			local _, draw = kit:dragon(cell, 18, 6, 64)
			draw(prize.art, prize.element)
			kit:text(cell, string.upper(prize.name), 2, 72, cellW - 4, 9, { align = "center" })
			kit:text(cell, string.upper(prize.rarity), 2, 83, cellW - 4, 9, { align = "center", color = color })
			if prize.isNew then
				kit:text(cell, "NEW", 6, 6, 30, 9, { color = C.gold, outline = true })
			end
			task.wait(0.09)
		end
		task.wait(0.2)
		if layer.Parent then
			allowClose()
		end
	end)
	return layer
end

-- A pet egg: one quick wobble, because players open many in a row.
function Reveal.pet(kit: Kit.Kit, gui: ScreenGui, id: string, isNew: boolean): GuiObject
	local layer, allowClose = backdrop(kit, gui)
	local pet = Pets.get(id)
	if not pet then
		allowClose()
		return layer
	end
	local egg = kit:image(layer, "egg_pet", 0, 0, 128, 128, nil, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, -10) })
	task.spawn(function()
		task.wait(0.15)
		for _, angle in { -8, 8, -12, 12, 0 } do
			if not layer.Parent then
				return
			end
			egg.Rotation = angle
			task.wait(0.06)
		end
		egg:Destroy()
		sunburst(kit, layer, -10, pet.rarity, 2)
		local picture = kit:image(layer, "pet", 0, 0, 128, 128, nil, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, -14) })
		kit:setPet(picture, id)
		kit:pop(picture, 0.5)
		local function line(text: string, y: number, size: number, color: Color3)
			kit:text(layer, text, 0, 0, 440, size * 8 + 4, { size = size, align = "center", color = color, outline = true }, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, y) })
		end
		line(if isNew then "NEW PET!" else "ONE MORE!", -100, 2, C.white)
		line(string.upper(pet.name), 72, 2, C.white)
		line(string.upper(pet.rarity), 92, 2, colorOf(pet.rarity))
		line(string.upper(Pets.buffText(pet, false)), 112, 1, C.good)
		task.wait(0.2)
		if layer.Parent then
			allowClose()
		end
	end)
	return layer
end

-- What the squad earned while the player was away.
function Reveal.welcome(kit: Kit.Kit, gui: ScreenGui, gold: string, away: string): GuiObject
	local layer, allowClose = backdrop(kit, gui)
	sunburst(kit, layer, 0, "Legendary", 3)
	local card = kit:image(layer, "panel", 0, 0, 340, 210, nil, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, 0) })
	kit:text(card, "WELCOME BACK!", 0, 16, 340, 18, { size = 2, align = "center", color = C.gold, outline = true })
	kit:image(card, "chest", 122, 42, 96, 96)
	kit:text(card, "YOUR DRAGONS KEPT FIGHTING FOR " .. away, 20, 142, 300, 24, { align = "center", wrap = true })
	local width = #gold * Theme.TEXT * 2
	local left = (340 - width - 30) / 2
	kit:image(card, "coin", left, 171, 24, 24)
	kit:text(card, gold, left + 30, 174, width + 4, 18, { size = 2, color = C.gold, outline = true })
	kit:pop(card, 0.8)
	allowClose()
	return layer
end

return Reveal
