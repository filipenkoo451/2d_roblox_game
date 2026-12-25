--!strict
-- Turns the Christmas look of the worlds on while the winter event runs, and off when it ends.
-- Background draws most of it, behind the dragons. Here are only the few flakes that fall between
-- the battle and the menus. They follow the "world effects" switch and Roblox's own reduced
-- motion setting. Numbers: Shared/Config/Winter.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Ambient = require(Config:WaitForChild("Ambient"))
local Winter = require(Config:WaitForChild("Winter"))

local UI = script.Parent
local Background = require(UI.Parent:WaitForChild("Background"))
local App = require(UI:WaitForChild("App"))
local Kit = require(UI:WaitForChild("Kit"))
local Store = require(UI:WaitForChild("Store"))

local WHITE = Color3.fromRGB(240, 248, 255)

local Snow = {}

function Snow.start(store: Store.Store)
	local gui: ScreenGui? = nil

	local function fall(flake: ImageLabel, near: boolean, from: number)
		if not flake.Parent then
			return
		end
		local x = math.random() * 1.1 - 0.05
		local seconds = (if near then 7 else 11) * (0.85 + math.random() * 0.3) * (1.05 - from)
		flake.Position = UDim2.fromScale(x, from)
		TweenService:Create(flake, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Position = UDim2.fromScale(x - 0.04 - math.random() * 0.06, 1.02) }):Play()
		task.delay(seconds, fall, flake, near, -0.03)
	end

	local function update()
		local winter = (store.state.season or nil) ~= nil
		Background.setWinter(winter)
		local on = winter and Background.getAmbient() and not GuiService.ReducedMotionEnabled
		if on and not gui then
			local screen = Kit.make("ScreenGui", {
				Name = "Snow",
				DisplayOrder = 5, -- the battle is 0, the menus are 10
				IgnoreGuiInset = true,
				ScreenInsets = Enum.ScreenInsets.None,
				ResetOnSpawn = false,
			}, Players.LocalPlayer:WaitForChild("PlayerGui")) :: ScreenGui
			gui = screen
			local k = App.pixelScale(screen.AbsoluteSize)
			for i = 1, Winter.FRONT_FLAKES do
				local near = i % 3 == 0
				local sprite = Ambient.Sprites[if near then "SnowClump" elseif i % 3 == 1 then "SnowDot" else "Flake"]
				local scale = math.max(1, math.round((if near then 2 else 1) * k))
				local flake = Kit.make("ImageLabel", {
					Name = "Flake",
					BackgroundTransparency = 1,
					Image = Ambient.SHEET,
					ImageRectOffset = sprite.frames[1],
					ImageRectSize = sprite.size,
					ImageColor3 = WHITE,
					ImageTransparency = if near then 0.15 else 0.3,
					ResampleMode = Enum.ResamplerMode.Pixelated,
					Size = UDim2.fromOffset(sprite.size.X * scale, sprite.size.Y * scale),
				}, screen) :: ImageLabel
				fall(flake, near, math.random())
			end
		elseif not on and gui then
			gui:Destroy()
			gui = nil
		end
	end

	while true do
		update()
		task.wait(1) -- the switch and the season change rarely
	end
end

return Snow
