--!strict
-- Plays the recipes in Shared/Config/Effects on the battle stage. Owned by the
-- Enemies and bosses area. CombatView creates one player and calls shot, burst and play.
-- It only draws: damage and HP always come from the server's events.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Effects = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Effects"))

export type Point = { x: number, y: number } -- shares of the screen, centre of the fighter
export type Context = {
	caster: Point,
	targets: { Point }, -- enemies hit (or dragons, for a boss)
	squad: { Point }, -- living allies, for heals and shields
	mirror: boolean?, -- true when the attacker is on the right
}
export type Stage = {
	parent: GuiObject, -- the frame that holds the fighters
	groundY: number,
	behindZ: number,
	frontZ: number,
	flash: (color: Color3, strength: number) -> (),
	shake: (pixels: number, seconds: number) -> (),
	speed: () -> number, -- the current game speed
}

-- One picture on screen, with everything worked out before it starts.
export type Sprite = {
	image: string,
	at: number,
	life: number,
	height: number,
	foot: boolean,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	grow0: number,
	grow1: number,
	spin0: number,
	spin1: number,
	fadeIn: number,
	fadeOut: number,
	behind: boolean,
	ease: string,
	flip: boolean,
}

local EffectPlayer = {}
EffectPlayer.__index = EffectPlayer

-- Turns a recipe into a flat list of sprites. Pure, so it can be tested anywhere.
function EffectPlayer.expand(recipe: Effects.Recipe, context: Context, groundY: number): { Sprite }
	local sprites: { Sprite } = {}
	local mirror = context.mirror == true
	local direction = if mirror then -1 else 1

	for _, layer in recipe.layers do
		local origins: { Point }
		if layer.anchor == "Target" then
			origins = context.targets
		elseif layer.anchor == "Squad" then
			origins = context.squad
		elseif layer.anchor == "Caster" then
			origins = { context.caster }
		else
			origins = { { x = if mirror then 1 else 0, y = groundY } }
		end

		local grow = layer.grow or { 1, 1 }
		local spin = layer.spin or { 0, 0 }
		local dx, dy = layer.x or 0, layer.y or 0
		local toX, toY = layer.toX or dx, layer.toY or dy
		for originIndex, origin in origins do
			for i = 1, layer.count or 1 do
				-- Repeats step along x; copies on several fighters only step in time.
				local shift = (i - 1) * (layer.stepX or 0)
				local delay = (originIndex - 1 + i - 1) * (layer.stepT or 0)
				table.insert(sprites, {
					image = layer.image,
					at = layer.at + delay,
					life = layer.life,
					height = layer.height,
					foot = layer.foot == true,
					x0 = origin.x + (dx + shift) * direction,
					y0 = origin.y + dy,
					x1 = origin.x + (toX + shift) * direction,
					y1 = origin.y + toY,
					grow0 = grow[1],
					grow1 = grow[2],
					spin0 = spin[1] * direction,
					spin1 = spin[2] * direction,
					fadeIn = layer.fadeIn or 0,
					fadeOut = layer.fadeOut or 0,
					behind = layer.behind == true,
					ease = (layer.ease or "Linear") :: string,
					flip = mirror,
				})
			end
		end
	end
	return sprites
end

-- Screen pixels per art pixel, a whole number so pixels stay square.
function EffectPlayer.pixelScale(height: number, screenHeight: number, frame: number): number
	return math.max(1, math.floor(height * screenHeight / frame + 0.5))
end

local function eased(t: number, ease: string): number
	if ease == "In" then
		return t * t
	elseif ease == "Out" then
		return 1 - (1 - t) * (1 - t)
	end
	return t
end

type Live = {
	sprite: Sprite,
	label: ImageLabel,
	info: Effects.Image,
	size: number,
	time: number, -- negative while it waits to start
	onEnd: (() -> ())?,
}

function EffectPlayer.new(stage: Stage)
	local dim = Instance.new("Frame")
	dim.Name = "EffectDim"
	dim.Size = UDim2.fromScale(1.2, 1.2) -- wider than the screen, so shaking shows no edge
	dim.Position = UDim2.fromScale(-0.1, -0.1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.ZIndex = stage.behindZ - 1
	dim.Parent = stage.parent

	local self = setmetatable({
		stage = stage,
		dim = dim,
		dimAmount = 0,
		dimLeft = 0,
		dimLength = 1,
		live = {} :: { Live },
		pool = {} :: { ImageLabel },
		cues = {} :: { { time: number, run: () -> () } },
		clock = 0,
		lastFull = -math.huge,
		lastFlash = -math.huge,
		connection = nil :: RBXScriptConnection?,
	}, EffectPlayer)
	self.connection = RunService.RenderStepped:Connect(function(dt)
		(self :: any):_step(dt)
	end)
	return self
end

export type EffectPlayer = typeof(EffectPlayer.new(nil :: any))

function EffectPlayer._add(self: EffectPlayer, sprite: Sprite, color: Color3, tint: boolean, onEnd: (() -> ())?)
	if #self.live >= Effects.MAX_SPRITES then
		if onEnd then
			onEnd() -- the hit still has to show
		end
		return
	end
	local info = Effects.Images[sprite.image]
	local label: any = table.remove(self.pool)
	if not label then
		label = Instance.new("ImageLabel")
		label.BorderSizePixel = 0
		label.ResampleMode = Enum.ResamplerMode.Pixelated
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = label
	end
	local shown = label :: ImageLabel
	local drawn = info.image ~= ""
	shown.Name = sprite.image
	shown.Image = info.image
	shown.ImageColor3 = if tint then color else Color3.new(1, 1, 1)
	shown.BackgroundColor3 = color
	shown:SetAttribute("Drawn", drawn);
	(shown:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(if drawn then 0 else 1, 0)
	shown.AnchorPoint = Vector2.new(0.5, if sprite.foot then 1 else 0.5)
	shown.ZIndex = if sprite.behind then self.stage.behindZ else self.stage.frontZ
	shown.Visible = false
	shown.Parent = self.stage.parent
	local scale = EffectPlayer.pixelScale(sprite.height, self.stage.parent.AbsoluteSize.Y, info.frame)
	table.insert(self.live, {
		sprite = sprite,
		label = shown,
		info = info,
		size = info.frame * scale,
		time = -sprite.at,
		onEnd = onEnd,
	})
end

function EffectPlayer._cue(self: EffectPlayer, delay: number, run: () -> ())
	table.insert(self.cues, { time = self.clock + delay, run = run })
end

function EffectPlayer._flash(self: EffectPlayer, color: Color3, strength: number)
	-- Real time, not game time: the limit must hold at 3x speed too.
	local now = os.clock()
	if now - self.lastFlash >= Effects.FLASH_GAP then
		self.lastFlash = now
		self.stage.flash(color, math.min(strength, Effects.MAX_FLASH))
	end
end

function EffectPlayer._step(self: EffectPlayer, realDt: number)
	local dt = realDt * self.stage.speed()
	self.clock += dt

	local due: { { time: number, run: () -> () } } = {}
	for i = #self.cues, 1, -1 do
		if self.cues[i].time <= self.clock then
			table.insert(due, self.cues[i])
			table.remove(self.cues, i)
		end
	end
	table.sort(due, function(a: { time: number }, b: { time: number })
		return a.time < b.time
	end)
	for _, cue in due do
		cue.run()
	end

	for i = #self.live, 1, -1 do
		local item = self.live[i]
		local sprite, label = item.sprite, item.label
		item.time += dt
		if item.time >= sprite.life then
			table.remove(self.live, i)
			label.Visible = false
			table.insert(self.pool, label)
			if item.onEnd then
				item.onEnd()
			end
		elseif item.time >= 0 then
			local t = item.time / sprite.life
			local k = eased(t, sprite.ease)
			local size = item.size * (sprite.grow0 + (sprite.grow1 - sprite.grow0) * k)
			label.Position = UDim2.fromScale(sprite.x0 + (sprite.x1 - sprite.x0) * k, sprite.y0 + (sprite.y1 - sprite.y0) * k)
			label.Size = UDim2.fromOffset(size, size)
			label.Rotation = sprite.spin0 + (sprite.spin1 - sprite.spin0) * k

			local alpha = 1
			if sprite.fadeIn > 0 then
				alpha = math.min(alpha, item.time / sprite.fadeIn)
			end
			if sprite.fadeOut > 0 then
				alpha = math.min(alpha, (sprite.life - item.time) / sprite.fadeOut)
			end
			if label:GetAttribute("Drawn") then
				label.ImageTransparency = 1 - alpha
				label.BackgroundTransparency = 1
			else
				label.BackgroundTransparency = 1 - alpha * 0.6
			end

			-- Sheets are 2 x 2. A negative rect size mirrors the picture.
			local frame = item.info.frame
			local index = math.min(math.floor(t * item.info.frames), item.info.frames - 1)
			local column, row = index % 2, index // 2
			label.ImageRectSize = Vector2.new(if sprite.flip then -frame else frame, frame)
			label.ImageRectOffset = Vector2.new((column + (if sprite.flip then 1 else 0)) * frame, row * frame)
			label.Visible = true
		end
	end

	if self.dimLeft > 0 then
		self.dimLeft = math.max(0, self.dimLeft - dt)
		local passed = self.dimLength - self.dimLeft
		local k = math.min(1, passed / 0.15, self.dimLeft / 0.35)
		self.dim.BackgroundTransparency = 1 - self.dimAmount * k
	end
end

-- A basic attack: the shot flies, then `onHit` runs and the burst plays.
function EffectPlayer.shot(self: EffectPlayer, element: Effects.Element, from: Point, to: Point, crit: boolean?, onHit: () -> ())
	local color = Effects.Colors[element].main
	local shot = Effects.Shot
	local mirror = to.x < from.x
	self:_add({
		image = element .. "Shot",
		at = 0,
		life = shot.travel,
		height = shot.height * (if crit then shot.critScale else 1),
		foot = false,
		x0 = from.x,
		y0 = from.y,
		x1 = to.x,
		y1 = to.y,
		grow0 = 1,
		grow1 = 1,
		spin0 = 0,
		spin1 = shot.spin[element] * (if mirror then -1 else 1),
		fadeIn = 0,
		fadeOut = 0,
		behind = false,
		ease = "Linear",
		flip = mirror,
	}, color, false, function()
		onHit()
		self:burst(element, to, crit)
	end)
end

function EffectPlayer.burst(self: EffectPlayer, element: Effects.Element, at: Point, crit: boolean?)
	local burst = Effects.Burst
	self:_add({
		image = element .. "Burst",
		at = 0,
		life = burst.life,
		height = if crit then burst.critHeight else burst.height,
		foot = false,
		x0 = at.x,
		y0 = at.y,
		x1 = at.x,
		y1 = at.y,
		grow0 = 1,
		grow1 = 1,
		spin0 = 0,
		spin1 = 0,
		fadeIn = 0,
		fadeOut = 0.08,
		behind = false,
		ease = "Linear",
		flip = false,
	}, Effects.Colors[element].main, false)
end

function EffectPlayer._play(self: EffectPlayer, recipe: Effects.Recipe, element: Effects.Element, context: Context, tint: boolean, onImpact: () -> ())
	local color = Effects.Colors[element].main
	for _, sprite in EffectPlayer.expand(recipe, context, self.stage.groundY) do
		self:_add(sprite, color, tint, nil)
	end
	if recipe.dim then
		self.dimAmount = recipe.dim
		self.dimLength = recipe.length
		self.dimLeft = recipe.length
	end
	self:_cue(recipe.impactAt, function()
		if recipe.flash then
			self:_flash(color, recipe.flash)
		end
		if recipe.shake then
			self.stage.shake(recipe.shake[1], recipe.shake[2])
		end
		onImpact()
	end)
end

-- A dragon's ultimate. `onImpact` is when to show the damage, heals and deaths.
function EffectPlayer.ultimate(self: EffectPlayer, element: Effects.Element, target: string, context: Context, onImpact: () -> ())
	local support = Effects.Support[target] ~= nil
	local wantFull = not support and self.clock - self.lastFull >= Effects.FULL_GAP
	if wantFull then
		self.lastFull = self.clock
	end
	self:_play(Effects.ultimateFor(element, target, wantFull), element, context, support, onImpact)
end

-- A boss skill. The boss stands on the right, so everything is mirrored.
function EffectPlayer.bossSkill(self: EffectPlayer, element: Effects.Element, tier: string?, target: string, context: Context, onImpact: () -> ())
	local mirrored = table.clone(context)
	mirrored.mirror = true
	local recipe = Effects.bossSkillFor(element, tier, target)
	if recipe == Effects.BossSpecials[element] then
		self.lastFull = self.clock -- don't pile a dragon's full ultimate on top
	end
	self:_play(recipe, element, mirrored, false, onImpact)
end

-- Drops everything on screen, for a restart. Hits still waiting to show run now,
-- so no HP bar is left behind.
function EffectPlayer.clear(self: EffectPlayer)
	local cues = self.cues
	self.cues = {}
	local live = self.live
	self.live = {}
	for _, item in live do
		item.label.Visible = false
		table.insert(self.pool, item.label)
		if item.onEnd then
			item.onEnd()
		end
	end
	for _, cue in cues do
		cue.run()
	end
	self.dimLeft = 0
	self.dim.BackgroundTransparency = 1
end

return EffectPlayer
