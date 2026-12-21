--!strict
-- Pieces shared by several screens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local Format = require(script.Parent:WaitForChild("Format"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Types = require(script.Parent:WaitForChild("Types"))

local C = Theme.Colors
local Parts = {}

function Parts.rank(rarity: string): number
	return table.find(Theme.RarityOrder, rarity) or 0
end

-- Sorted copy, best rarity first, then highest level.
function Parts.byRarity<T>(items: { T }): { T }
	local sorted = table.clone(items)
	table.sort(sorted, function(a: any, b: any)
		local ra, rb = Parts.rank(a.rarity), Parts.rank(b.rarity)
		if ra ~= rb then
			return ra > rb
		end
		if (a.level or 0) ~= (b.level or 0) then
			return (a.level or 0) > (b.level or 0)
		end
		return a.uid < b.uid
	end)
	return sorted
end

-- Table of every rarity and its exact chance. Paid random items must show this.
function Parts.odds(kit: Kit.Kit, parent: Instance, x: number, y: number, w: number, rowH: number, odds: Types.Odds)
	for i, entry in odds do
		local row = kit:box(parent, x, y + (i - 1) * rowH, w, rowH)
		if i % 2 == 1 then
			row.BackgroundColor3 = C.white
			row.BackgroundTransparency = 0.94
		end
		kit:text(row, string.upper(entry.rarity), 4, 0, w - 60, rowH, { color = Theme.Rarity[entry.rarity] })
		kit:text(row, Format.chance(entry.chance), w - 64, 0, 60, rowH, { align = "right" })
	end
end

-- Currency amount with its icon, centred on a button face. Plain words ("MAX") get no icon.
function Parts.price(kit: Kit.Kit, button: Kit.Button, icon: string, w: number, y: number, iconSize: number?): (amount: string) -> ()
	local size = iconSize or 14
	local image = kit:image(button.root, icon, 0, y, size, size)
	local label = kit:text(button.root, "", 0, y + (size - 9) / 2 + 1, w, 9, { outline = true })
	return function(amount)
		image.Visible = string.find(amount, "%d") ~= nil
		local iconRoom = if image.Visible then size + 3 else 0
		local left = math.floor((w - iconRoom - #amount * Theme.TEXT) / 2)
		image.Position = kit:at(0, left, 0, y)
		label.Position = kit:at(0, left + iconRoom, 0, y + (size - 9) / 2 + 1)
		label.Text = amount
	end
end

-- "A RARE", "AN EPIC".
function Parts.a(rarity: string): string
	local word = string.upper(rarity)
	return (if string.find("AEIOU", string.sub(word, 1, 1), 1, true) then "AN " else "A ") .. word
end

function Parts.empty(kit: Kit.Kit, parent: Instance, text: string, x: number, y: number, w: number, h: number): TextLabel
	return kit:text(parent, text, x, y, w, h, { align = "center", color = C.muted, wrap = true })
end

return Parts
