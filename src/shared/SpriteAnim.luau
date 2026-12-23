--!strict
-- Drawn frame animation for sprites (moving dragons). Pure maths, shared by the battle
-- view and the tests. The sheet layout is the dragon chat's (docs/production/handoffs/
-- dragons.md, "Animation frames"): one image per dragon, a grid of frames that all keep
-- the still picture's canvas, and in SpriteSheets:
--
--   frames = {
--       idle = { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(2, 0), Vector2.new(3, 0) },
--       walk = { Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 1), Vector2.new(2, 1) },
--   },
--   fps = 8,
--
-- A frame's top-left corner is `offset + cell * size`, and cell (0, 0) is the still
-- picture, so portraits, `bust` and everything that ignores `frames` keep working. The
-- flash image has the same grid. A sheet without `frames` never moves.

local SpriteAnim = {}

SpriteAnim.DEFAULT_FPS = 8

-- Which loop plays now: walking while the squad walks (if the sheet has one), otherwise
-- idle (wing beats for fliers, breathing for the others), otherwise none.
function SpriteAnim.clipFor(sheet: any, walking: boolean): { Vector2 }?
	local frames = sheet and sheet.frames
	if not frames then
		return nil
	end
	if walking and frames.walk and #frames.walk > 0 then
		return frames.walk
	end
	if frames.idle and #frames.idle > 0 then
		return frames.idle
	end
	return nil
end

-- The top-left corner (image pixels) of the frame to show `clock` seconds in, for a
-- dragon whose loop starts `phase` (0 to 1) of the way through, so a squad doesn't move
-- in step. Without a loop it is the still picture.
function SpriteAnim.frameOffset(sheet: any, clip: { Vector2 }?, clock: number, phase: number): Vector2
	local base = (sheet and sheet.offset) or Vector2.zero
	if not clip or #clip == 0 then
		return base
	end
	local fps = (sheet.fps or SpriteAnim.DEFAULT_FPS) :: number
	local index = if #clip == 1 or fps <= 0 then 1 else math.floor(clock * fps + phase * #clip) % #clip + 1
	return base + clip[index] * sheet.size
end

-- A steady, different phase for each dragon (no randomness, so a rebuilt squad keeps it).
function SpriteAnim.phaseOf(id: string, slot: number): number
	local h = slot * 0.37
	for i = 1, #id do
		h += string.byte(id, i) * 0.618
	end
	return h % 1
end

-- Whether every frame lies inside a Roblox image (1024 px on a side).
function SpriteAnim.fits(sheet: any): boolean
	local base = (sheet.offset or Vector2.zero) :: Vector2
	for _, clip in (sheet.frames or {}) :: { [string]: { Vector2 } } do
		for _, cell in clip do
			local corner = base + cell * sheet.size
			if corner.X + sheet.size > 1024 or corner.Y + sheet.size > 1024 then
				return false
			end
		end
	end
	return true
end

return SpriteAnim
