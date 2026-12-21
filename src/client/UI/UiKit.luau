--!strict
-- Small UI building helpers and colours for the battle view. Screens use Kit instead.

local Format = require(script.Parent:WaitForChild("Format"))

local UiKit = {}

UiKit.WHITE = Color3.new(1, 1, 1)
UiKit.GOLD = Color3.fromRGB(255, 210, 60)
UiKit.RED = Color3.fromRGB(255, 80, 80)
UiKit.GREEN = Color3.fromRGB(90, 220, 110)
UiKit.ENERGY = Color3.fromRGB(110, 200, 255)

function UiKit.make(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className) :: any
	for key, value in props do
		inst[key] = value
	end
	inst.Parent = parent
	return inst
end

function UiKit.corner(parent: Instance, radius: number?)
	UiKit.make("UICorner", { CornerRadius = UDim.new(0, radius or 8) }, parent)
end

function UiKit.label(props: { [string]: any }, parent: Instance): TextLabel
	local base: { [string]: any } = {
		BackgroundTransparency = 1,
		TextScaled = true,
		Font = Enum.Font.Arcade,
		TextColor3 = UiKit.WHITE,
		TextStrokeTransparency = 0.4,
	}
	for key, value in props do
		base[key] = value
	end
	return UiKit.make("TextLabel", base, parent)
end

function UiKit.shortNumber(n: number): string
	return Format.short(n)
end

return UiKit
