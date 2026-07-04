--!strict
-- DailyRewardService: 7-day login streak track + VIP daily chest.
-- Server-authoritative timestamps (UTC day math via TimeUtil). The client
-- only sends a claim intent; eligibility is fully validated here.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local DailyRewardConfig = require(Shared.config.DailyRewardConfig)
local MonetizationConfig = require(Shared.config.MonetizationConfig)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)
local TimeUtil = require(Shared.modules.TimeUtil)

local DailyRewardService = {}

local Services: any
local limiter = RateLimiter.new()

-- Returns (canClaim, nextStreakDay). Streak continues on the NEXT UTC day,
-- resets to 1 if a day was skipped, and never allows two claims per day.
function DailyRewardService:GetClaimState(profile: any): (boolean, number)
	local now = TimeUtil.Now()
	local last = profile.DailyRewards.LastClaimUnix
	if last > 0 and TimeUtil.IsSameUTCDay(last, now) then
		local currentDay = ((profile.DailyRewards.Streak - 1) % #DailyRewardConfig.Track) + 1
		return false, currentDay
	end
	local nextStreak
	if last > 0 and TimeUtil.IsNextUTCDay(last, now) then
		nextStreak = profile.DailyRewards.Streak + 1
	else
		nextStreak = 1
	end
	local day = ((nextStreak - 1) % #DailyRewardConfig.Track) + 1
	return true, day
end

function DailyRewardService:Claim(player: Player)
	if not limiter:Allow(player.UserId, "QuestClaim") then
		return
	end
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end
	local canClaim, day = self:GetClaimState(profile)
	if not canClaim then
		Services.NotifyService:Notify(player, "error", "Come back tomorrow for your next reward!")
		return
	end
	local reward = DailyRewardConfig.Track[day]

	Services.PlayerDataService:Update(player, function(p)
		local now = TimeUtil.Now()
		if p.DailyRewards.LastClaimUnix > 0 and TimeUtil.IsNextUTCDay(p.DailyRewards.LastClaimUnix, now) then
			p.DailyRewards.Streak += 1
		else
			p.DailyRewards.Streak = 1
		end
		p.DailyRewards.LastClaimUnix = now
	end, { "DailyRewards" })

	Services.QuestService:GrantReward(player, reward)
	Services.NotifyService:Notify(player, "reward", `Day {day} reward claimed: {reward.Label}!`)
end

-- VIP daily chest (game pass perk)
function DailyRewardService:ClaimVIPChest(player: Player)
	if not limiter:Allow(player.UserId, "QuestClaim") then
		return
	end
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end
	if not Services.MonetizationService:GetOwnedPasses(player).VIP then
		Services.NotifyService:Notify(player, "error", "VIP chest requires the VIP pass!")
		return
	end
	local now = TimeUtil.Now()
	if profile.VIPChestLastClaimUnix > 0 and TimeUtil.IsSameUTCDay(profile.VIPChestLastClaimUnix, now) then
		Services.NotifyService:Notify(player, "error", "VIP chest already claimed today!")
		return
	end
	Services.PlayerDataService:Update(player, function(p)
		p.VIPChestLastClaimUnix = now
	end, { "VIPChestLastClaimUnix" })
	Services.QuestService:GrantReward(player, MonetizationConfig.VIPDailyChest)
	Services.NotifyService:Notify(player, "reward", "VIP daily chest claimed!")
end

function DailyRewardService:Init(services)
	Services = services
end

function DailyRewardService:Start()
	Remotes.GetEvent("Quests", "ClaimDaily").OnServerEvent:Connect(function(player)
		DailyRewardService:Claim(player)
	end)
	Remotes.GetEvent("Quests", "ClaimVIPChest").OnServerEvent:Connect(function(player)
		DailyRewardService:ClaimVIPChest(player)
	end)
end

return DailyRewardService
