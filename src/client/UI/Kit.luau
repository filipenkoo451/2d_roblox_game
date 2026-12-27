--!strict
-- Building blocks for every screen: frames, text, buttons, bars, grids and dragon pictures.
-- All positions and sizes are in art pixels; `k` screen pixels are drawn for each one. The UI
-- multiplies by k itself instead of using UIScale so borders and text land on whole pixels.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Config"):WaitForChild("UiTheme"))
local Bosses = require(Shared:WaitForChild("Config"):WaitForChild("Bosses"))
local EnemySheetsModule = Shared:FindFirstChild("EnemySheets")
local EnemySheets: { [string]: any }? = if EnemySheetsModule then (require :: any)(EnemySheetsModule) else nil
local Pets = require(Shared:WaitForChild("Config"):WaitForChild("Pets"))
-- Drawn icons on their own sheet; until it is uploaded the atlas has simpler ones.
local IconsModule = Shared:WaitForChild("Config"):FindFirstChild("Icons")
local Icons: { SHEET: string, Frames: { [string]: Vector2 } }? = if IconsModule then (require :: any)(IconsModule) else nil
local SpriteSheets = require(Shared:WaitForChild("SpriteSheets"))
local MergeLook = require(Shared:WaitForChild("MergeLook"))
local Atlas = require(script.Parent:WaitForChild("Atlas"))
local SoundPlayer = require(script.Parent.Parent:WaitForChild("SoundPlayer"))

local Kit = {}
Kit.__index = Kit

local C = Theme.Colors
local BLACK = Color3.new(0, 0, 0)

type Props = { [string]: any }
export type TextOptions = { size: number?, align: string?, color: Color3?, outline: boolean?, wrap: boolean?, top: boolean?, fit: boolean? }
export type Button = {
	root: ImageButton,
	label: TextLabel,
	setText: (string) -> (),
	setColor: (Color3) -> (),
	setEnabled: (boolean) -> (),
}
export type ButtonOptions = {
	text: string?,
	color: Color3?,
	icon: string?,
	iconSize: number?,
	textSize: number?,
	textColor: Color3?,
	onTap: (() -> ())?,
}
export type Bar = { root: GuiObject, label: TextLabel?, set: (number, Color3?) -> () }
export type Grid = { root: ScrollingFrame, set: ({ any }) -> () }
-- Pictures that replace atlas sprites of the same name, for a screen with its own look.
export type Skin = { image: string, sprites: { [string]: Atlas.Entry } }
export type Kit = typeof(setmetatable({} :: { k: number, skin: Skin? }, Kit))

local ALIGN = {
	left = Enum.TextXAlignment.Left,
	center = Enum.TextXAlignment.Center,
	right = Enum.TextXAlignment.Right,
} :: { [string]: Enum.TextXAlignment }

function Kit.new(k: number, skin: Skin?): Kit
	return setmetatable({ k = k, skin = skin }, Kit)
end

local function make(className: string, props: Props, parent: Instance?): any
	local inst = Instance.new(className) :: any
	for key, value in props do
		inst[key] = value
	end
	inst.Parent = parent
	return inst
end
Kit.make = make

function Kit.px(self: Kit, n: number): number
	return math.round(n * self.k)
end

function Kit.size(self: Kit, w: number, h: number): UDim2
	return UDim2.fromOffset(self:px(w), self:px(h))
end

-- Position from an anchor point of the parent (0 to 1) plus art pixels.
function Kit.at(self: Kit, sx: number, x: number, sy: number, y: number): UDim2
	return UDim2.new(sx, self:px(x), sy, self:px(y))
end

local function merge(base: Props, extra: Props?): Props
	if extra then
		for key, value in extra do
			base[key] = value
		end
	end
	return base
end

function Kit.box(self: Kit, parent: Instance, x: number, y: number, w: number, h: number, props: Props?): Frame
	return make("Frame", merge({
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = self:at(0, x, 0, y),
		Size = self:size(w, h),
	}, props), parent)
end

local ITEM_FRAME = 64
local CANE_FRAME = 48

local function showPart(target: any, sheet: string, offset: Vector2, size: Vector2)
	target.BackgroundTransparency = 1
	target.Image = sheet
	target.ImageRectOffset = offset
	target.ImageRectSize = size
	target.ImageColor3 = C.white
	target.ScaleType = Enum.ScaleType.Stretch
	-- Pixelated drops rows of pixels when a picture is drawn smaller than it is.
	target.ResampleMode = if target.Size.X.Offset >= size.X then Enum.ResamplerMode.Pixelated else Enum.ResamplerMode.Default
end

-- Points an ImageLabel or ImageButton at an atlas sprite.
function Kit.setSprite(self: Kit, target: any, name: string, tint: Color3?)
	if name == "cane" then
		-- The event's candy has its own picture; until it is uploaded, red claws stand in.
		if Theme.CANE_IMAGE ~= "" then
			showPart(target, Theme.CANE_IMAGE, Vector2.zero, Vector2.new(CANE_FRAME, CANE_FRAME))
			return
		end
		name, tint = "claws", C.bad
	end
	local skin = self.skin
	local skinned = if skin then skin.sprites[name] else nil
	local entry = skinned or Atlas[name]
	assert(entry, "No UI sprite called " .. name)
	local color = tint or C.white
	local frame = if Icons and Icons.SHEET ~= "" then Icons.Frames[name] else nil
	if Icons and frame then
		showPart(target, Icons.SHEET, frame, Vector2.new(ITEM_FRAME, ITEM_FRAME))
		target.ImageColor3 = color
		return
	end
	if Theme.ATLAS_IMAGE == "" and not skinned then
		-- Not uploaded yet: frames become flat boxes, icons stay empty.
		target.BackgroundTransparency = if entry.slice then 0 else 1
		target.BackgroundColor3 = if tint then tint:Lerp(C.ink, 0.35) else C.empty
		return
	end
	target.Image = if skin and skinned then skin.image else Theme.ATLAS_IMAGE
	target.ImageRectOffset = Vector2.new(entry.x, entry.y)
	target.ImageRectSize = Vector2.new(entry.w, entry.h)
	target.ImageColor3 = color
	-- Whole windows would lose rows of pixels on screens that are smaller than the design.
	target.ResampleMode = if skinned and self.k < 1 then Enum.ResamplerMode.Default else Enum.ResamplerMode.Pixelated
	if entry.slice then
		target.ScaleType = Enum.ScaleType.Slice
		target.SliceCenter = entry.slice
		target.SliceScale = self.k
	else
		target.ScaleType = Enum.ScaleType.Stretch
	end
end

-- Points an image at one item picture, or at an atlas icon while the sheet isn't uploaded.
local function setItem(self: Kit, target: any, sheet: string, rarity: string, row: number, fallback: string)
	local column = table.find(Theme.RarityOrder, rarity) or 1
	if sheet == "" then
		self:setSprite(target, fallback)
		return
	end
	showPart(target, sheet, Vector2.new(column - 1, row - 1) * ITEM_FRAME, Vector2.new(ITEM_FRAME, ITEM_FRAME))
end

-- stage: 1 whole, 2 cracked, 3 hatching.
function Kit.setEgg(self: Kit, target: any, rarity: string, stage: number?)
	setItem(self, target, Theme.EGG_SHEET, rarity, stage or 1, "egg_" .. string.lower(rarity))
end

function Kit.setGear(self: Kit, target: any, slot: string, rarity: string)
	local icon = "saddle"
	for _, def in Theme.GearSlots do
		if def.id == slot then
			icon = def.icon
		end
	end
	setItem(self, target, Theme.GEAR_SHEET, rarity, table.find(Theme.GearSheetRows, slot) or 1, icon)
end

-- A reward: an egg or a piece of gear of some rarity, or any atlas icon.
function Kit.setReward(self: Kit, target: any, reward: { icon: string, rarity: string? })
	if reward.icon == "egg" then
		self:setEgg(target, reward.rarity or "Common")
	elseif reward.rarity and table.find(Theme.GearSheetRows, reward.icon) then
		self:setGear(target, reward.icon, reward.rarity)
	else
		self:setSprite(target, if reward.icon == "cane" or Atlas[reward.icon] then reward.icon else "chest")
	end
end

-- Atlas icons that stand in for the real pets until their sheet is uploaded.
local PET_ICONS = { Fairy = "pet_fairy", Wyvern = "pet_wyvern", Owlet = "pet_owl", Kitten = "pet_cat", Puff = "pet_cloud", Beetle = "pet_beetle", Sprite = "pet_sprite" } :: { [string]: string }

function Kit.setPet(self: Kit, target: any, id: string, golden: boolean?)
	local pet = Pets.get(id)
	local sheet = if golden and Pets.SHEET_GOLDEN ~= "" then Pets.SHEET_GOLDEN else Pets.SHEET
	if pet and sheet ~= "" then
		local offset, size = Pets.frame(pet)
		showPart(target, sheet, offset, size)
		return
	end
	for word, icon in PET_ICONS do
		if string.find(id, word, 1, true) then
			self:setSprite(target, icon)
			return
		end
	end
	self:setSprite(target, "pet", if pet then Theme.Rarity[pet.rarity] else nil)
end

-- A boss by its id in Config/Bosses; its element's icon until the enemy sheets are in.
function Kit.setBoss(self: Kit, target: any, id: string)
	local boss = Bosses.List[id]
	local sheet = if boss and EnemySheets then EnemySheets[boss.sprite] else nil
	if sheet then
		showPart(target, sheet.image, sheet.offset, Vector2.new(sheet.size, sheet.size))
	else
		self:setSprite(target, if boss then string.lower(boss.element) else "swords")
	end
end

function Kit.image(self: Kit, parent: Instance, name: string, x: number, y: number, w: number, h: number, tint: Color3?, props: Props?): ImageLabel
	local image = make("ImageLabel", merge({
		Name = name,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = self:at(0, x, 0, y),
		Size = self:size(w, h),
		ImageTransparency = Theme.SeeThrough[name] or 0,
	}, props), nil)
	self:setSprite(image, name, tint)
	image.Parent = parent
	return image
end

-- A whole pixel-art picture that fills its box, behind everything else in the parent.
function Kit.picture(_self: Kit, parent: Instance, image: string, tint: Color3?, props: Props?): ImageLabel
	return make("ImageLabel", merge({
		Name = "Picture",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Image = image,
		ImageColor3 = tint or Color3.new(1, 1, 1),
		ResampleMode = Enum.ResamplerMode.Pixelated,
		ScaleType = Enum.ScaleType.Crop,
		ZIndex = 0,
	}, props), parent)
end

-- Draws an icon at its own size times `scale`.
function Kit.icon(self: Kit, parent: Instance, name: string, x: number, y: number, scale: number?, tint: Color3?, props: Props?): ImageLabel
	local entry = Atlas[name]
	assert(entry, "No UI sprite called " .. name)
	local s = scale or 1
	return self:image(parent, name, x, y, entry.w * s, entry.h * s, tint, props)
end

-- Roblox measures TextSize over the whole line, and the pixel font's letters fill only 4/7 of it.
-- 14 therefore draws the font's own 8 px letters, and multiples of 14 keep them crisp.
local LINE_PER_LETTER = 14 / 8
local MAX_TEXT_SIZE = 98 -- Roblox stops at 100
local LETTERS_LOW = 0.09 -- letters sit this share of TextSize below the middle of the line
local LINE_STEP = 11 -- art pixels from one line of a paragraph to the next, at size 1

-- Splits at spaces. Every letter is equally wide, so counting letters is exact.
local function splitLines(text: string, letters: number): { string }
	local lines: { string } = {}
	local line = ""
	for _, word in string.split(text, " ") do
		if #line == 0 then
			line = word
		elseif #line + 1 + #word <= letters then
			line ..= " " .. word
		else
			table.insert(lines, line)
			line = word
		end
	end
	table.insert(lines, line)
	return lines
end

-- `wrap` makes a paragraph: the returned label holds the text and colour, and draws it as one
-- label per line, because Roblox's own line spacing is too wide for this font.
function Kit.text(self: Kit, parent: Instance, text: string, x: number, y: number, w: number, h: number, options: TextOptions?, props: Props?): TextLabel
	local o: TextOptions = options or {}
	local size = o.size or 1
	local textSize = math.min(MAX_TEXT_SIZE, math.round(self:px(Theme.TEXT * size) * LINE_PER_LETTER))
	local label = make("TextLabel", merge({
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = self:at(0, x, 0, y),
		Size = self:size(w, h),
		Font = Theme.FONT,
		Text = text,
		TextSize = textSize,
		TextColor3 = o.color or C.white,
		TextXAlignment = ALIGN[o.align or "left"],
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTransparency = if o.wrap then 1 else 0,
	}, props), nil)
	if o.wrap then
		local letters = math.max(1, math.floor((w + 1) / (Theme.TEXT * size)))
		local step = LINE_STEP * size
		local lines: { TextLabel } = {}
		local function layout()
			local texts = splitLines(label.Text, letters)
			local top = if o.top then 0 else (h - #texts * step) / 2
			for i, line in texts do
				local child = lines[i]
				if not child then
					child = self:text(label, "", 0, 0, w, step, { size = size, align = o.align, outline = o.outline })
					lines[i] = child
				end
				child.Position = self:at(0, 0, 0, top + (i - 1) * step)
				child.Text = line
				child.TextColor3 = label.TextColor3
			end
			for i = #texts + 1, #lines do
				lines[i].Text = ""
			end
		end
		layout()
		label:GetPropertyChangedSignal("Text"):Connect(layout)
		label:GetPropertyChangedSignal("TextColor3"):Connect(layout)
	else
		make("UIPadding", { PaddingBottom = UDim.new(0, math.round(textSize * LETTERS_LOW * 2)) }, label)
		if o.outline then
			make("UIStroke", {
				Color = C.ink,
				Thickness = math.max(1, self:px(size)),
				LineJoinMode = Enum.LineJoinMode.Miter,
			}, label)
		end
		if o.fit then
			-- For numbers: a text that got too long becomes smaller, so it never leaves its box.
			label:GetPropertyChangedSignal("Text"):Connect(function()
				local room = (w + 1) / (Theme.TEXT * size * math.max(1, #label.Text))
				label.TextSize = math.max(1, math.floor(textSize * math.min(1, room)))
			end)
		end
	end
	label.Parent = parent
	return label
end

-- Any tappable sprite, with the shared press feedback.
function Kit.tap(self: Kit, parent: Instance, name: string, x: number, y: number, w: number, h: number, tint: Color3?, onTap: (() -> ())?, props: Props?): ImageButton
	local button = make("ImageButton", merge({
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = self:at(0, x, 0, y),
		Size = self:size(w, h),
	}, props), nil)
	self:setSprite(button, name, tint)
	button.Parent = parent
	if onTap then
		button.Activated:Connect(function()
			SoundPlayer.play("Tap")
			onTap()
		end)
	end
	return button
end

function Kit.button(self: Kit, parent: Instance, x: number, y: number, w: number, h: number, options: ButtonOptions, props: Props?): Button
	local color = options.color or C.main
	local enabled = true
	local root: ImageButton
	root = self:tap(parent, "button", x, y, w, h, color, nil, props)
	root.Activated:Connect(function()
		SoundPlayer.play(if enabled then "Tap" else "Deny")
		if enabled and options.onTap then
			options.onTap()
		end
	end)

	-- Contents sit above the button's thick lower lip and drop with it when pressed.
	local face = self:box(root, 0, 0, w, h - 4)
	local textX = 4
	if options.icon then
		local entry = Atlas[options.icon]
		local size = options.iconSize or entry.h
		self:image(face, options.icon, 5, math.floor((h - 4 - size) / 2 + 0.5), size * entry.w / entry.h, size)
		textX = 5 + size * entry.w / entry.h + 2
	end
	local label = self:text(face, options.text or "", textX, 1, w - textX - 4, h - 5, {
		size = options.textSize,
		align = "center",
		color = options.textColor,
		outline = true,
	})

	local function press(down: boolean)
		self:setSprite(root, if down then "button_down" else "button", if enabled then color else C.grey)
		face.Position = self:at(0, 0, 0, if down then 3 else 0)
	end
	root.MouseButton1Down:Connect(function()
		if enabled then
			press(true)
		end
	end)
	root.MouseButton1Up:Connect(function()
		press(false)
	end)
	root.MouseLeave:Connect(function()
		press(false)
	end)

	return {
		root = root,
		label = label,
		setText = function(text: string)
			label.Text = text
		end,
		setColor = function(newColor: Color3)
			color = newColor
			press(false)
		end,
		setEnabled = function(on: boolean)
			enabled = on
			label.TextColor3 = if on then options.textColor or C.white else C.muted
			press(false)
		end,
	}
end

function Kit.bar(self: Kit, parent: Instance, x: number, y: number, w: number, h: number, color: Color3, withText: boolean?): Bar
	local root = self:image(parent, "bar_back", x, y, w, h)
	local inner = self:box(root, 1, 1, w - 2, h - 2)
	local fill = self:image(inner, "bar_fill", 0, 0, w - 2, h - 2, color)
	local label = if withText then self:text(root, "", 0, 0, w, h + 1, { align = "center", outline = true, fit = true }) else nil
	local current = color
	return {
		root = root,
		label = label,
		set = function(fraction: number, newColor: Color3?)
			local f = if fraction ~= fraction then 0 else math.clamp(fraction, 0, 1) -- 0 / 0 is empty
			fill.Size = UDim2.new(f, 0, 1, 0)
			fill.Visible = f > 0
			if newColor and newColor ~= current then
				current = newColor
				self:setSprite(fill, "bar_fill", newColor)
			end
		end,
	}
end

-- A scrolling grid that reuses its cells. `create` builds an empty cell and returns the function
-- that fills it with an item.
function Kit.grid(self: Kit, parent: Instance, x: number, y: number, w: number, h: number, cellW: number, cellH: number, create: (cell: Frame) -> (item: any) -> (), props: Props?): Grid
	local gap = 3
	local root = make("ScrollingFrame", merge({
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = self:at(0, x, 0, y),
		Size = self:size(w, h),
		CanvasSize = UDim2.new(),
		ScrollBarThickness = self:px(4),
		ScrollBarImageColor3 = C.main,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
	}, props), parent) :: ScrollingFrame
	local sideways = root.ScrollingDirection == Enum.ScrollingDirection.X
	local perLine = if sideways then 1 else math.max(1, math.floor((w - 5 + gap) / (cellW + gap)))
	local cells: { { root: Frame, fill: (any) -> () } } = {}
	return {
		root = root,
		set = function(items: { any })
			for i, item in items do
				local cell = cells[i]
				if not cell then
					local column = if sideways then i - 1 else (i - 1) % perLine
					local row = if sideways then 0 else (i - 1) // perLine
					local frame = self:box(root, column * (cellW + gap), row * (cellH + gap), cellW, cellH)
					cell = { root = frame, fill = create(frame) }
					cells[i] = cell
				end
				cell.root.Visible = true
				cell.fill(item)
			end
			for i = #items + 1, #cells do
				cells[i].root.Visible = false
			end
			local lines = math.ceil(#items / perLine)
			root.CanvasSize = if sideways
				then UDim2.fromOffset(self:px(#items * (cellW + gap) - gap), 0)
				else UDim2.fromOffset(0, self:px(lines * (cellH + gap) - gap))
		end,
	}
end

-- Frame size of a dragon's sprite: 128 for the small ones, 192 for Legendary and up.
function Kit.dragonSize(art: string): number
	local sheet = (SpriteSheets :: any)[art]
	return if sheet then sheet.size else 128
end

-- A dragon picture that can be pointed at another dragon later. "full" fits the whole sprite in
-- the square; "bust" zooms in on the head and chest. Epic and better dragons glow: the picture
-- itself holds the aura (a `hidden` one is only a black shape) and the dragon sits on top of it, so both move and grow together.
-- `tier`: merged dragons are golden, diamond or rainbow (0 or nil is normal).
function Kit.dragon(self: Kit, parent: Instance, x: number, y: number, size: number, mode: string?, props: Props?): (ImageLabel, (art: string, element: string, hidden: boolean?, tier: number?) -> ())
	local holder = make("ImageLabel", merge({
		Name = "Dragon",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = self:at(0, x, 0, y),
		Size = self:size(size, size),
	}, props), parent)
	local image = make("ImageLabel", {
		Name = "Sprite",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	}, holder)
	image.ZIndex = 2
	local pulse: Tween? = nil
	local look: { MergeLook.Layer } = {}
	local lookTier, lookArt = 0, ""
	return holder, function(art: string, element: string, hidden: boolean?, tier: number?)
		local sheet = (SpriteSheets :: any)[art]
		local aura = if sheet then sheet.aura else nil
		if sheet then
			local px = sheet.size
			local offset, rect
			if mode == "bust" then
				rect = math.floor(px * (if px > 128 then 0.52 else 0.56))
				if sheet.bust then
					-- The sheet says where the middle of the head is.
					offset = Vector2.new(math.clamp(math.floor(sheet.bust.X - rect / 2), 0, px - rect), math.clamp(math.floor(sheet.bust.Y - rect / 2), 0, px - rect))
				else
					-- Grown dragons carry their head in the top right corner of the frame.
					offset = if px > 128 then Vector2.new(0.48, 0.02) elseif aura then Vector2.new(0.38, 0.14) else Vector2.new(0.38, 0.3)
					offset = Vector2.new(math.floor(px * offset.X), math.floor(px * offset.Y))
				end
			else
				-- Cub sprites leave the top and sides of their frame empty, so trim that away.
				local trim = if px <= 128 and not aura then math.floor(px / 7) else 0
				offset, rect = Vector2.new(trim // 2, trim), px - trim
			end
			local wanted = if hidden or not MergeLook.has(sheet, tier or 0) then 0 else tier or 0
			if wanted ~= lookTier or art ~= lookArt then
				for _, layer in look do
					layer.image:Destroy()
				end
				lookTier, lookArt = wanted, art
				-- Small cards keep the shine still: a full list would run a tween for each.
				look = if wanted > 0 then MergeLook.layers(holder, sheet, wanted, UDim.new(0, self:px(1)), 1, size >= 88) else {}
			end
			local drawn = { holder, image }
			for _, layer in look do
				table.insert(drawn, layer.image)
			end
			for _, layer in drawn do
				layer.ImageRectOffset = offset
				layer.ImageRectSize = Vector2.new(rect, rect)
				-- Pixelated drops rows of pixels when a picture is drawn smaller than it is.
				layer.ResampleMode = if self:px(size) >= rect then Enum.ResamplerMode.Pixelated else Enum.ResamplerMode.Default
			end
			MergeLook.show(look, offset)
			if wanted > 0 then
				aura = nil -- a merged dragon has an edge in its own colour instead
			end
			image.Image = if wanted > 0 then "" else sheet.image -- the look is drawn in its place
			image.ImageColor3 = if hidden then BLACK else Color3.new(1, 1, 1)
			image.ScaleType = Enum.ScaleType.Stretch
		else
			self:setSprite(image, "dragon_shadow", if hidden then BLACK else Theme.Element[element] or C.muted)
		end
		holder.Image = if hidden then "" else aura or ""
		holder.ImageTransparency = 0.2
		-- The glow breathes where the dragon is shown big; small cards keep it still.
		if aura and size >= 88 and not pulse then
			local tween = TweenService:Create(holder, TweenInfo.new(0.75, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { ImageTransparency = 0.6 })
			pulse = tween
			tween:Play()
			holder.Destroying:Once(function()
				tween:Cancel()
			end)
		end
	end
end

-- Row of 5 stars. Returns the function that sets how many are lit.
function Kit.stars(self: Kit, parent: Instance, x: number, y: number): (number) -> ()
	local images: { ImageLabel } = {}
	for i = 1, 5 do
		images[i] = self:icon(parent, "star", x + (i - 1) * 9, y, 1, C.grey)
	end
	return function(count: number)
		for i, image in images do
			self:setSprite(image, "star", if i <= count then C.gold else C.empty)
		end
	end
end

-- A bouncing arrow and a blinking frame at something the player should tap. Lives inside the
-- target, so it hides and moves with it. `side`: where the arrow stands;
-- "none" leaves only the frame.
function Kit.pointer(self: Kit, target: Instance, w: number, h: number, side: "right" | "top" | "none"): Frame
	local holder = self:box(target, 0, 0, w, h, { Name = "Pointer", ZIndex = 8 })
	local frame = self:image(holder, "select", -2, -2, w + 4, h + 4, C.gold)
	local loop = TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	TweenService:Create(frame, loop, { ImageTransparency = 0.7 }):Play()
	if side == "none" then
		return holder
	end
	local x, y = if side == "top" then w / 2 else w + 18, if side == "top" then -26 else h / 2
	local arrow = self:image(holder, "pointer", 0, 0, 32, 32, nil, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = self:at(0, x, 0, y),
		Rotation = if side == "top" then 90 else 180,
	})
	TweenService:Create(arrow, loop, { Position = if side == "top" then self:at(0, x, 0, y - 7) else self:at(0, x + 7, 0, y) }):Play()
	return holder
end

-- Keeps gamepad focus inside a window.
function Kit.trap(frame: GuiObject)
	frame.SelectionGroup = true
	for _, side in { "SelectionBehaviorUp", "SelectionBehaviorDown", "SelectionBehaviorLeft", "SelectionBehaviorRight" } do
		(frame :: any)[side] = Enum.SelectionBehavior.Stop
	end
end

-- A window opens: it grows a little from its middle, with everything in it. Afterwards nothing of
-- the animation is left, so the pixels are sharp again. Not for a target that moves meanwhile.
local APPEAR_SECONDS = 0.16
Kit.APPEARED = APPEAR_SECONDS + 0.03 -- seconds until it is over
function Kit.appear(_self: Kit, target: GuiObject, from: number?)
	if GuiService.ReducedMotionEnabled then
		return
	end
	local anchor, position, size = target.AnchorPoint, target.Position, target.Size
	local dx, dy = 0.5 - anchor.X, 0.5 - anchor.Y
	target.AnchorPoint = Vector2.new(0.5, 0.5)
	target.Position = position + UDim2.new(size.X.Scale * dx, size.X.Offset * dx, size.Y.Scale * dy, size.Y.Offset * dy)
	local scale = make("UIScale", { Name = "Appear", Scale = from or 0.86 }, target)
	TweenService:Create(scale, TweenInfo.new(APPEAR_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(Kit.APPEARED, function()
		scale:Destroy()
		target.AnchorPoint, target.Position = anchor, position
	end)
end

-- Quick grow-in for popups and new items. The full size is kept here while it runs, so a second
-- pop, or a tween that never finishes, can't leave the target small.
local POP_SECONDS = 0.18
local popping: { [GuiObject]: { size: UDim2, tween: Tween } } = setmetatable({}, { __mode = "k" }) :: any

function Kit.pop(self: Kit, target: GuiObject, from: number?)
	local running = popping[target]
	if running then
		running.tween:Cancel()
	end
	local size = if running then running.size else target.Size
	local f = from or 0.8
	target.Size = UDim2.new(size.X.Scale * f, math.round(size.X.Offset * f), size.Y.Scale * f, math.round(size.Y.Offset * f))
	local tween = TweenService:Create(target, TweenInfo.new(POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = size })
	local pop = { size = size, tween = tween }
	popping[target] = pop
	tween:Play()
	task.delay(POP_SECONDS + 0.1, function()
		if popping[target] == pop then
			popping[target] = nil
			tween:Cancel()
			target.Size = size
		end
	end)
end

return Kit
