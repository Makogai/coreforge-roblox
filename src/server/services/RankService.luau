--!strict
-- RankService: derives the player's rank tier from lifetime stats +
-- achievements (RankConfig ladder) and replicates it as the "RankTier"
-- player attribute. Persists NOTHING -- rank is always recomputed, so
-- config rebalances apply retroactively.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RankConfig = require(Shared.config.RankConfig)

local RankService = {}
local Services: any

local function refreshRank(player: Player)
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end
	local tier = RankConfig.EvaluateTier(RankConfig.StatsFrom(profile))
	if player:GetAttribute("RankTier") ~= tier then
		player:SetAttribute("RankTier", tier)
	end
end

function RankService:Init(services)
	Services = services
end

function RankService:Start()
	Services.PlayerDataService.ProfileLoaded:Connect(refreshRank)
	task.spawn(function()
		while true do
			task.wait(15)
			for _, player in Players:GetPlayers() do
				if Services.PlayerDataService:IsLoaded(player) then
					refreshRank(player)
				end
			end
		end
	end)
end

return RankService
