--!strict
-- Drawn frame animation (Shared/SpriteAnim), with a made-up sheet in the dragon chat's
-- layout: a 4 x 2 grid, idle on row 1 and walking on row 2.

local Vector2 = require("@lune/roblox").Vector2
local Player = require("../lib/Player")
local Suite = require("../lib/Suite")
local test, equal = Suite.test, Suite.equal

return function()
	test("dragon frames: idle loops, walking only while walking, stills stay still", function()
		local world = Player.server()
		local Anim = world.module("ReplicatedStorage", "Shared", "SpriteAnim")
		local V = Vector2.new
		local sheet = {
			size = 192,
			frames = {
				idle = { V(0, 0), V(1, 0), V(2, 0), V(3, 0) },
				walk = { V(0, 1), V(1, 1), V(0, 1), V(2, 1) },
			},
			fps = 8,
		}
		local still = { size = 128 }

		-- A sheet without frames never moves, walking or not.
		equal(Anim.clipFor(still, true), nil, "clip of a still dragon")
		equal(Anim.frameOffset(still, nil, 12.3, 0.5), V(0, 0), "a still dragon's frame")

		-- Idle at 8 fps: a new frame every 1/8 s, round and round.
		local idle = Anim.clipFor(sheet, false)
		equal(Anim.frameOffset(sheet, idle, 0, 0), V(0, 0), "idle at 0 s")
		equal(Anim.frameOffset(sheet, idle, 0.13, 0), V(192, 0), "idle after one frame")
		equal(Anim.frameOffset(sheet, idle, 0.38, 0), V(576, 0), "idle after three frames")
		equal(Anim.frameOffset(sheet, idle, 0.5, 0), V(0, 0), "idle after a full loop")

		-- Walking uses row 2 while the squad walks: stand, left, stand, right.
		local walk = Anim.clipFor(sheet, true)
		local steps = {}
		for f = 0, 3 do
			steps[f + 1] = Anim.frameOffset(sheet, walk, f / 8 + 0.01, 0)
		end
		equal(steps[1], V(0, 192), "stand")
		equal(steps[2], V(192, 192), "left step")
		equal(steps[3], V(0, 192), "stand again")
		equal(steps[4], V(384, 192), "right step")

		-- A flier with only an idle row keeps beating its wings while walking.
		local flier = { size = 128, frames = { idle = { V(0, 0), V(1, 0) } } }
		equal(Anim.clipFor(flier, true), flier.frames.idle, "a flier's loop while walking")

		-- An offset (several sprites in one image) moves every frame along with it.
		local packed = { size = 128, offset = V(256, 0), frames = { idle = { V(0, 0), V(1, 0) } } }
		equal(Anim.frameOffset(packed, packed.frames.idle, 0.13, 0), V(384, 0), "frame with an offset")

		-- Different dragons start at different points of the loop.
		local phases = {}
		for slot, id in { "Empyrix", "Pegasyr", "Solmane", "Lumenara" } do
			phases[Anim.phaseOf(id, slot)] = true
		end
		local distinct = 0
		for _ in phases do
			distinct += 1
		end
		equal(distinct, 4, "different start points for four dragons")

		-- A 4 x 2 grid of 192 px frames fits in one image; 6 across doesn't.
		equal(Anim.fits(sheet), true, "a 4 x 2 grid of 192 px frames")
		local wide = { size = 192, frames = { idle = { V(5, 0) } } }
		equal(Anim.fits(wide), false, "6 frames of 192 px in a row")
	end)

	test("every dragon's frames in SpriteSheets fit in one image", function()
		local world = Player.server()
		local Anim = world.module("ReplicatedStorage", "Shared", "SpriteAnim")
		local Sheets = world.module("ReplicatedStorage", "Shared", "SpriteSheets")
		for id, sheet in Sheets do
			if type(sheet) == "table" and sheet.frames then
				assert(Anim.fits(sheet), `{id}'s frames go past the edge of a 1024 px image`)
			end
		end
	end)
end
