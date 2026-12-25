--!strict
-- Colours, sizes and names used by every screen. Change the look here, not in the screens.

local UiTheme = {}

-- The color of all windows: "GreenBlue", "NightBlue" or "Purple". This one word changes the whole UI.
UiTheme.LOOK = "NightBlue"

-- Item pictures in 64 px frames, one column per rarity. While one is empty, the simpler icons
-- in the atlas are used.
UiTheme.EGG_SHEET = "rbxassetid://83992359272955" -- assets/sprites/eggs/eggs.png; rows: whole, cracked, hatching
UiTheme.GEAR_SHEET = "rbxassetid://131369654572723" -- assets/sprites/gear/gear.png; rows: GearSheetRows
UiTheme.GearSheetRows = { "Claws", "Helm", "Armor", "Wings", "Tail", "Saddle", "Charm" }

UiTheme.FONT = Enum.Font.Arcade
-- The Claw Cane of the winter event: assets/ui/claw_cane.png, 48 px.
UiTheme.CANE_IMAGE = "rbxassetid://138093570299187"

-- The winter event's own windows: assets/ui/winter.png. While it is empty they look like the others.
UiTheme.WINTER_IMAGE = "rbxassetid://101588093573959"

UiTheme.TEXT = 8 -- the font is drawn on an 8 px grid, so sizes are multiples of this

-- Smallest canvas the screens are designed for, in art pixels. A 667 x 375 phone is scale 1.
UiTheme.MIN_CANVAS = Vector2.new(640, 338)

UiTheme.Colors = {
	white = Color3.fromRGB(255, 255, 255),
	gold = Color3.fromRGB(255, 200, 48),
	gem = Color3.fromRGB(82, 219, 255),
	good = Color3.fromRGB(94, 255, 116),
	bad = Color3.fromRGB(255, 72, 82),
	hp = Color3.fromRGB(68, 247, 82),
	hpLow = Color3.fromRGB(255, 38, 50),
	energy = Color3.fromRGB(44, 169, 255),
	xp = Color3.fromRGB(147, 82, 255),
	blue = Color3.fromRGB(44, 137, 255),
	green = Color3.fromRGB(47, 215, 89),
	orange = Color3.fromRGB(255, 135, 22),
	red = Color3.fromRGB(255, 41, 56),
	pink = Color3.fromRGB(255, 48, 166),
	teal = Color3.fromRGB(24, 206, 187),
	amber = Color3.fromRGB(255, 177, 12),
	-- These five belong to the look; UiTheme.setLook replaces them.
	ink = Color3.new(), -- outlines and the shade behind windows
	main = Color3.new(), -- tabs and plain buttons
	muted = Color3.new(), -- quiet text
	grey = Color3.new(), -- buttons that can't be used
	empty = Color3.new(), -- locked slots and missing stars
}

type Look = { atlas: string, ink: Color3, main: Color3, muted: Color3, grey: Color3, empty: Color3 }
-- `atlas` is the uploaded assets/ui/ui_atlas_<look>.png. The frames in it have the same colors, from
-- LOOKS in assets/ui/build_atlas.py. While it is empty the UI draws plain boxes instead.
UiTheme.Looks = {
	GreenBlue = {
		atlas = "rbxassetid://121613065382424",
		ink = Color3.fromRGB(6, 20, 28),
		main = Color3.fromRGB(18, 142, 150),
		muted = Color3.fromRGB(152, 206, 204),
		grey = Color3.fromRGB(92, 126, 130),
		empty = Color3.fromRGB(48, 88, 94),
	},
	NightBlue = {
		atlas = "rbxassetid://124249162943536",
		ink = Color3.fromRGB(8, 14, 34),
		main = Color3.fromRGB(48, 104, 230),
		muted = Color3.fromRGB(158, 182, 226),
		grey = Color3.fromRGB(98, 114, 150),
		empty = Color3.fromRGB(54, 74, 112),
	},
	Purple = {
		atlas = "rbxassetid://118723683275284",
		ink = Color3.fromRGB(18, 11, 36),
		main = Color3.fromRGB(130, 72, 255),
		muted = Color3.fromRGB(178, 164, 220),
		grey = Color3.fromRGB(116, 106, 150),
		empty = Color3.fromRGB(74, 62, 108),
	},
} :: { [string]: Look }

UiTheme.ATLAS_IMAGE = ""
function UiTheme.setLook(name: string)
	local look = UiTheme.Looks[name]
	assert(look, "UiTheme has no look called " .. name)
	local colors = UiTheme.Colors
	colors.ink, colors.main, colors.muted, colors.grey, colors.empty = look.ink, look.main, look.muted, look.grey, look.empty
	UiTheme.ATLAS_IMAGE = look.atlas
end
UiTheme.setLook(UiTheme.LOOK)

-- The same colors on the winter event's red windows.
UiTheme.Winter = table.clone(UiTheme.Colors)
UiTheme.Winter.main = Color3.fromRGB(214, 36, 58)
UiTheme.Winter.muted = Color3.fromRGB(250, 206, 212)

-- How much of the world shines through the frames (0 is solid). Text and icons always stay solid.
-- `card` is higher because it lies on top of a panel, which already hides most of the world.
UiTheme.SeeThrough = { panel = 0.14, card = 0.3, plate = 0.1 } :: { [string]: number }
-- Some pictures look off-center although their frame is centered. Art pixels to move them on a menu tile.
UiTheme.IconNudge = {
	dragon = Vector2.new(-0.5, 0), -- the snout pulls it to the right
} :: { [string]: Vector2 }

UiTheme.WINDOW_SHADE = 0.55 -- the dark layer behind an open window; 1 is none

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

-- The level a squad needs to beat the secret boss of each world about four times out of five.
-- Measured with docs/design/monetization/player-sim; measure again when secret bosses change.
UiTheme.SecretBossLevel = { 26, 73, 116, 160, 200, 246, 292, 341 }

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
