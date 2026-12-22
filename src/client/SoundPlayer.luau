--!strict
-- Plays the music and sound effects from Config/Sounds. Owned by Maps.
--
--   SoundPlayer.play("Tap")                 one effect, by its name in Sounds.Effects
--   SoundPlayer.ultimate("Fire")            the ultimate sound of an element
--   SoundPlayer.hatch("Legendary", 1.65)    a hatch whose reveal comes 1.65 s from now
--   SoundPlayer.fight(world, bossTier, bossRush)   the right music for a wave
--   SoundPlayer.setMusicVolume(0.5), SoundPlayer.setEffectsVolume(0.5)   0 to 1
--
-- Safe to call as often as things happen: repeats that come too fast are dropped, and
-- asking for the music that already plays changes nothing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Sounds = require(Config:WaitForChild("Sounds"))
local Worlds = require(Config:WaitForChild("Worlds"))

local VOICES = 5 -- copies of one file that may ring at once (a jingle uses four)

local SoundPlayer = {}

-- Everything runs player -> bus -> speakers. Flat: a 2D game has no positions to hear.
local folder = Instance.new("Folder")
folder.Name = "GameSound"

local function wire(from: Instance, to: Instance)
	local cable = Instance.new("Wire")
	cable.SourceInstance = from
	cable.TargetInstance = to
	cable.Parent = from
end

local output = Instance.new("AudioDeviceOutput")
output.Player = Players.LocalPlayer
output.Parent = folder

local function bus(name: string, volume: number, to: Instance): AudioFader
	local fader = Instance.new("AudioFader")
	fader.Name = name
	fader.Volume = volume
	fader.Parent = folder
	wire(fader, to)
	return fader
end

-- Squared, because ears hear half the number as far more than half as loud.
local musicVolume, effectsVolume = Sounds.DEFAULT_MUSIC_VOLUME, Sounds.DEFAULT_EFFECTS_VOLUME
local musicBus = bus("Music", musicVolume ^ 2, output)
local duckBus = bus("Duck", 1, musicBus)
local effectsBus = bus("Effects", effectsVolume ^ 2, output)
folder.Parent = SoundService

local function newPlayer(take: Sounds.Take, to: Instance): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Name = tostring(take.id)
	player.Asset = "rbxassetid://" .. take.id
	player.Parent = folder
	wire(player, to)
	return player
end

-- Settings -------------------------------------------------------------------------

function SoundPlayer.setMusicVolume(volume: number)
	musicVolume = math.clamp(volume, 0, 1)
	musicBus.Volume = musicVolume ^ 2
end

function SoundPlayer.setEffectsVolume(volume: number)
	effectsVolume = math.clamp(volume, 0, 1)
	effectsBus.Volume = effectsVolume ^ 2
end

function SoundPlayer.getVolumes(): (number, number)
	return musicVolume, effectsVolume
end

-- Music ----------------------------------------------------------------------------

type Track = { player: AudioPlayer, take: Sounds.Take, resumeAt: number }

local tracks: { [string]: Track } = {}
local currentMusic: string? = nil

local function fade(player: AudioPlayer, volume: number)
	TweenService:Create(player, TweenInfo.new(Sounds.CROSSFADE, Enum.EasingStyle.Linear), { Volume = volume }):Play()
end

-- Crossfades to a track in Sounds.Music, or to silence with nil. A track picks up where it
-- left off, so the world's song carries on after a boss.
function SoundPlayer.music(name: string?)
	if name and not Sounds.Music[name] then
		warn(`SoundPlayer: no music called {name}`)
		return
	end
	if name == currentMusic then
		return
	end
	local before = currentMusic and tracks[currentMusic]
	currentMusic = name
	if before then
		fade(before.player, 0)
		task.delay(Sounds.CROSSFADE, function()
			if currentMusic and tracks[currentMusic] == before then
				return -- it came back during the fade
			end
			before.resumeAt = before.player.TimePosition
			before.player:Stop()
		end)
	end
	if not name then
		return
	end

	local track = tracks[name]
	if not track then
		local take = Sounds.Music[name]
		local player = newPlayer(take, duckBus)
		player.Volume = 0
		player.Looping = true
		player.PlaybackRegion = NumberRange.new(take.start, take.stop or 60000)
		player.LoopRegion = player.PlaybackRegion
		track = { player = player, take = take, resumeAt = take.start }
		tracks[name] = track
	end
	if not track.player.IsPlaying then
		track.player.TimePosition = track.resumeAt
		track.player:Play()
	end
	fade(track.player, Sounds.volume(track.take, Sounds.MUSIC_LEVEL))
end

-- The music for a wave. Call it on every WaveStart. bossTier is nil for a normal wave.
function SoundPlayer.fight(world: number, bossTier: string?, bossRush: boolean?)
	SoundPlayer.music(Sounds.fightMusic(Worlds.get(world).key, bossTier, bossRush))
end

local duckUntil = 0

local function duck(seconds: number)
	local ends = os.clock() + seconds
	if ends <= duckUntil then
		return
	end
	duckUntil = ends
	TweenService:Create(duckBus, TweenInfo.new(0.15), { Volume = Sounds.DUCK }):Play()
	task.delay(seconds, function()
		if duckUntil == ends then -- nothing asked for longer meanwhile
			TweenService:Create(duckBus, TweenInfo.new(0.8), { Volume = 1 }):Play()
		end
	end)
end

-- Effects --------------------------------------------------------------------------

type Voice = { player: AudioPlayer, startedAt: number }

local voices: { [number]: { Voice } } = {}
local lastTake: { [{ Sounds.Take }]: number } = {}
local lastPlayed: { [Sounds.Effect]: number } = {}

-- A quiet copy of the file, or the one that has been ringing longest.
local function voiceFor(take: Sounds.Take): Voice
	local list: { Voice } = voices[take.id] or {}
	voices[take.id] = list
	local oldest = list[1]
	for _, voice in list do
		if not voice.player.IsPlaying then
			return voice
		end
		if voice.startedAt < oldest.startedAt then
			oldest = voice
		end
	end
	if #list >= VOICES then -- all busy: cut the oldest
		oldest.player:Stop()
		return oldest
	end
	local voice: Voice = { player = newPlayer(take, effectsBus), startedAt = 0 }
	table.insert(list, voice)
	return voice
end

local function pick(takes: { Sounds.Take }): Sounds.Take
	local index = math.random(#takes)
	if #takes > 1 and index == lastTake[takes] then
		index = index % #takes + 1
	end
	lastTake[takes] = index
	return takes[index]
end

local function playLayer(layer: Sounds.Layer, skip: number)
	local take = pick(layer.takes)
	local spread = layer.spread or 0
	local speed = (layer.speed or 1) * (1 + (math.random() * 2 - 1) * spread)
	local voice = voiceFor(take)
	voice.startedAt = os.clock()
	voice.player.Volume = Sounds.volume(take, layer.level)
	voice.player.PlaybackSpeed = speed
	voice.player.TimePosition = take.start + skip * speed
	voice.player:Play()
end

local function start(effect: Sounds.Effect, revealIn: number)
	local now = os.clock()
	if now - (lastPlayed[effect] or -math.huge) < (effect.every or 0) or effectsVolume == 0 then
		return
	end
	lastPlayed[effect] = now
	if effect.duck then
		duck(revealIn + effect.duck)
	end
	for _, layer in effect.layers do
		local wait = revealIn + (layer.at or 0)
		if wait > 0 then
			task.delay(wait, playLayer, layer, 0)
		else
			playLayer(layer, -wait) -- no time left for the whole rise: join it part way
		end
	end
end

local warned: { [string]: boolean } = {}

local function find(group: { [string]: Sounds.Effect }, name: string): Sounds.Effect?
	local effect = group[name]
	if not effect and not warned[name] then
		warned[name] = true
		warn(`SoundPlayer: no sound called {name}`)
	end
	return effect
end

function SoundPlayer.play(name: string)
	local effect = find(Sounds.Effects, name)
	if effect then
		start(effect, 0)
	end
end

function SoundPlayer.ultimate(element: string)
	SoundPlayer.play("Ultimate" .. element)
end

-- Grows with the rarity. revealIn: seconds until the dragon or pet appears, so the build-up
-- peaks right then. Call it when the egg starts to shake.
function SoundPlayer.hatch(rarity: string, revealIn: number?)
	local effect = find(Sounds.Hatch, rarity)
	if effect then
		start(effect, math.max(0, revealIn or 0))
	end
end

-- Loads every effect a few at a time, so the first hit or tap isn't late. Music loads when used.
function SoundPlayer.preload()
	for _, group in { Sounds.Effects, Sounds.Hatch } do
		for _, effect in group do
			for _, layer in effect.layers do
				for _, take in layer.takes do
					if not voices[take.id] then
						voices[take.id] = { { player = newPlayer(take, effectsBus), startedAt = 0 } }
						task.wait(0.05)
					end
				end
			end
		end
	end
end

-- For testing in Studio: loads every id and returns the ones that don't load. Yields.
function SoundPlayer.findBroken(timeout: number?): { number }
	local waiting: { [number]: AudioPlayer } = {}
	for _, id in Sounds.allIds() do
		local player = Instance.new("AudioPlayer")
		player.Asset = "rbxassetid://" .. id
		player.Parent = folder
		waiting[id] = player
	end
	local ends = os.clock() + (timeout or 30)
	while next(waiting) and os.clock() < ends do
		task.wait(0.2)
		for id, player in table.clone(waiting) do
			if player.IsReady and player.TimeLength > 0 then
				player:Destroy()
				waiting[id] = nil
			end
		end
	end
	local broken: { number } = {}
	for id, player in waiting do
		player:Destroy()
		table.insert(broken, id)
	end
	return broken
end

task.spawn(SoundPlayer.preload)

return SoundPlayer
