--!strict
-- VIP chat tag: messages from players with the VIP pass get a gold [VIP] in front of
-- their name. Monetization sets the player attribute Pass_VIP; this only reads it.

local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local TAG = "<font color='#FFD24A'>[VIP]</font> "

TextChatService.OnIncomingMessage = function(message: TextChatMessage)
	local props = Instance.new("TextChatMessageProperties")
	local source = message.TextSource
	if source then
		local speaker = Players:GetPlayerByUserId(source.UserId)
		if speaker and speaker:GetAttribute("Pass_VIP") == true then
			props.PrefixText = TAG .. message.PrefixText
		end
	end
	return props
end