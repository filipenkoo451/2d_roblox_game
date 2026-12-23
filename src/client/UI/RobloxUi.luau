--!strict
-- Roblox's own windows. The chat and the player list lie on top of our screens and take their taps,
-- and Studio screenshots don't show them, so check changes here on a real server.

local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

local RobloxUi = {}

local RETRY = 0.5 -- seconds; SetCore fails until Roblox has registered the name
local TRIES = 60
-- Our layers that need the whole screen. The chat stays away while one of them is there.
local COVERS = { "Window", "StarterPick", "Reveal" }

-- The chat starts closed: the player opens it with Roblox's chat button, which also shows new messages.
local function closeChat()
	for _ = 1, TRIES do
		local done = pcall(function()
			StarterGui:SetCore("ChatActive", false)
		end)
		if done then
			return
		end
		task.wait(RETRY)
	end
end

function RobloxUi.start(gui: Instance)
	-- The list covers the Gems and the squad power. The HUD says how many are online.
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	task.spawn(closeChat)

	local chat = TextChatService:WaitForChild("ChatWindowConfiguration", 10) :: ChatWindowConfiguration?
	local bar = TextChatService:WaitForChild("ChatInputBarConfiguration", 10) :: ChatInputBarConfiguration?
	if not chat or not bar then
		return
	end
	-- Between the menus on the left and on the right, where nothing can be tapped.
	chat.HorizontalAlignment = Enum.HorizontalAlignment.Center
	chat.VerticalAlignment = Enum.VerticalAlignment.Center

	local function update()
		local covered = false
		for _, name in COVERS do
			covered = covered or gui:FindFirstChild(name) ~= nil
		end
		local visible = not covered or bar.IsFocused -- never take the chat from someone who is typing
		chat.Enabled = visible
		bar.Enabled = visible
	end
	gui.ChildAdded:Connect(update)
	gui.ChildRemoved:Connect(update)
	bar:GetPropertyChangedSignal("IsFocused"):Connect(update)
	update()
end

return RobloxUi
