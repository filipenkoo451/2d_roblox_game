--!strict
-- Snow over every world while the winter event runs: plain white pixels between the battle and
-- the menus. It follows the "world effects" switch and Roblox's own reduced motion setting.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local UI = script.Parent
local Background = require(UI.Parent:WaitForChild("Background"))
local App = require(UI:WaitForChild("App"))
local Kit = require(UI:WaitForChild("Kit"))
local Store = require(UI:WaitForChild("Store"))

local FLAKES = 44 -- few enough for old phones
local WHITE = Color3.fromRGB(240, 248, 255)

local Snow = {}

function Snow.start(store: Store.Store)
	local gui: ScreenGui? = nil

	local function fall(flake: Frame, near: boolean, from: number)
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
		local on = (store.state.season or nil) ~= nil and Background.getAmbient() and not GuiService.ReducedMotionEnabled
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
			for i = 1, FLAKES do
				local near = i % 3 == 0
				local size = math.max(1, math.round((if near then 4 else 3) * k))
				local flake = Kit.make("Frame", {
					Name = "Flake",
					BackgroundColor3 = WHITE,
					BackgroundTransparency = if near then 0.1 else 0.35,
					BorderSizePixel = 0,
					Size = UDim2.fromOffset(size, size),
				}, screen) :: Frame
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
