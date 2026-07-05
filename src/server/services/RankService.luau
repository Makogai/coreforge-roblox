--!strict
-- RankService: derives the player's rank tier from lifetime stats +
-- achievements (RankConfig ladder) and replicates it as the "RankTier"
-- player attribute. Persists NOTHING for the earned rank -- it's always
-- recomputed, so config rebalances apply retroactively.
--
-- Players may EQUIP any title they've already earned (profile.EquippedTitle);
-- the chosen title is replicated as "EquippedTitleTier" and drives the overhead
-- tag + chat display, while "RankTier" stays the true earned tier for gameplay.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RankConfig = require(Shared.config.RankConfig)
local Remotes = require(Shared.modules.Remotes)

local RankService = {}
local Services: any

local function refreshRank(player: Player)
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end
	local earned = RankConfig.EvaluateTier(RankConfig.StatsFrom(profile))
	if player:GetAttribute("RankTier") ~= earned then
		player:SetAttribute("RankTier", earned)
	end

	-- displayed title = equipped title if it's been earned, else the earned tier
	local displayTier = earned
	local equipped = profile.EquippedTitle
	if type(equipped) == "string" and equipped ~= "" then
		local t = RankConfig.TierOfId(equipped)
		if t and t <= earned then
			displayTier = t
		end
	end
	if player:GetAttribute("EquippedTitleTier") ~= displayTier then
		player:SetAttribute("EquippedTitleTier", displayTier)
	end
end

local function setTitle(player: Player, rankId: any)
	if type(rankId) ~= "string" then
		return
	end
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end
	local earnedAttr = player:GetAttribute("RankTier")
	local earned = if type(earnedAttr) == "number" then earnedAttr else 1
	if rankId ~= "" then -- "" = auto (highest earned)
		local t = RankConfig.TierOfId(rankId)
		if not t or t > earned then
			Services.NotifyService:Notify(player, "error", "You haven't earned that title yet.")
			return
		end
	end
	Services.PlayerDataService:Update(player, function(p)
		p.EquippedTitle = rankId
	end, { "EquippedTitle" })
	refreshRank(player)
end

function RankService:Init(services)
	Services = services
end

function RankService:Start()
	Remotes.GetEvent("Ranks", "SetTitle").OnServerEvent:Connect(setTitle)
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
