--!strict
-- Full-screen reveals: an egg cracking open, and the results of a summon.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig"))
local MergeLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MergeLook"))
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local Pets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Pets"))
local Arenas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Arenas"))
local Bosses = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Bosses"))
local Waves = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Waves"))
local Worlds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Worlds"))
local Format = require(script.Parent:WaitForChild("Format"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Types = require(script.Parent:WaitForChild("Types"))
local SoundPlayer = require(script.Parent.Parent:WaitForChild("SoundPlayer"))

local C = Theme.Colors
local MIDDLE = Vector2.new(0.5, 0.5)
local AWAY_SECONDS = 8
local MAX_ROWS = 4 -- rewards in one column
local BURST_FROM = 4 -- Epic: stars fly out
local CAVE_FROM = 5 -- Legendary: the hatching cave appears behind the dragon
local GRAND_FROM = 6 -- Mythic: the screen shakes under a second ring of light
local Reveal = {}
Reveal.WORLD_SECONDS = 5 -- long enough to read two lines

-- For a copy of a dragon the player owns: `stars` it has now, unless it had all 5 already.
-- `copies` counts every one the player has had, this one included, and
-- `tier` is how far the one they own is merged.
export type Prize = { name: string, art: string, rarity: string, element: string, isNew: boolean?, stars: number?, copies: number?, tier: number? }
export type Merged = { name: string, art: string, element: string, tier: number }
export type Evolved = { name: string, art: string, element: string, tier: number?, stage: string, from: string, gain: number }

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
		local hint = kit:text(layer, "TAP TO CONTINUE", 0, 0, 200, 10, { align = "center", color = C.white, outline = true }, {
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

-- A full-screen picture behind the scene, a little larger so a shaking screen shows no edge.
-- Without an uploaded picture the plain dark layer stays.
local function scenery(kit: Kit.Kit, layer: Instance, image: string, tint: Color3?)
	if image ~= "" then
		kit:picture(layer, image, tint, { AnchorPoint = MIDDLE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, kit:px(20), 1, kit:px(12)) })
	end
end

local function sunburst(kit: Kit.Kit, layer: Instance, y: number, rarity: string, scale: number, speed: number?): ImageLabel
	local rays = kit:image(layer, "rays", 0, 0, 96 * scale, 96 * scale, colorOf(rarity), { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, y) })
	local spin: RBXScriptConnection
	spin = RunService.RenderStepped:Connect(function(dt: number)
		if not rays.Parent then
			spin:Disconnect()
			return
		end
		rays.Rotation = (rays.Rotation + dt * (speed or 24)) % 360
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

-- Stars flying out from the middle.
local function burst(kit: Kit.Kit, layer: Instance, y: number, color: Color3, count: number)
	for i = 1, count do
		local angle = i / count * 2 * math.pi
		local far = 150 + i % 3 * 50
		local star = kit:icon(layer, "star", 0, 0, 1 + i % 2, if i % 3 == 0 then C.white else color, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, y) })
		TweenService:Create(star, TweenInfo.new(0.9 + i % 4 * 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = kit:at(0.5, math.cos(angle) * far, 0.5, y + math.sin(angle) * far * 0.7),
			ImageTransparency = 1,
		}):Play()
	end
end

local function flash(kit: Kit.Kit, layer: Instance, color: Color3, seconds: number)
	local white = kit:box(layer, 0, 0, 0, 0, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BackgroundTransparency = 0, ZIndex = 5 })
	TweenService:Create(white, TweenInfo.new(seconds), { BackgroundTransparency = 1 }):Play()
end

-- Shakes the whole scene, fading out. Yields.
local function quake(kit: Kit.Kit, layer: GuiObject, seconds: number)
	local steps = math.floor(seconds / 0.04)
	for i = steps, 1, -1 do
		if not layer.Parent then
			return
		end
		local reach = math.ceil(8 * i / steps)
		layer.Position = kit:at(0, if i % 2 == 0 then reach else -reach, 0, if i % 4 < 2 then reach // 2 else -(reach // 2))
		task.wait(0.04)
	end
	layer.Position = UDim2.new()
end

local function rankOf(rarity: string): number
	return table.find(Theme.RarityOrder, rarity) or 1
end

-- `isGift` tells whether the egg was a present, so its dragon isn't announced as a lucky find.
function Reveal.hatch(kit: Kit.Kit, gui: ScreenGui, prize: Prize, eggIcon: string?, isGift: (() -> boolean)?): GuiObject
	local layer, allowClose = backdrop(kit, gui)
	if eggIcon == "orb" then
		scenery(kit, layer, Arenas.Backdrops.Altar)
	end
	local size = if eggIcon then 96 else 128
	local egg = kit:image(layer, eggIcon or "egg_common", 0, 0, size, size, nil, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, -10) })

	local function stage(n: number)
		if not eggIcon then
			kit:setEgg(egg, prize.rarity, n)
		end
	end
	stage(1)
	local peeks = not eggIcon and Theme.EGG_SHEET ~= ""
	SoundPlayer.hatch(prize.rarity, if peeks then 2.25 else 1.65)

	task.spawn(function()
		-- Three wobbles, each harder than the last. The shell cracks on the second.
		for i = 1, 3 do
			if i == 2 then
				stage(2)
				SoundPlayer.play("EggCrack")
			end
			task.wait(0.35)
			SoundPlayer.play("EggWobble")
			for _, angle in { -1, 1, -1, 0 } do
				if not layer.Parent then
					return
				end
				egg.Rotation = angle * 5 * i
				task.wait(0.05)
			end
		end
		if peeks then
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
		local rank = rankOf(prize.rarity)
		local grand = rank >= GRAND_FROM
		if rank >= CAVE_FROM and not eggIcon then
			scenery(kit, layer, Arenas.Backdrops.RareHatch, colorOf(prize.rarity):Lerp(C.white, 0.4))
		end
		if grand then
			sunburst(kit, layer, -10 - lift, prize.rarity, 5, -14).ImageTransparency = 0.5
		end
		sunburst(kit, layer, -10 - lift, prize.rarity, 3)
		local picture, draw = kit:dragon(layer, 0, 0, size, "full", { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, -14 - lift) })
		draw(prize.art, prize.element)
		kit:pop(picture, 0.5)
		local function line(text: string, y: number, size: number, color: Color3)
			kit:text(layer, text, 0, 0, 440, size * 8 + 4, { size = size, align = "center", color = color, outline = true }, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, y) })
		end
		line(if isGift and isGift() then "YOUR GIFT HATCHED!" elseif prize.isNew then "NEW DRAGON!" elseif prize.copies and prize.copies > 1 then "ONE MORE!" elseif eggIcon == "orb" then "SUMMONED!" else "IT HATCHED!", if lift > 0 then -150 else -104, 2, C.white)
		line(string.upper(prize.name), 74, 3, C.white)
		line(string.upper(prize.rarity), 98, 2, colorOf(prize.rarity))
		local copies = prize.copies or 1
		local note = CombatConfig.copyNote(copies, prize.tier)
		if copies > 1 and note then
			line(string.upper(note), if prize.stars then 130 else 118, 1, C.gold)
		end
		if prize.stars then
			line(`YOUR {string.upper(prize.name)} NOW HAS {prize.stars} {if prize.stars == 1 then "STAR" else "STARS"} AND IS STRONGER!`, 118, 1, C.gold)
		end

		flash(kit, layer, C.white, if grand then 0.7 else 0.35)
		if rank >= BURST_FROM then
			burst(kit, layer, -10 - lift, colorOf(prize.rarity), rank * 6)
		end
		if grand then
			quake(kit, layer, 0.7)
		else
			task.wait(0.5)
		end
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
	scenery(kit, layer, Arenas.Backdrops.Altar)
	local best = 1
	for _, prize in prizes do
		best = math.max(best, table.find(Theme.RarityOrder, prize.rarity) or 1)
	end
	SoundPlayer.hatch(Theme.RarityOrder[best], 0)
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
			elseif prize.stars then
				kit:image(cell, "star", 6, 4, 12, 12, C.gold)
				kit:text(cell, tostring(prize.stars), 20, 7, 30, 9, { color = C.gold, outline = true })
			elseif prize.copies then
				kit:text(cell, "COPY " .. prize.copies, 6, 6, 80, 9, { color = C.gold, outline = true })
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

-- Five dragons fly together and one of the next tier stands there.
local FLY_SECONDS = 0.65 -- the merge sound lands then
function Reveal.merge(kit: Kit.Kit, gui: ScreenGui, dragon: Merged): GuiObject
	local layer, allowClose = backdrop(kit, gui)
	local tier = CombatConfig.MergeTiers[dragon.tier]
	local color = MergeLook.Colors[dragon.tier]
	local size = Kit.dragonSize(dragon.art)
	local lift = (size - 128) / 2
	SoundPlayer.play("Merge")
	local parts: { GuiObject } = {}
	for i = 1, 5 do
		local angle = (i / 5 - 0.25) * 2 * math.pi
		local picture, draw = kit:dragon(layer, 0, 0, 72, "full", { AnchorPoint = MIDDLE, Position = kit:at(0.5, math.cos(angle) * 190, 0.5, -10 + math.sin(angle) * 110) })
		draw(dragon.art, dragon.element, nil, dragon.tier - 1)
		TweenService:Create(picture, TweenInfo.new(FLY_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Position = kit:at(0.5, 0, 0.5, -14 - lift) }):Play()
		parts[i] = picture
	end
	task.spawn(function()
		task.wait(FLY_SECONDS)
		if not layer.Parent then
			return
		end
		for _, picture in parts do
			picture:Destroy()
		end
		local shown = if dragon.tier == #CombatConfig.MergeTiers then "Secret" else "Legendary" -- a Secret's rays run through the rainbow
		local rays = sunburst(kit, layer, -10 - lift, shown, 3 + dragon.tier * 0.5)
		if shown ~= "Secret" then
			rays.ImageColor3 = color
		end
		local picture, draw = kit:dragon(layer, 0, 0, size, "full", { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, -14 - lift) })
		draw(dragon.art, dragon.element, nil, dragon.tier)
		kit:pop(picture, 0.5)
		local function line(text: string, y: number, textSize: number, tint: Color3)
			kit:text(layer, text, 0, 0, 640, textSize * 8 + 4, { size = textSize, align = "center", color = tint, outline = true }, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, y) })
		end
		line("MERGED!", if lift > 0 then -150 else -104, 2, C.white)
		line(string.upper(tier.name), 72, 3, color)
		line(string.upper(dragon.name), 97, 2, C.white)
		local before = CombatConfig.MergeTiers[dragon.tier - 1]
		line(`{math.round((tier.bonus / (if before then before.bonus else 1) - 1) * 100)}% MORE HEALTH AND POWER`, 118, 1, C.good)
		flash(kit, layer, C.white, 0.5)
		burst(kit, layer, -10 - lift, color, 12 + dragon.tier * 8)
		if dragon.tier == #CombatConfig.MergeTiers then
			quake(kit, layer, 0.7)
		else
			task.wait(0.4)
		end
		if layer.Parent then
			allowClose()
		end
	end)
	return layer
end

-- A band across the screen when dragons reach their next evolution stage. It never blocks taps
-- and leaves by itself.
function Reveal.evolved(kit: Kit.Kit, gui: ScreenGui, dragons: { Evolved }): GuiObject
	local band = kit:box(gui, 0, 0, 0, 0, {
		Name = "Evolved",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.45),
		Size = UDim2.new(1, 0, 0, kit:px(132)),
		BackgroundColor3 = C.ink,
		BackgroundTransparency = 0.12,
		ZIndex = 9,
	})
	for _, y in { 0, 1 } do
		kit:box(band, 0, 0, 0, 0, { AnchorPoint = Vector2.new(0, y), Position = UDim2.fromScale(0, y), Size = UDim2.new(1, 0, 0, kit:px(3)), BackgroundColor3 = C.gold, BackgroundTransparency = 0 })
	end
	local count = math.min(4, #dragons)
	local function line(text: string, y: number, textSize: number, tint: Color3)
		kit:text(band, text, 0, 0, 600, textSize * 8 + 4, { size = textSize, align = "center", color = tint, outline = true }, { AnchorPoint = Vector2.new(0.5, 0), Position = kit:at(0.5, 0, 0, y) })
	end
	local first = dragons[1]
	line(if count == 1 then `{string.upper(first.name)} EVOLVED!` else `{count} DRAGONS EVOLVED!`, 9, 2, C.gold)
	local cellW = 134
	for i = 1, count do
		local dragon = dragons[i]
		local x = (i - 1 - (count - 1) / 2) * cellW
		local rays = kit:image(band, "rays", 0, 0, 84, 84, C.gold, { AnchorPoint = MIDDLE, Position = kit:at(0.5, x, 0, 64), ImageTransparency = 0.5 })
		TweenService:Create(rays, TweenInfo.new(3, Enum.EasingStyle.Linear), { Rotation = 90 }):Play()
		local picture, draw = kit:dragon(band, 0, 0, 72, "full", { AnchorPoint = MIDDLE, Position = kit:at(0.5, x, 0, 62), ZIndex = 2 })
		draw(dragon.art, dragon.element, nil, dragon.tier)
		kit:pop(picture, 0.6)
		kit:text(band, string.upper(if count == 1 then `{dragon.from} > {dragon.stage}` else dragon.stage), 0, 0, 300, 10, { align = "center", outline = true }, { AnchorPoint = Vector2.new(0.5, 0), Position = kit:at(0.5, x, 0, 102), ZIndex = 3 })
	end
	line(if count == 1 then `BIGGER, AND {first.gain}% STRONGER` else "BIGGER AND STRONGER", 115, 1, C.good)
	if not GuiService.ReducedMotionEnabled then
		burst(kit, band, -2, C.gold, 14)
	end
	task.delay(2.6, function()
		band:Destroy()
	end)
	return band
end

-- A pet egg: one quick wobble, because players open many in a row.
function Reveal.pet(kit: Kit.Kit, gui: ScreenGui, id: string, isNew: boolean): GuiObject
	local layer, allowClose = backdrop(kit, gui)
	local pet = Pets.get(id)
	if not pet then
		allowClose()
		return layer
	end
	SoundPlayer.hatch(pet.rarity, 0.45)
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

-- A band across the screen when a boss walks in. It never blocks taps and leaves by itself.
function Reveal.boss(kit: Kit.Kit, gui: ScreenGui, boss: Types.BossIntro): GuiObject
	local secret = boss.tier == "Secret"
	local color = if secret then C.pink else C.bad
	local band = kit:box(gui, 0, 0, 0, 0, {
		Name = "BossIntro",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.45),
		Size = UDim2.new(1, 0, 0, kit:px(112)),
		BackgroundColor3 = C.ink,
		BackgroundTransparency = 0.12,
		ZIndex = 9,
	})
	local inside = kit:box(band, 0, 0, 0, 0, { Size = UDim2.fromScale(1, 1), ClipsDescendants = true })
	local rays = kit:image(inside, "rays", 0, 0, 192, 192, color, { AnchorPoint = MIDDLE, Position = kit:at(1, -110, 0.5, 0), ImageTransparency = 0.4 })
	local edges = {}
	for i, y in { 0, 1 } do
		edges[i] = kit:box(band, 0, 0, 0, 0, { AnchorPoint = Vector2.new(0, y), Position = UDim2.fromScale(0, y), Size = UDim2.new(1, 0, 0, kit:px(4)), BackgroundColor3 = color, BackgroundTransparency = 0 })
	end
	-- The boss is taller than the band, so its head pokes out on top.
	local picture = kit:image(band, "swords", 0, 0, 128, 128, nil, { AnchorPoint = Vector2.new(0.5, 1), Position = kit:at(1, 80, 1, -4) })
	kit:setBoss(picture, boss.id or "")
	-- Names go up to 20 letters, so long ones are drawn a size smaller.
	local size = if #boss.name > 12 then 2 else 3
	local warning = kit:text(band, if secret then "A SECRET BOSS APPEARS!" else "BOSS INCOMING!", 60, 16, 360, 18, { size = 2, color = color, outline = true })
	kit:text(band, string.upper(boss.name), 60, 42, 360, size * 8 + 4, { size = size, color = C.white, outline = true })
	kit:text(band, string.upper(boss.title or ""), 60, 76, 360, 9, { color = C.gold, outline = true })

	TweenService:Create(picture, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = kit:at(1, -110, 1, -4) }):Play()
	task.spawn(function()
		for i = 1, 16 do
			task.wait(0.15)
			if not band.Parent then
				return
			end
			local lit = if i % 2 == 0 then color elseif secret then C.gold else C.white
			warning.TextColor3 = lit
			rays.ImageTransparency = if i % 2 == 0 then 0.4 else 0.15 -- turning it would break the clipping
			for _, edge in edges do
				edge.BackgroundColor3 = lit
			end
		end
		band:Destroy()
	end)
	return band
end

-- The first visit to a world: a strip above the fight with its name and what its fights are like.
-- It sits between the menu buttons, blocks nothing and goes away by itself.
function Reveal.world(kit: Kit.Kit, gui: ScreenGui, id: number): GuiObject
	local world, mechanic = Worlds.get(id), Waves.Mechanics[id]
	local w = 446
	local strip = kit:image(gui, "plate", 0, 0, w, 36, nil, { Name = "WorldIntro", AnchorPoint = Vector2.new(0.5, 0), Position = kit:at(0.5, -44, 0, 80), ZIndex = 1 })
	kit:text(strip, string.upper(world.name .. " - " .. mechanic.name), 0, 8, w, 9, { align = "center", color = world.accent:Lerp(C.white, 0.35), outline = true })
	kit:text(strip, string.upper(mechanic.hint), 0, 20, w, 9, { align = "center" })
	kit:pop(strip, 0.8)
	task.delay(Reveal.WORLD_SECONDS, function()
		strip:Destroy()
	end)
	return strip
end

-- Best rarity first, the same thing twice as "2X", and long numbers shortened. The rarity may
-- only be in the text ("EPIC GEAR").
local function tidy(rewards: { Types.Reward }): { Types.Reward }
	type Entry = { reward: Types.Reward, count: number, rank: number, at: number }
	local list: { Entry } = {}
	for at, reward in rewards do
		local text = Format.shorten(string.upper(reward.text), 4)
		local rank = 0
		for i, rarity in Theme.RarityOrder do
			if reward.rarity == rarity or string.match(text, "%a+") == string.upper(rarity) then
				rank = i
			end
		end
		local same = nil
		for _, entry in list do
			if entry.rank > 0 and entry.reward.text == text and entry.reward.icon == reward.icon then
				same = entry
			end
		end
		if same then
			same.count += 1
		else
			table.insert(list, { reward = { icon = reward.icon, rarity = reward.rarity, text = text }, count = 1, rank = rank, at = at })
		end
	end
	table.sort(list, function(a: Entry, b: Entry)
		return if a.rank ~= b.rank then a.rank > b.rank else a.at < b.at
	end)
	local out: { Types.Reward } = {}
	for i, entry in list do
		if entry.count > 1 then
			entry.reward.text = entry.count .. "X " .. entry.reward.text
		end
		out[i] = entry.reward
	end
	return out
end

-- The first win against a world's boss: the squad walks into the next world. After
-- the last world there is none, so the squad stands in the freed one and the story ends.
function Reveal.victory(kit: Kit.Kit, gui: ScreenGui, id: number, squad: { { art: string, element: string } }, rewards: { Types.Reward }): GuiObject
	local layer, allowClose = backdrop(kit, gui)
	local last = id >= #Worlds.List
	local world, following = Worlds.get(id), Worlds.get(if last then id else id + 1)
	local bossId = Bosses.forWorld(id, "World")
	local color = following.accent:Lerp(C.white, 0.35)
	local function line(text: string, y: number, size: number, tint: Color3): TextLabel
		return kit:text(layer, string.upper(text), 0, 0, 600, size * 8 + 4, { size = size, align = "center", color = tint, outline = true }, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, y) })
	end
	sunburst(kit, layer, -26, "Legendary", 5)
	kit:pop(line(`World {id} cleared!`, -112, 3, C.gold), 0.5)
	line(if bossId then Bosses.List[bossId].name .. " is beaten!" else world.name .. " is free!", -89, 1, C.white)

	local w, h = 372, 106
	local frame = kit:image(layer, "panel", 0, 0, w, h, nil, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, -26) })
	local view = kit:box(frame, 5, 5, w - 10, h - 10, { ClipsDescendants = true })
	for i, image in { following.far, following.near } do
		kit:picture(view, image, if i == 2 then following.nearTint else nil, { ZIndex = i })
	end
	-- They come in from the left and stop side by side.
	for i, dragon in squad do
		local size = 84
		local picture, draw = kit:dragon(view, 0, 0, size, "full", { AnchorPoint = Vector2.new(0.5, 1), Position = kit:at(0, -60, 1, -2), ZIndex = 4 })
		draw(dragon.art, dragon.element)
		local x = (w - 10) / 2 + ((#squad + 1) / 2 - i) * 82
		TweenService:Create(picture, TweenInfo.new(0.9 + i * 0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = kit:at(0, x, 1, -2) }):Play()
	end

	line(if last then "All 8 worlds are free!" else "New world: " .. following.name, 42, 2, if last then C.gold else color)
	kit:text(layer, string.upper(world.victory), 0, 0, 470, 24, { align = "center", color = C.white, wrap = true, outline = true }, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, 67) })
	-- What the win paid, side by side.
	local list = tidy(rewards)
	local total = -18
	for _, reward in list do
		total += 34 + #reward.text * Theme.TEXT + 18
	end
	local left = -total / 2
	for _, reward in list do
		kit:setReward(kit:image(layer, "chest", 0, 0, 26, 26, nil, { AnchorPoint = Vector2.new(0, 0.5), Position = kit:at(0.5, left, 0.5, 102) }), reward)
		kit:text(layer, reward.text, 0, 0, #reward.text * Theme.TEXT + 4, 9, { color = C.gold, outline = true }, { AnchorPoint = Vector2.new(0, 0.5), Position = kit:at(0.5, left + 34, 0.5, 103) })
		left += 34 + #reward.text * Theme.TEXT + 18
	end
	flash(kit, layer, C.white, 0.5)
	burst(kit, layer, -26, C.gold, 30)
	if last then
		task.spawn(function() -- the finale gets fireworks in the colors of every world
			for i, other in Worlds.List do
				task.wait(0.35)
				if not layer.Parent then
					return
				end
				burst(kit, layer, if i % 2 == 0 then -70 else 10, other.accent:Lerp(C.white, 0.3), 14)
			end
		end)
	end
	task.delay(1.2, function()
		if layer.Parent then
			allowClose()
		end
	end)
	return layer
end

-- A list of things the player just got, under a title. Two columns once there are many.
function Reveal.rewards(kit: Kit.Kit, gui: ScreenGui, title: string, rewards: { Types.Reward }, note: string?): GuiObject
	local layer, allowClose = backdrop(kit, gui)
	sunburst(kit, layer, 0, "Legendary", 3)
	SoundPlayer.play("Buy")
	local list = tidy(rewards)
	local columns = if #list > MAX_ROWS then 2 else 1
	local shown = if #list > MAX_ROWS * 2 then MAX_ROWS * 2 - 1 else #list
	local rows = if columns == 2 then math.ceil(math.min(#list, MAX_ROWS * 2) / 2) else #list
	local width = if columns == 2 then 460 else 340
	local top = if note then 96 else 46
	local card = kit:image(layer, "panel", 0, 0, width, top + rows * 30 + 22, nil, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, 0) })
	kit:text(card, string.upper(title), 0, 16, width, 18, { size = 2, align = "center", color = C.gold, outline = true })
	if note then
		kit:image(card, "trophy", width / 2 - 88, 42, 48, 48)
		kit:text(card, string.upper(note), width / 2 - 30, 61, 200, 10, { outline = true })
	end
	local function spot(i: number): (number, number)
		local column = (i - 1) % columns
		return (if columns == 2 then 24 + column * 216 else 88), top + (i - 1) // columns * 30
	end
	for i = 1, shown do
		local x, y = spot(i)
		kit:setReward(kit:image(card, "chest", x, y, 26, 26), list[i])
		kit:text(card, list[i].text, x + 34, y + 9, 182, 9, { outline = true })
	end
	if shown < #list then
		local x, y = spot(shown + 1)
		kit:text(card, "+" .. #list - shown .. " MORE", x + 34, y + 9, 182, 9, { color = C.muted, outline = true })
	end
	kit:pop(card, 0.8)
	allowClose()
	return layer
end

-- A present with a known content. The box and the words say "gift", never luck: no roll, no odds.
-- The player opens it with a tap; it opens by itself if they are away.
function Reveal.gift(kit: Kit.Kit, gui: ScreenGui, title: string, item: string, reward: Types.Reward?): GuiObject
	local layer, allowClose = backdrop(kit, gui)
	local rarity = if reward then reward.rarity or "Common" else "Common"
	local grand = rankOf(rarity) >= GRAND_FROM
	local size = if grand then 160 else 128
	local function line(text: string, y: number, textSize: number, color: Color3): TextLabel
		return kit:text(layer, text, 0, 0, 560, textSize * 8 + 4, { size = textSize, align = "center", color = color, outline = true }, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, y) })
	end
	line("A GIFT FOR YOU!", -134, 2, C.gold)
	local box = kit:image(layer, "gift", 0, 0, size, size, nil, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, -16) })
	kit:pop(box, 0.3)
	local tapText = line("TAP TO OPEN", 86, 2, C.white)

	local opened = false
	local function open()
		if opened or not layer.Parent then
			return
		end
		opened = true
		SoundPlayer.hatch(rarity, if grand then 0.7 else 0.3)
		tapText:Destroy()
		task.spawn(function()
			for i = 1, if grand then 14 else 6 do
				if not layer.Parent then
					return
				end
				box.Rotation = (if i % 2 == 0 then 1 else -1) * (if grand then 3 + i else 7)
				task.wait(0.05)
			end
			box.Rotation = 0
			local color = colorOf(rarity)
			if grand then
				local wide = sunburst(kit, layer, -50, rarity, 5, -14)
				wide.ImageTransparency, wide.ZIndex = 0.5, 0
			end
			sunburst(kit, layer, -50, rarity, 3).ZIndex = 0 -- behind the box
			kit:setSprite(box, "gift_open")
			box.Position = kit:at(0.5, 0, 0.5, if grand then 6 else 10)
			local pictureSize = if grand then 128 else 96
			local picture = kit:image(layer, "gift", 0, 0, pictureSize, pictureSize, nil, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, 0) })
			if reward then
				kit:setReward(picture, reward)
			end
			TweenService:Create(picture, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = kit:at(0.5, 0, 0.5, if grand then -56 else -46) }):Play()
			line(string.upper(title), 94, 2, C.white)
			line(string.upper(item), 118, 2, color)
			flash(kit, layer, if grand then color else C.white, if grand then 0.7 else 0.3)
			burst(kit, layer, -50, color, if grand then 36 else 12)
			if grand then
				quake(kit, layer, 0.8)
			else
				task.wait(0.4)
			end
			if layer.Parent then
				allowClose()
				task.wait(AWAY_SECONDS)
				layer:Destroy()
			end
		end)
	end
	layer.Activated:Connect(open)
	task.delay(4, open)
	return layer
end

-- What the squad earned while the player was away.
function Reveal.welcome(kit: Kit.Kit, gui: ScreenGui, gold: string, away: string, xp: string?, levels: number?): GuiObject
	local layer, allowClose = backdrop(kit, gui)
	sunburst(kit, layer, 0, "Legendary", 3)
	local gained = levels or 0
	SoundPlayer.play("Buy")
	local card = kit:image(layer, "panel", 0, 0, 340, 210 + (if xp then 28 else 0) + (if gained > 0 then 16 else 0), nil, { AnchorPoint = MIDDLE, Position = kit:at(0.5, 0, 0.5, 0) })
	kit:text(card, "WELCOME BACK!", 0, 16, 340, 18, { size = 2, align = "center", color = C.gold, outline = true })
	kit:image(card, "chest", 122, 42, 96, 96)
	kit:text(card, "YOUR DRAGONS FOUGHT FOR " .. away, 20, 142, 300, 24, { align = "center", wrap = true })
	local function row(icon: string, text: string, y: number, color: Color3)
		local width = #text * Theme.TEXT * 2
		local left = (340 - width - 30) / 2
		kit:image(card, icon, left, y, 24, 24)
		kit:text(card, text, left + 30, y + 3, width + 4, 18, { size = 2, color = color, outline = true })
	end
	row("coin", gold, 171, C.gold)
	if xp then
		row("xp", xp, 199, Theme.Rarity.Epic)
	end
	if gained > 0 then
		kit:text(card, "YOU GAINED " .. gained .. (if gained == 1 then " LEVEL!" else " LEVELS!"), 10, if xp then 230 else 202, 320, 9, { align = "center", color = C.good, outline = true })
	end
	kit:pop(card, 0.8)
	allowClose()
	return layer
end

return Reveal
