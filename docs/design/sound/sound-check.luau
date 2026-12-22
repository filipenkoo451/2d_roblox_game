--!strict
-- Checks the sound list. Run from the repo root: lune run docs/design/sound/sound-check

local Sounds = (require)("../../../src/shared/Config/Sounds")

local WORLDS = { "Greenvale", "Frostfang", "Emberforge", "Tidecrown", "CrystalFae", "StormSpires", "Skyhaven", "VoidRift" }
local RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }
local ELEMENTS = { "Fire", "Frost", "Nature", "Storm", "Light", "Shadow" }

for _, world in WORLDS do
	assert(Sounds.Music[world], `no music for {world}`)
	assert(Sounds.fightMusic(world) == world, `{world} plays the wrong music`)
	for _, tier in { "Tutorial", "Elite", "World", "Secret" } do
		assert(Sounds.Music[Sounds.fightMusic(world, tier)], `no music for {tier} bosses`)
	end
end
assert(Sounds.fightMusic("Greenvale", "World", true) == "BossRush", "Boss Rush music")
for _, element in ELEMENTS do
	assert(Sounds.Effects["Ultimate" .. element], `no {element} ultimate`)
end

-- Every layer reaches the level it asks for without clipping.
for groupName, group in { Effects = Sounds.Effects, Hatch = Sounds.Hatch } :: { [string]: any } do
	for name, effect in group do
		assert(#effect.layers > 0, `{name} is empty`)
		for i, layer in effect.layers do
			assert(#layer.takes > 0, `{name} layer {i} has no file`)
			for _, take in layer.takes do
				local volume = Sounds.volume(take, layer.level)
				local missing = layer.level - (take.loudness + 20 * math.log10(volume))
				assert(missing < 1, string.format("%s.%s layer %d: %d is %.1f dB too quiet", groupName, name, i, take.id, missing))
			end
		end
	end
end

-- A rarer hatch is never smaller than the one before it.
local function energy(effect: any): number
	local sum: number = 0
	for _, layer in effect.layers do
		sum += 10 ^ (layer.level / 10)
	end
	return sum
end
local last = 0
for _, rarity in RARITIES do
	local now = energy(Sounds.Hatch[rarity])
	assert(now > last, `{rarity} hatch is not louder than the rarity below it`)
	last = now
	print(string.format("%-10s hatch %.1f dB", rarity, 10 * math.log10(now)))
end

local confirmed = 0
local ids = Sounds.allIds()
for _, id in ids do
	if Sounds.Confirmed[id] then
		confirmed += 1
	end
end
print(`{#ids} files, {confirmed} confirmed in Studio`)
print("Sounds: all checks passed")
