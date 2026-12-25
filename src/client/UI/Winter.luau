--!strict
-- The Christmas look of the winter event: candy cane windows with snow and lights, snowflakes,
-- sparkles and the EVENT button. The pictures are assets/ui/winter.png (build_winter.py). Until
-- that is uploaded, Winter.kit gives nil and everything keeps the normal look.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local Atlas = require(script.Parent:WaitForChild("WinterAtlas"))
local Kit = require(script.Parent:WaitForChild("Kit"))

local FLAKES = { "flake5", "flake7", "flake5", "flake11" } -- in a window, the bigger ones are rarer and faster
local FLAKE_SECONDS = { flake5 = 15, flake7 = 11, flake11 = 8 } :: { [string]: number }
local SPARKS = 9
local SPARK_COLORS = { Color3.fromRGB(255, 255, 255), Theme.Colors.gold, Color3.fromRGB(255, 120, 132) }

local Winter = {}

-- A kit that draws the event's own frames instead of the blue ones, or nil without the picture.
function Winter.kit(k: number): Kit.Kit?
	if Theme.WINTER_IMAGE == "" then
		return nil
	end
	return Kit.new(k, { image = Theme.WINTER_IMAGE, sprites = Atlas.Sprites })
end

-- Repeats for as long as the target exists.
local function loop(target: GuiObject, seconds: number, goal: { [string]: any }, wait: number?)
	local tween = TweenService:Create(target, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, wait or 0), goal)
	tween:Play()
	target.Destroying:Once(function()
		tween:Cancel()
	end)
end

local function sprite(kit: Kit.Kit, parent: Instance, name: string, x: number, y: number, props: { [string]: any }?): ImageLabel
	local entry = Atlas.Sprites[name]
	return kit:image(parent, name, x, y, entry.w, entry.h, nil, props)
end

-- Snowflakes that fall behind the content of a window.
local function snow(kit: Kit.Kit, frame: Instance, w: number, h: number)
	local box = kit:box(frame, 6, 29, w - 12, h - 36, { ClipsDescendants = true, ZIndex = 0, Name = "Snowflakes" })
	local function fall(flake: ImageLabel, name: string, from: number)
		if not flake.Parent then
			return
		end
		local x = math.random()
		local seconds = FLAKE_SECONDS[name] * (0.85 + math.random() * 0.3) * (1.05 - from)
		flake.Position = UDim2.fromScale(x, from)
		TweenService:Create(flake, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Position = UDim2.fromScale(x - 0.03 - math.random() * 0.05, 1.02) }):Play()
		task.delay(seconds, fall, flake, name, -0.06)
	end
	for i = 1, math.floor(w * h / 9000) do -- 17 in the big window
		local name = FLAKES[(i - 1) % #FLAKES + 1]
		fall(sprite(kit, box, name, 0, 0, { ImageTransparency = if name == "flake5" then 0.6 else 0.45 }), name, math.random())
	end
end

-- Dresses a window frame of w x h. Only the sizes in WinterAtlas.Windows have a picture.
function Winter.dress(kit: Kit.Kit, frame: ImageLabel, w: number, h: number)
	for name, window in Atlas.Windows do
		if window.w == w and window.h == h then
			frame.ImageTransparency = 1
			sprite(kit, frame, name, -Atlas.SIDE, -Atlas.TOP, { ZIndex = 0, ImageTransparency = 0.05 })
			local still = GuiService.ReducedMotionEnabled
			-- Every other bulb glows, then the rest.
			for i = 1, 2 do
				local lights = sprite(kit, frame, name .. "_lights" .. i, window.lightsX, Atlas.LIGHTS_Y, { ZIndex = 0, ImageTransparency = if i == 1 or still then 0 else 1 })
				if not still then
					loop(lights, 0.7, { ImageTransparency = if i == 1 then 1 else 0 }, 0.35)
				end
			end
			if not still then
				snow(kit, frame, w, h)
			end
			return
		end
	end
end

-- Little stars that fly apart, for something that was just claimed. x, y: the middle.
function Winter.burst(kit: Kit.Kit, parent: Instance, x: number, y: number)
	if GuiService.ReducedMotionEnabled then
		return
	end
	for i = 1, SPARKS do
		local angle = (i + math.random() * 0.6) / SPARKS * math.pi * 2
		local far = 20 + math.random() * 16
		local star = sprite(kit, parent, if i % 3 == 0 then "sparkle_small" elseif i % 3 == 1 then "sparkle" else "flake7", 0, 0, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = kit:at(0, x, 0, y),
			ImageColor3 = SPARK_COLORS[i % #SPARK_COLORS + 1],
			ZIndex = 6,
			Name = "Spark",
		})
		TweenService:Create(star, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = kit:at(0, x + math.cos(angle) * far, 0, y + math.sin(angle) * far * 0.8),
			ImageTransparency = 1,
		}):Play()
		task.delay(0.7, star.Destroy, star)
	end
end

-- The EVENT button: a candy cane frame with snow on top and a twinkle.
function Winter.tile(k: number, tile: { root: ImageButton, dot: ImageLabel })
	local kit = Winter.kit(k)
	if not kit then
		return
	end
	kit:setSprite(tile.root, "event_tile")
	sprite(kit, tile.root, "event_snow", -2, -5)
	tile.dot.ZIndex = 3
	if not GuiService.ReducedMotionEnabled then
		for i, at in { Vector2.new(4, 9), Vector2.new(31, 21) } do
			local star = sprite(kit, tile.root, if i == 1 then "sparkle" else "sparkle_small", at.X, at.Y, { ImageTransparency = 1, ZIndex = 2 })
			loop(star, 0.45, { ImageTransparency = 0 }, 0.9 + i * 0.35)
		end
	end
end

return Winter
