--!strict
-- SocialService: friend-in-server boost tracking + public profile views.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.config.GameConfig)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)

local SocialService = {}

local Services: any
local limiter = RateLimiter.new()
local friendCounts: { [number]: number } = {}

local function recountFriends()
	local playerList = Players:GetPlayers()
	for _, player in playerList do
		local count = 0
		for _, other in playerList do
			if other ~= player then
				local ok, isFriend = pcall(function()
					return player:IsFriendsWith(other.UserId)
				end)
				if ok and isFriend then
					count += 1
				end
			end
		end
		friendCounts[player.UserId] = count
	end
end

function SocialService:GetFriendsInServer(player: Player): number
	return friendCounts[player.UserId] or 0
end

-- Public profile view another player can request (safe subset only).
local function getProfileView(requester: Player, targetUserId: any): any?
	if type(targetUserId) ~= "number" or not limiter:Allow(requester.UserId, "Generic") then
		return nil
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target then
		return nil
	end
	local profile = Services.PlayerDataService:Get(target)
	if not profile then
		return nil
	end
	local equipped = {}
	for _, uid in profile.EquippedCompanions do
		local record = profile.Companions[uid]
		if record then
			table.insert(equipped, { Id = record.Id, Shiny = record.Shiny })
		end
	end
	return {
		UserId = target.UserId,
		Name = target.Name,
		AscensionCount = profile.AscensionCount,
		LifetimeCoins = profile.LifetimeCoins,
		LifetimeEnergy = profile.LifetimeEnergy,
		CurrentZone = profile.CurrentZone,
		EquippedCompanions = equipped,
		CompanionCount = (function()
			local n = 0
			for _ in profile.Companions do
				n += 1
			end
			return n
		end)(),
	}
end

function SocialService:Init(services)
	Services = services
end

function SocialService:Start()
	if GameConfig.Flags.FriendBoostEnabled then
		Players.PlayerAdded:Connect(function()
			task.spawn(recountFriends)
		end)
		Players.PlayerRemoving:Connect(function(player)
			friendCounts[player.UserId] = nil
			task.defer(recountFriends)
		end)
		task.spawn(recountFriends)
	end

	Remotes.GetFunction("UI", "GetProfileView").OnServerInvoke = getProfileView
end

return SocialService
