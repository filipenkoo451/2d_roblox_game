--!strict
-- Colours, sizes and names used by every screen. Change the look here, not in the screens.

local UiTheme = {}

-- Uploaded assets/ui/ui_atlas.png. While this is empty the UI draws plain boxes instead.
UiTheme.ATLAS_IMAGE = "rbxassetid://117765800187882"

-- Item pictures in 64 px frames, one column per rarity. While one is empty, the simpler icons
-- in the atlas are used.
UiTheme.EGG_SHEET = "rbxassetid://83992359272955" -- assets/sprites/eggs/eggs.png; rows: whole, cracked, hatching
UiTheme.GEAR_SHEET = "rbxassetid://131369654572723" -- assets/sprites/gear/gear.png; rows: GearSheetRows
UiTheme.GearSheetRows = { "Claws", "Helm", "Armor", "Wings", "Tail", "Saddle", "Charm" }

UiTheme.FONT = Enum.Font.Arcade
UiTheme.TEXT = 8 -- the font is drawn on an 8 px grid, so sizes are multiples of this

-- Smallest canvas the screens are designed for, in art pixels. A 667 x 375 phone is scale 1.
UiTheme.MIN_CANVAS = Vector2.new(640, 338)

UiTheme.Colors = {
	ink = Color3.fromRGB(18, 11, 36),
	white = Color3.fromRGB(255, 255, 255),
	muted = Color3.fromRGB(178, 164, 220),
	gold = Color3.fromRGB(255, 210, 84),
	gem = Color3.fromRGB(112, 226, 255),
	good = Color3.fromRGB(112, 232, 128),
	bad = Color3.fromRGB(255, 104, 112),
	hp = Color3.fromRGB(86, 214, 96),
	hpLow = Color3.fromRGB(240, 70, 80),
	energy = Color3.fromRGB(80, 184, 255),
	xp = Color3.fromRGB(166, 112, 255),
	purple = Color3.fromRGB(134, 92, 226),
	blue = Color3.fromRGB(74, 146, 236),
	green = Color3.fromRGB(66, 186, 96),
	orange = Color3.fromRGB(240, 146, 58),
	red = Color3.fromRGB(222, 68, 78),
	pink = Color3.fromRGB(226, 74, 160),
	teal = Color3.fromRGB(48, 178, 164),
	amber = Color3.fromRGB(238, 178, 50),
	grey = Color3.fromRGB(116, 106, 150),
}

UiTheme.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }
UiTheme.Rarity = {
	Common = Color3.fromRGB(184, 184, 200),
	Uncommon = Color3.fromRGB(94, 214, 104),
	Rare = Color3.fromRGB(78, 158, 255),
	Epic = Color3.fromRGB(188, 98, 255),
	Legendary = Color3.fromRGB(255, 194, 52),
	Mythic = Color3.fromRGB(255, 76, 84),
	Secret = Color3.fromRGB(255, 128, 230), -- cycles through the rainbow where it is animated
} :: { [string]: Color3 }

-- Damage ranks of the world boss.
UiTheme.Rank = {
	Bronze = Color3.fromRGB(222, 142, 84),
	Silver = Color3.fromRGB(200, 208, 226),
	Gold = Color3.fromRGB(255, 208, 72),
	Diamond = Color3.fromRGB(120, 226, 255),
	Mythic = Color3.fromRGB(255, 76, 84),
} :: { [string]: Color3 }

UiTheme.Element = {
	Fire = Color3.fromRGB(255, 126, 60),
	Frost = Color3.fromRGB(130, 214, 255),
	Nature = Color3.fromRGB(116, 210, 92),
	Storm = Color3.fromRGB(255, 226, 84),
	Light = Color3.fromRGB(255, 240, 176),
	Shadow = Color3.fromRGB(164, 112, 232),
} :: { [string]: Color3 }

-- Icon (atlas name) of each gear slot, in unlock order.
UiTheme.GearSlots = {
	{ id = "Saddle", icon = "saddle" },
	{ id = "Armor", icon = "armor" },
	{ id = "Helm", icon = "crown" },
	{ id = "Claws", icon = "claws" },
	{ id = "Tail", icon = "tail" },
	{ id = "Wings", icon = "wings" },
	{ id = "Charm", icon = "charm" },
}

return UiTheme
