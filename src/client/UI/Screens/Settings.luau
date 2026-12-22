--!strict
-- Settings: how loud the music and the effects are.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local SoundPlayer = require(UI.Parent:WaitForChild("SoundPlayer"))

local C = Theme.Colors
local STEPS = 10
local SAVE_AFTER = 0.8 -- seconds without a change

local function build(ctx: Context.Context, content: Frame)
	local kit = ctx.kit

	-- One write for a row of quick taps. Runs on even if the window closes meanwhile.
	local changes = 0
	local function save()
		changes += 1
		local mine = changes
		task.delay(SAVE_AFTER, function()
			if mine == changes then
				ctx.saveVolumes(SoundPlayer.getVolumes())
			end
		end)
	end

	-- A row of blocks: tap one to set the volume, or step with - and +.
	local function row(y: number, icon: string, title: string, get: () -> number, set: (number) -> ())
		local card = kit:image(content, "card", 0, y, Context.WIDTH, 72)
		kit:image(card, icon, 14, 20, 32, 32)
		kit:text(card, title, 60, 32, 80, 9, { outline = true })
		local value = kit:text(card, "", 516, 32, 44, 9, { align = "right", color = C.gold })
		local blocks: { ImageButton } = {}
		local function level(): number
			return math.round(get() * STEPS)
		end
		local function refresh()
			for i, block in blocks do
				kit:setSprite(block, if i <= level() then "button" else "slot", if i <= level() then C.green else C.purple)
			end
			value.Text = level() * 100 // STEPS .. "%"
		end
		local function change(to: number)
			set(math.clamp(to, 0, STEPS) / STEPS)
			refresh()
			save()
		end
		kit:button(card, 144, 18, 36, 36, {
			text = "-",
			textSize = 2,
			onTap = function()
				change(level() - 1)
			end,
		})
		for i = 1, STEPS do
			blocks[i] = kit:tap(card, "slot", 184 + (i - 1) * 29, 18, 28, 36, nil, function() -- the - and + buttons are the big targets
				change(i)
			end, { Name = "VolumeStep" })
		end
		kit:button(card, 477, 18, 36, 36, {
			text = "+",
			textSize = 2,
			onTap = function()
				change(level() + 1)
			end,
		})
		refresh()
	end

	row(20, "music", "MUSIC", function()
		return (SoundPlayer.getVolumes())
	end, SoundPlayer.setMusicVolume)
	row(100, "speaker", "EFFECTS", function()
		return (select(2, SoundPlayer.getVolumes()))
	end, SoundPlayer.setEffectsVolume)
	return function() end
end

local screen: Context.Screen = { title = "SETTINGS", icon = "cog", build = build }
return screen
