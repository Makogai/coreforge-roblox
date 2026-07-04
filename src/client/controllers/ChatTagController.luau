--!strict
-- ChatTagController: colored [RankTitle] / [VIP] / [✦N] prefixes in chat,
-- driven by the player attributes NametagService + RankService replicate.
-- TextChatService only.

local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RankConfig = require(Shared.config.RankConfig)

local ChatTagController = {}

local function hexOf(color: Color3): string
	return string.format("#%02X%02X%02X",
		math.floor(color.R * 255), math.floor(color.G * 255), math.floor(color.B * 255))
end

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

		-- rank title (skip the base tier -- everyone has it, pure noise)
		local tier = sender:GetAttribute("RankTier")
		if type(tier) == "number" and tier >= 2 then
			local rank = RankConfig.Ranks[tier]
			if rank then
				table.insert(tags, `<font color='{hexOf(rank.Color)}'>[{rank.Title}]</font>`)
			end
		end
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
