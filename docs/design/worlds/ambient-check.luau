--!strict
-- Checks what moves in the worlds. Run from the repo root: lune run docs/design/worlds/ambient-check

local fs = (require)("@lune/fs")
local luau = (require)("@lune/luau")
local roblox = (require)("@lune/roblox")

-- Ambient uses Roblox types, so it runs with the ones Lune has.
local source = fs.readFile("src/shared/Config/Ambient.luau")
local Ambient = luau.load(source, { environment = { Color3 = roblox.Color3, Vector2 = roblox.Vector2, table = table } })()

local SHEET = roblox.Vector2.new(256, 128)
local keys: { string } = {}
for key in string.gmatch(fs.readFile("src/shared/Config/Worlds.luau"), 'key = "(%w+)"') do
	table.insert(keys, key)
end
assert(#keys == 8, `found {#keys} worlds`)
for key in string.gmatch(fs.readFile("src/shared/Config/Arenas.luau"), 'key = "(%w+)"') do
	table.insert(keys, key)
end
assert(#keys == 11, `found {#keys - 8} arenas, with the secret boss look`)

for name, sprite in Ambient.Sprites do
	for _, corner in sprite.frames do
		assert(corner.X >= 0 and corner.Y >= 0 and corner.X + sprite.size.X <= SHEET.X and corner.Y + sprite.size.Y <= SHEET.Y, `{name} leaves the sheet`)
	end
end

for _, key in keys do
	local world = Ambient.Worlds[key]
	assert(world, `nothing moves in {key}`)
	local motes = 0
	for _, kind in world.motes do
		motes += kind.count
		for _, sprite in kind.sprites do
			assert(Ambient.Sprites[sprite], `{key}: no sprite {sprite}`)
		end
	end
	assert(motes <= Ambient.MAX_MOTES, `{key} has {motes} motes`)
	assert(#world.drifters <= Ambient.MAX_DRIFTERS, `{key} has {#world.drifters} drifters`)
	for _, kind in world.drifters do
		assert(Ambient.Sprites[kind.sprite], `{key}: no sprite {kind.sprite}`)
		assert((kind.scale or 1) % 1 == 0, `{key}: {kind.sprite} has an uneven scale`)
	end
	print(string.format("%-12s %2d motes, %d drifters", key, motes, #world.drifters))
end
-- The winter look adds its snow to what is in the air already.
local Winter = luau.load(fs.readFile("src/shared/Config/Winter.luau"), {
	environment = {
		Color3 = roblox.Color3,
		Vector2 = roblox.Vector2,
		script = { Parent = { WaitForChild = function() end } },
		require = function()
			return Ambient
		end,
	},
})()
local MAX_SNOW = 44
local flakes = Winter.FRONT_FLAKES
for _, kind in Winter.Snow do
	flakes += kind.count
	for _, sprite in kind.sprites do
		assert(Ambient.Sprites[sprite], `Winter: no sprite {sprite}`)
	end
end
assert(flakes <= MAX_SNOW, `{flakes} flakes`)
for _, key in keys do
	local place = Winter.Places[key]
	assert(place or key == "Secret", `no winter picture for {key}`) -- a secret boss darkens the world it is in
	for _, spot in if place then place.lights else {} do
		assert(spot.X >= 0 and spot.X < 960 and spot.Y >= 0 and spot.Y < 270, `{key}: a light hangs outside the picture`)
	end
end
print(`Winter: {flakes} flakes`)
print("Ambient: all checks passed")
