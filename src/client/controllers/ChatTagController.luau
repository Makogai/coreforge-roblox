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
	-- cast: the bundled API types type this callback's return as nil, but the
	-- engine reads a returned TextChatMessageProperties. Cast avoids the false error.
	(TextChatService :: any).OnIncomingMessage = function(message: TextChatMessage): TextChatMessageProperties?
		local source = message.TextSource
		if not source then
			return nil
		end
		local sender = Players:GetPlayerByUserId(source.UserId)
		if not sender then
			return nil
		end
		local tags = {}
		-- display the EQUIPPED title (falls back to earned rank)
		local tier = (sender:GetAttribute("EquippedTitleTier") or sender:GetAttribute("RankTier")) :: number?
		local isVip = sender:GetAttribute("IsVIP") == true

		-- rank title (skip the base tier -- everyone has it, pure noise)
		if type(tier) == "number" and tier >= 2 then
			local rank = RankConfig.Ranks[tier]
			if rank then
				table.insert(tags, `<font color='{hexOf(rank.Color)}'>[{rank.Title}]</font>`)
			end
		end
		if isVip then
			table.insert(tags, "<font color='#FFC83C'>[VIP]</font>")
		end
		local ascensions = sender:GetAttribute("Ascensions")
		if type(ascensions) == "number" and ascensions > 0 then
			-- ⭐ (real emoji) renders; the old ✦ (U+2726) showed as tofu
			table.insert(tags, `<font color='#FFC846'>[⭐{ascensions}]</font>`)
		end

		-- color the NAME itself by rank (VIP = gold), matching the overhead tag.
		-- (Chat rich text can't do a gradient, so VIP is solid gold here.)
		local nameColor = RankConfig.NameColor(tier, isVip)
		local coloredName = `<font color='{hexOf(nameColor)}'>{message.PrefixText}</font>`

		local properties = Instance.new("TextChatMessageProperties")
		if #tags > 0 then
			properties.PrefixText = table.concat(tags, " ") .. " " .. coloredName
		else
			properties.PrefixText = coloredName
		end
		return properties
	end
end

return ChatTagController
