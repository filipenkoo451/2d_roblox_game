--!strict
-- The squad formation in the battle view (Shared/SquadLayout, BUG-049): for the four
-- biggest dragons of every world, at phone and PC size, every head stays clear, tanks
-- stand in front, and the squad stays between the menu column and the ground effects.

local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal = Suite.test, Suite.equal

local RARITY = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Secret = 7 }
local SCREENS = { { 667, 375, "phone" }, { 1280, 720, "PC" }, { 1920, 1080, "big PC" } }

return function()
	test("the four biggest dragons of every world keep their heads clear, on phones and PCs", function()
		local world = Player.server()
		local Layout = world.module("ReplicatedStorage", "Shared", "SquadLayout")
		local Dragons = world.module("ReplicatedStorage", "Shared", "Config", "Dragons")
		local Sheets = world.module("ReplicatedStorage", "Shared", "SpriteSheets")
		local byWorld: { [number]: { string } } = {}
		for id, def in Dragons.List do
			if Sheets[id] then
				local w = math.max(1, (def :: any).world or 1)
				byWorld[w] = byWorld[w] or {}
				table.insert(byWorld[w], id)
			end
		end
		local checked = 0
		for w, ids in byWorld do
			table.sort(ids, function(a, b)
				local ra, rb = RARITY[Dragons.List[a].rarity], RARITY[Dragons.List[b].rarity]
				if ra ~= rb then
					return ra > rb
				end
				if Sheets[a].size ~= Sheets[b].size then
					return Sheets[a].size > Sheets[b].size
				end
				return a < b
			end)
			local squad = { ids[1], ids[2], ids[3], ids[4] }
			for _, screen in SCREENS do
				local W, H, name = screen[1], screen[2], screen[3]
				local function sizeAt(i: number, squeeze: number): (number, number)
					local frame = Sheets[squad[i]].size * Layout.imageScale(H, 1.25, squeeze) -- Elders
					return frame * Layout.BODY_WIDTH / W, frame / H
				end
				local spots, squeeze = Layout.layout(W, H, squad, sizeAt)
				local where = `world {w} on a {name} ({table.concat(squad, ", ")})`
				assert(squeeze >= Layout.MIN_SQUEEZE, `drawn at {squeeze}x, {where}`)
				local left = if H < Layout.PHONE_HEIGHT then Layout.PHONE_LEFT_LIMIT else Layout.LEFT_LIMIT
				local tallest = 0
				for _, spot in spots do
					tallest = math.max(tallest, spot.height)
				end
				for i, spot in spots do
					assert(spot.x + spot.width / 2 <= Layout.FRONT_RIGHT + 1e-6, `{squad[i]} reaches into the ground effects, {where}`)
					assert(spot.x - spot.width / 2 >= left - 1e-6, `{squad[i]} is under the menus, {where}`)
					-- A tank never stands behind a damage dealer or a healer.
					for j, other in spots do
						if spot.post < other.post then
							assert(spot.x > other.x, `{squad[i]} should stand in front of {squad[j]}, {where}`)
						end
					end
					-- A small dragon in a big squad shows a good part of its body: at most 30%
					-- of its body box lies under dragons drawn over it.
					if spot.height < tallest * 0.8 then
						local hidden, total = 0, 0
						for gx = -2, 2 do
							for gy = 0, 4 do
								local px = spot.x + gx / 5 * spot.width
								local py = spot.y - (gy + 0.5) / 5 * spot.height * 0.85
								total += 1
								for _, other in spots do
									if other.z > spot.z and math.abs(px - other.x) < other.width / 2
										and py > other.y - other.height * 0.85 and py < other.y then
										hidden += 1
										break
									end
								end
							end
						end
						assert(hidden / total <= 0.3, `{squad[i]} is {math.floor(hidden / total * 100)}% hidden, {where}`)
					end
					-- A dragon on the ground never stands with its feet above a ground dragon
					-- it is drawn over (it would look as if it hovered in front of it).
					if not spot.flies then
						for j, other in spots do
							if other.z < spot.z and not other.flies and math.abs(spot.x - other.x) < (spot.width + other.width) / 2 then
								assert(spot.y >= other.y - 1e-6, `{squad[i]}'s feet are above {squad[j]}'s, though it is drawn in front, {where}`)
							end
						end
					end
					-- No dragon drawn over this one covers its head.
					local bx, by = Layout.bust(squad[i])
					if bx and by then
						local frameW = spot.height * H / W
						local headX = spot.x + (bx - 0.5) * frameW
						local headY = spot.y - spot.height * (1 - by)
						for j, other in spots do
							if other.z > spot.z then
								local covers = headX > other.x - other.width / 2 and headX < other.x + other.width / 2
									and headY > other.y - other.height * 0.85 and headY < other.y
								assert(not covers, `{squad[j]} covers {squad[i]}'s head, {where}`)
							end
						end
						checked += 1
					end
				end
			end
		end
		assert(checked >= 60, `only {checked} heads were checked`)
	end)

	test("a small squad of starters stays at full size", function()
		local world = Player.server()
		local Layout = world.module("ReplicatedStorage", "Shared", "SquadLayout")
		local Sheets = world.module("ReplicatedStorage", "Shared", "SpriteSheets")
		local squad = { "Ember", "Frostnip", "Sproutwing" }
		for _, screen in SCREENS do
			local W, H = screen[1], screen[2]
			local _, squeeze = Layout.layout(W, H, squad, function(i: number, s: number): (number, number)
				local frame = Sheets[squad[i]].size * Layout.imageScale(H, 1, s)
				return frame * Layout.BODY_WIDTH / W, frame / H
			end)
			equal(squeeze, 1, `squeeze on {W}x{H}`)
		end
	end)
end
