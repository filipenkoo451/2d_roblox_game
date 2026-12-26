--!strict
-- The pop-up that says the winter event is on: what it is, the dragons it brings and how long it
-- lasts. App shows it once per visit until the player took the event's first free gift.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Dragons = require(Config:WaitForChild("Dragons"))
local Season = require(Config:WaitForChild("Season"))
local Theme = require(Config:WaitForChild("UiTheme"))
local Format = require(script.Parent:WaitForChild("Format"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Types = require(script.Parent:WaitForChild("Types"))
local Winter = require(script.Parent:WaitForChild("Winter"))
local SoundPlayer = require(script.Parent.Parent:WaitForChild("SoundPlayer"))

local C = Theme.Colors
local W, H = 464, 226 -- a size Winter.dress has a frame for

local EventNews = {}

function EventNews.show(plainKit: Kit.Kit, gui: ScreenGui, season: Types.Season, now: number, onLook: () -> ()): GuiObject
	local info = Season.List[season.id]
	local kit = Winter.kit(plainKit.k) or plainKit
	local layer = Kit.make("TextButton", {
		Name = "EventNews",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.ink,
		BackgroundTransparency = Theme.WINDOW_SHADE,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		ZIndex = 10,
	}, gui) :: TextButton
	local frame = kit:image(layer, "panel", 0, 0, W, H, nil, { AnchorPoint = Vector2.new(0.5, 0.5), Position = kit:at(0.5, 0, 0.5, 8), Active = true })
	Kit.trap(frame)
	Winter.dress(kit, frame, W, H)
	kit:text(frame, string.upper(info.eventName) .. " IS HERE!", 14, 11, 380, 16, { size = 2, color = C.gold, outline = true })
	local close = kit:button(frame, W - 40, 6, 34, 22, {
		color = C.red,
		onTap = function()
			layer:Destroy()
		end,
	}, { Name = "Close" })
	kit:icon(close.root, "close", 13, 5)

	-- The dragons of the event shop.
	local x = 14
	for _, item in info.shop do
		local def = if item.reward.dragon then (Dragons.List :: any)[item.reward.dragon] else nil
		if def and x < 230 then
			local slot = kit:image(frame, "slot", x, 38, 104, 122, Theme.Rarity[def.rarity])
			local _, draw = kit:dragon(slot, 4, 4, 96, "full")
			draw(item.reward.dragon :: string, def.element)
			kit:text(slot, string.upper(def.displayName), 2, 102, 100, 9, { align = "center", outline = true, fit = true })
			x += 110
		end
	end

	local card = kit:image(frame, "card", x + 2, 38, W - x - 16, 122)
	local inner = W - x - 32
	kit:text(card, "PLAY TO EARN CLAW CANES, AND TRADE THEM FOR WINTER DRAGONS!", 8, 9, inner, 46, { wrap = true, top = true })
	local gift = Season.reward(info, "free", 1).canes
	if gift then
		kit:image(card, "cane", 6, 60, 24, 24)
		kit:text(card, `{gift} CLAW CANES ARE FREE FOR YOU!`, 34, 61, inner - 26, 24, { wrap = true, top = true, color = C.gold, outline = true })
	end
	kit:text(card, "ENDS IN " .. Format.time(season.endsAt - now), 8, 100, inner, 9, { color = C.white, outline = true })

	local look = kit:button(frame, (W - 220) / 2, H - 56, 220, 40, {
		text = "TAKE A LOOK",
		color = C.green,
		onTap = function()
			layer:Destroy()
			onLook()
		end,
	}, { Name = "Look" })
	SoundPlayer.play("Buy")
	kit:appear(frame)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = look.root
	end
	return layer
end

return EventNews
