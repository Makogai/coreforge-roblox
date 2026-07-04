--!strict
-- ChatTagController: colored [VIP] / [✦N] prefixes in chat, driven by the
-- player attributes NametagService replicates. TextChatService only.

local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local ChatTagController = {}

function ChatTagController:Start()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage)
		local source = message.TextSource
		if not source then
			return nil
		end
		local sender = Players:GetPlayerByUserId(source.UserId)
		if not sender then
			return nil
		end
		local tags = {}
		if sender:GetAttribute("IsVIP") then
			table.insert(tags, "<font color='#FFC83C'>[VIP]</font>")
		end
		local ascensions = sender:GetAttribute("Ascensions")
		if type(ascensions) == "number" and ascensions > 0 then
			table.insert(tags, `<font color='#C864FF'>[✦{ascensions}]</font>`)
		end
		if #tags == 0 then
			return nil
		end
		local properties = Instance.new("TextChatMessageProperties")
		properties.PrefixText = table.concat(tags, " ") .. " " .. message.PrefixText
		return properties
	end
end

return ChatTagController
