--!strict
-- The tour for new players: five steps that light up one button each while the rest of the screen
-- is a little darker. App starts it once, right after the starter dragon came out of its egg, and
-- pauses the fight meanwhile. The hints of Guide.luau take over afterwards.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local Kit = require(script.Parent:WaitForChild("Kit"))

local C = Theme.Colors
local SHADE = 0.6 -- 40% dark
local PANEL_W, PANEL_H = 290, 112
local ROOM = 4 -- lit around the button

-- What each step lights up (HudView's `spot`) and says. %s is the starter's name.
local STEPS = {
	{ spot = "Card", title = "MEET %s!", text = "YOUR DRAGON FIGHTS BY ITSELF. WHEN ITS CARD GLOWS, TAP IT FOR A BIG ATTACK!" },
	{ spot = "Dragons", title = "YOUR TEAM", text = "LEVEL UP YOUR DRAGONS WITH GOLD, AND PICK THE FOUR THAT FIGHT." },
	{ spot = "Gear", title = "GEAR", text = "ENEMIES DROP HELMETS, CLAWS AND MORE. PUT THEM ON A DRAGON TO MAKE IT STRONGER." },
	{ spot = "Eggs", title = "EGGS", text = "WIN WAVES TO GET EGGS. PUT ONE IN A NEST, AND A NEW DRAGON HATCHES!" },
	{ spot = "Summon", title = "YOUR FIRST GOAL", text = "BEAT THE BOSS AT WAVE 10. THEN YOU CAN SUMMON RARE DRAGONS HERE!" },
}
-- The last step for who can summon already (the Starter Pack opens the altar).
local ALTAR_OPEN = { spot = "Summon", title = "SUMMON", text = "SPEND GEMS HERE TO SUMMON NEW DRAGONS. YOUR FIRST GOAL: BEAT THE BOSS AT WAVE 10!" }

-- Where something is on screen, in art pixels, and the side the arrow comes from.
export type Spot = { x: number, y: number, w: number, h: number, side: "right" | "top" }
export type Starter = { name: string, art: string, element: string }
export type Tour = {
	root: GuiObject, -- destroying it ends the tour
	redraw: (kit: Kit.Kit, spot: (id: string) -> Spot) -> (), -- the screen changed size
}

local Tour = {}

function Tour.start(firstKit: Kit.Kit, gui: ScreenGui, firstSpot: (id: string) -> Spot, starter: Starter, altarOpen: boolean): Tour
	local kit, spotOf = firstKit, firstSpot
	local at = 1
	-- Swallows every tap that isn't for the tour.
	local root = Kit.make("TextButton", {
		Name = "Tour",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		ZIndex = 10,
	}, gui) :: TextButton

	-- Four dark pieces around the lit button.
	local shades: { Frame } = {}
	for i = 1, 4 do
		shades[i] = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.ink, BackgroundTransparency = SHADE, BorderSizePixel = 0 }, root) :: Frame
	end
	local step: Frame? = nil
	local draw: () -> ()

	local function go()
		at += 1
		if at > #STEPS then
			root:Destroy()
		else
			draw()
		end
	end

	local function light(spot: Spot)
		local x, y, w, h = kit:px(spot.x - ROOM), kit:px(spot.y - ROOM), kit:px(spot.w + ROOM * 2), kit:px(spot.h + ROOM * 2)
		local places = {
			{ UDim2.new(), UDim2.new(1, 0, 0, y) }, -- above
			{ UDim2.fromOffset(0, y + h), UDim2.new(1, 0, 1, -y - h) }, -- below
			{ UDim2.fromOffset(0, y), UDim2.fromOffset(x, h) }, -- left
			{ UDim2.fromOffset(x + w, y), UDim2.new(1, -x - w, 0, h) }, -- right
		}
		for i, place in places do
			shades[i].Position, shades[i].Size = place[1], place[2] -- at once: moving pieces show a gap between them
		end
	end

	function draw()
		if step then
			step:Destroy()
		end
		local last = at == #STEPS
		local info = if last and altarOpen then ALTAR_OPEN else STEPS[at]
		local spot = spotOf(info.spot)
		light(spot)
		local layer = kit:box(root, 0, 0, 0, 0, { Size = UDim2.fromScale(1, 1), ZIndex = 2, Name = "Step" })
		step = layer

		-- Tapping the lit button also goes on; the button itself stays off during the tour.
		local target = kit:box(layer, spot.x, spot.y, spot.w, spot.h)
		kit:pointer(target, spot.w, spot.h, spot.side)
		Kit.make("TextButton", { Name = "Target", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Selectable = false }, target).Activated:Connect(go)

		-- Beside the button or above it, with room for the arrow, and always on the screen.
		local W, H = gui.AbsoluteSize.X / kit.k, gui.AbsoluteSize.Y / kit.k
		local x, y
		if spot.side == "right" then
			x, y = spot.x + spot.w + 44, spot.y + spot.h / 2 - PANEL_H / 2
		else
			x, y = spot.x + spot.w / 2 - PANEL_W / 2, spot.y - PANEL_H - 50
		end
		x, y = math.floor(math.clamp(x, 52, W - PANEL_W - 4)), math.floor(math.clamp(y, 62, H - PANEL_H - 6))
		local panel = kit:image(layer, "panel", x, y, PANEL_W, PANEL_H, nil, { Active = true, Name = "Panel", ImageTransparency = 0 })
		Kit.trap(panel)

		local slot = kit:image(panel, "slot", 10, 10, 58, 58, Theme.Element[starter.element])
		local _, drawDragon = kit:dragon(slot, 5, 5, 48, "bust")
		drawDragon(starter.art, starter.element)
		kit:text(panel, string.format(info.title, string.upper(starter.name)), 76, 12, 150, 9, { color = C.gold, outline = true, fit = true })
		kit:text(panel, `{at} OF {#STEPS}`, PANEL_W - 62, 12, 50, 9, { align = "right", color = C.muted })
		kit:text(panel, info.text, 76, 26, PANEL_W - 86, 44, { wrap = true, top = true })

		if not last then
			kit:button(panel, 10, PANEL_H - 38, 66, 28, {
				text = "SKIP",
				onTap = function()
					root:Destroy()
				end,
			}, { Name = "Skip" })
		end
		for i = 1, #STEPS do
			kit:box(panel, 100 + (i - 1) * 14, PANEL_H - 28, 8, 8, { BackgroundTransparency = 0, BackgroundColor3 = if i == at then C.gold elseif i < at then C.good else C.muted, Name = "Dot" })
		end
		local next = kit:button(panel, PANEL_W - 104, PANEL_H - 38, 94, 28, {
			text = if last then "LET'S GO!" else "NEXT",
			color = C.green,
			onTap = go,
		}, { Name = "Next" })
		kit:appear(panel)
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = next.root
		end
	end
	root.Destroying:Once(function()
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = nil
		end
	end)

	draw()
	return {
		root = root,
		redraw = function(newKit, newSpot)
			kit, spotOf = newKit, newSpot
			draw()
		end,
	}
end

return Tour
