--!strict
-- Where the four squad dragons stand in the battle view (BUG-049, Filip's notes of
-- 2026-12-22). Pure maths, so the battle view and the tests use the same rules:
--
-- * Posts by role: tanks in front (right, nearest the enemies), damage dealers behind
--   them, healers at the back. Squad order breaks ties.
-- * Each post further left stands a little nearer, and dragons that fly (SpriteSheets `flies`) hover
--   above their row.
-- * Every dragon faces right. The dragon further left is drawn on top, and its right edge
--   stays a head's width short of its right-hand neighbour's head (SpriteSheets `bust`),
--   so no head is ever covered. Without a bust point, it reaches at most to the middle.
-- * The front dragon's right edge stays left of FRONT_RIGHT (ground effects start there),
--   the last one right of the menu column. Spare room spreads them out; if they don't
--   fit, all four are drawn a quarter step smaller together (never below MIN_SQUEEZE),
--   so rarer ones stay bigger.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dragons = require(Shared:WaitForChild("Config"):WaitForChild("Dragons"))
local SpriteSheets = require(Shared:WaitForChild("SpriteSheets")) :: any

local SquadLayout = {}

SquadLayout.GROUND_Y = 0.70
SquadLayout.FRONT_RIGHT = 0.46
SquadLayout.LEFT_LIMIT = 0.08
SquadLayout.PHONE_HEIGHT = 500 -- screens shorter than this (in points) count as phones
SquadLayout.PHONE_LEFT_LIMIT = 0.06
SquadLayout.BODY_WIDTH = 0.78 -- a dragon's body is about this share of its frame wide
SquadLayout.IMAGE_HEIGHT = 0.21 -- a 128 px frame is this share of the screen height
SquadLayout.POST = { Guardian = 1, Striker = 2, Breath = 2, Mystic = 3 } :: { [string]: number }
SquadLayout.GROUND_BACK = 0.71 -- feet of the front post (right); the others stand nearer
SquadLayout.DEPTH_STEP = 0.02 -- each post further left stands this much nearer (lower)
SquadLayout.FLY_LIFT = 0.12 -- how far above its row a flying dragon hovers
SquadLayout.FLY_BACK_EXTRA = 0.1 -- fliers in the back row hover this much higher still
SquadLayout.FLY_TOP = 0.17 -- a flier's top never goes above this (the wave plate)
SquadLayout.REACH_GROUND = 0.5 -- without a bust point: reach at most to the neighbour's middle
SquadLayout.REACH_FLY = 0.25 -- (when only one of the two flies)
SquadLayout.SPREAD = 0.85 -- with spare room, neighbours spread out until they barely touch
SquadLayout.HEAD_MARGIN = 0.12 -- clear room kept around a head, as a share of its frame
-- Never drawn smaller than this: big rare dragons must still look impressive. If a squad
-- doesn't fit even then, the gaps close up evenly (wings and tails overlap; the stagger
-- in height keeps the heads apart).
SquadLayout.MIN_SQUEEZE = 0.75
-- A dragon shorter than this share of the squad's tallest counts as small: it is drawn in
-- front of the big ones, so a good part of it always shows.
SquadLayout.SMALL_SHARE = 0.8

-- Whether a dragon flies (SpriteSheets `flies`, set by the dragon chat per dragon).
function SquadLayout.flies(id: string): boolean
	local sheet = SpriteSheets[id]
	return sheet ~= nil and sheet.flies == true
end

-- Where a dragon's head is in its frame, as shares (0 = left or top edge), or nil.
function SquadLayout.bust(id: string): (number?, number?)
	local sheet = SpriteSheets[id]
	if sheet and sheet.bust and sheet.size then
		return sheet.bust.X / sheet.size, sheet.bust.Y / sheet.size
	end
	return nil, nil
end

-- The scale a 128 px frame is drawn at. Pixel art is only crisp at whole-number scales
-- (at 0.75x every fourth pixel row drops out, and stretching makes lines uneven), so on
-- PCs `squeeze` (1 = none) only ever lowers a whole-number scale to a smaller whole
-- number. Phones are the exception: their screens have 2 to 4 real pixels per unit, so a
-- quarter step there still lands on 1.5 or more real pixels per art pixel.
function SquadLayout.imageScale(screenHeight: number, factor: number, squeeze: number?): number
	local k = math.max(1, math.floor(screenHeight * SquadLayout.IMAGE_HEIGHT * factor / 128 + 0.5))
	if squeeze and squeeze < 1 then
		if screenHeight < SquadLayout.PHONE_HEIGHT then
			k = math.max(0.25, math.floor(k * squeeze * 4 + 0.5) / 4)
		else
			k = math.max(1, math.ceil(k * squeeze - 1e-9))
		end
	end
	return k
end

export type Spot = {
	x: number, -- centre, as a share of the screen width
	y: number, -- feet, as a share of the screen height
	ground: number, -- where its shadow lies (= y unless it flies)
	width: number, -- the body's width (screen width share)
	height: number, -- the frame's height (screen height share)
	flies: boolean,
	z: number, -- draw order: higher is on top (further left; small dragons above big ones)
	small: boolean, -- clearly smaller than the biggest in the squad
	post: number, -- 1 = front
}

-- `ids` in squad order; `sizeAt(i, squeeze)` gives member i's body width and frame height
-- as screen shares at that squeeze. Returns one Spot per member and the squeeze used.
function SquadLayout.layout(screenX: number, screenY: number, ids: { string }, sizeAt: (number, number) -> (number, number)): ({ Spot }, number)
	local count = #ids
	local spots: { Spot } = {}
	if count == 0 or screenX <= 0 or screenY <= 0 then
		return spots, 1
	end
	local function postOf(i: number): number
		local def = Dragons.List[ids[i]]
		return if def then SquadLayout.POST[def.role] or 2 else 2
	end
	local order = {}
	for i = 1, count do
		order[i] = i
	end
	table.sort(order, function(a, b)
		if postOf(a) ~= postOf(b) then
			return postOf(a) < postOf(b)
		end
		return a < b
	end)
	local flying = {}
	for i, id in ids do
		flying[i] = SquadLayout.flies(id)
	end
	local leftLimit = if screenY < SquadLayout.PHONE_HEIGHT then SquadLayout.PHONE_LEFT_LIMIT else SquadLayout.LEFT_LIMIT
	local widths, heights, xs, ys, grounds, small, depth = {}, {}, {}, {}, {}, {}, {}
	local squeeze = 1
	for _ = 1, 10 do
		for i = 1, count do
			widths[i], heights[i] = sizeAt(i, squeeze)
		end
		-- Small dragons in a squad of big ones are drawn in front, so they stay in view.
		local tallest = 0
		for i = 1, count do
			tallest = math.max(tallest, heights[i])
		end
		for i = 1, count do
			small[i] = heights[i] < tallest * SquadLayout.SMALL_SHARE
		end
		for n, i in order do
			-- Each post further left stands a little nearer (lower on screen), so the dragon
			-- drawn on top is always the nearer one: no dragon in front stands higher up.
			grounds[i] = SquadLayout.GROUND_BACK + SquadLayout.DEPTH_STEP * (n - 1)
			if small[i] and not flying[i] then
				-- Drawn in front of the big ones, so it stands nearest of all (Emberling in
				-- front of Goldenroot would otherwise look as if it hovered).
				grounds[i] = SquadLayout.GROUND_BACK + SquadLayout.DEPTH_STEP * (count - 1)
			end
			local lift = SquadLayout.FLY_LIFT + (if (n - 1) % 2 == 1 then SquadLayout.FLY_BACK_EXTRA else 0)
			ys[i] = if flying[i] then math.max(grounds[i] - lift, SquadLayout.FLY_TOP + heights[i]) else grounds[i]
		end
		local first = order[1]
		-- Draw order: small dragons in front of big ones; otherwise further left (which also
		-- stands nearer) is drawn on top.
		for n, i in order do
			depth[i] = (if small[i] then 1000 else 0) + n
		end
		-- How far apart (centre to centre) `right` must stand from `me`, further left, so
		-- the one drawn on top stays clear of the other's real head (if that head is low
		-- enough to reach). 0 when it doesn't matter.
		local function headRoom(right: number, me: number): number
			local over, under = me, right
			if depth[right] > depth[me] then
				over, under = right, me
			end
			local bustX, bustY = SquadLayout.bust(ids[under])
			if not (bustX and bustY) then
				return 0
			end
			local headY = ys[under] - heights[under] * (1 - bustY)
			local overTop = ys[over] - heights[over] * 0.85
			if headY <= overTop - heights[under] * SquadLayout.HEAD_MARGIN then
				return 0
			end
			local frame = heights[under] * screenY / screenX -- the frame's width on screen
			return if under == right
				then widths[me] / 2 - (bustX - 0.5) * frame + frame * SquadLayout.HEAD_MARGIN
				else widths[right] / 2 + (bustX - 0.5) * frame + frame * SquadLayout.HEAD_MARGIN
		end
		local least, most = {}, {}
		local reachSoFar = { [1] = 0 } -- distance from the front dragon, at the least gaps
		for n = 2, count do
			local right, me = order[n - 1], order[n]
			local reach = if flying[right] ~= flying[me] then SquadLayout.REACH_FLY else SquadLayout.REACH_GROUND
			least[n] = math.max(widths[me] / 2 - widths[right] * (0.5 - reach), widths[right] * 0.15, headRoom(right, me))
			-- Not only the neighbour: a big dragon two places along can reach a head too,
			-- when a small one stands between them.
			for k = 1, n - 2 do
				local need = headRoom(order[k], me)
				if need > 0 then
					least[n] = math.max(least[n], need - (reachSoFar[n - 1] - reachSoFar[k]))
				end
			end
			reachSoFar[n] = reachSoFar[n - 1] + least[n]
			most[n] = math.max(least[n], (widths[right] + widths[me]) / 2 * SquadLayout.SPREAD)
		end
		-- How far each dragon may be from the front one before its left edge is under the
		-- menus, and how far the gaps put it (the tightest and the most spread out).
		local front = SquadLayout.FRONT_RIGHT - widths[first] / 2
		local fits, spread, fitIn = true, 1, 1
		local dLeast, dMost = 0, 0
		for n = 2, count do
			dLeast += least[n]
			dMost += most[n]
			local cap = front - leftLimit - widths[order[n]] / 2
			if dLeast > cap then
				fits = false
				fitIn = math.min(fitIn, math.max(0, cap) / dLeast)
			elseif dMost > dLeast then
				spread = math.min(spread, (cap - dLeast) / (dMost - dLeast))
			end
		end
		if fits or squeeze <= SquadLayout.MIN_SQUEEZE then
			spread = if fits then math.clamp(spread, 0, 1) else 0
			xs[first] = front
			for n = 2, count do
				xs[order[n]] = xs[order[n - 1]] - (least[n] + (most[n] - least[n]) * spread) * (if fits then 1 else fitIn)
			end
			break
		end
		squeeze -= 0.25
	end
	local byDepth = table.clone(order)
	table.sort(byDepth, function(a, b)
		return depth[a] < depth[b]
	end)
	local zOf = {}
	for rank, i in byDepth do
		zOf[i] = 10 + rank
	end
	for n, i in order do
		spots[i] = {
			x = xs[i],
			y = ys[i],
			ground = grounds[i],
			width = widths[i],
			height = heights[i],
			flies = flying[i],
			z = zOf[i],
			small = small[i],
			post = postOf(i),
		}
	end
	return spots, squeeze
end

return SquadLayout
