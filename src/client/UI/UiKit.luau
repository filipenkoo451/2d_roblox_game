--!strict
-- Small UI building helpers and the shared colour set, used by the HUD and the battle view.

local UiKit = {}

UiKit.WHITE = Color3.new(1, 1, 1)
UiKit.GOLD = Color3.fromRGB(255, 210, 60)
UiKit.RED = Color3.fromRGB(255, 80, 80)
UiKit.GREEN = Color3.fromRGB(90, 220, 110)
UiKit.ENERGY = Color3.fromRGB(110, 200, 255)
UiKit.PANEL = Color3.fromRGB(25, 25, 40)
UiKit.BAR_BACK = Color3.fromRGB(55, 55, 75)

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
		Font = Enum.Font.FredokaOne,
		TextColor3 = UiKit.WHITE,
		TextStrokeTransparency = 0.4,
	}
	for key, value in props do
		base[key] = value
	end
	return UiKit.make("TextLabel", base, parent)
end

function UiKit.panel(props: { [string]: any }, parent: Instance): Frame
	local base: { [string]: any } = { BackgroundColor3 = UiKit.PANEL, BackgroundTransparency = 0.15, BorderSizePixel = 0 }
	for key, value in props do
		base[key] = value
	end
	local frame = UiKit.make("Frame", base, parent)
	UiKit.corner(frame, 10)
	return frame
end

function UiKit.bar(parent: Instance, position: UDim2, size: UDim2, color: Color3): Frame
	local back = UiKit.make("Frame", { Position = position, Size = size, BackgroundColor3 = UiKit.BAR_BACK, BorderSizePixel = 0 }, parent)
	UiKit.corner(back, 4)
	local fill = UiKit.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BorderSizePixel = 0 }, back)
	UiKit.corner(fill, 4)
	return fill
end

function UiKit.shortNumber(n: number): string
	if n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e3 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(n)
end

return UiKit
