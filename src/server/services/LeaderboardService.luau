--!strict
-- LeaderboardService: OrderedDataStore leaderboards.
--   Coins earned (lifetime) | Energy mined (lifetime) | Ascensions | Rarest companion score
-- Values push periodically + on leave; clients fetch via RemoteFunction (cached).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.config.GameConfig)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)

local LeaderboardService = {}

local Services: any
local limiter = RateLimiter.new()
local storesAvailable = false

local BOARDS: { [string]: { Store: string, Get: (profile: any, services: any) -> number } } = {
	CoinsEarned = { Store = "LB_CoinsEarned_v1", Get = function(p)
		return p.LifetimeCoins
	end },
	EnergyMined = { Store = "LB_EnergyMined_v1", Get = function(p)
		return p.LifetimeEnergy
	end },
	Ascensions = { Store = "LB_Ascensions_v1", Get = function(p)
		return p.AscensionCount
	end },
	RarestCompanion = { Store = "LB_RarestScore_v1", Get = function(p, services)
		return services.CompanionService:GetRarestScore(p)
	end },
}

local orderedStores: { [string]: OrderedDataStore } = {}
local cache: { [string]: { At: number, Entries: any } } = {}

local function pushPlayer(player: Player)
	local profile = Services.PlayerDataService:Get(player)
	if not profile or not storesAvailable then
		return
	end
	for name, board in BOARDS do
		local value = math.floor(board.Get(profile, Services))
		if value > 0 then
			pcall(function()
				orderedStores[name]:SetAsync(tostring(player.UserId), value)
			end)
		end
	end
end

local function fetchBoard(statName: string): any
	local cached = cache[statName]
	if cached and os.time() - cached.At < GameConfig.Social.LeaderboardRefreshInterval then
		return cached.Entries
	end
	local store = orderedStores[statName]
	if not store then
		return {}
	end
	local entries = {}
	pcall(function()
		local pages = store:GetSortedAsync(false, GameConfig.Social.LeaderboardTopN)
		for rank, entry in pages:GetCurrentPage() do
			local userId = tonumber(entry.key)
			local name = "Player"
			if userId then
				local online = Players:GetPlayerByUserId(userId)
				if online then
					name = online.Name
				else
					local ok, fetched = pcall(function()
						return Players:GetNameFromUserIdAsync(userId)
					end)
					if ok then
						name = fetched
					end
				end
			end
			table.insert(entries, { Rank = rank, UserId = userId, Name = name, Value = entry.value })
		end
	end)
	cache[statName] = { At = os.time(), Entries = entries }
	return entries
end

function LeaderboardService:Init(services)
	Services = services
	local ok = pcall(function()
		for name, board in BOARDS do
			orderedStores[name] = DataStoreService:GetOrderedDataStore(board.Store)
		end
	end)
	storesAvailable = ok
end

function LeaderboardService:Start()
	if not GameConfig.Flags.LeaderboardsEnabled then
		return
	end

	Remotes.GetFunction("UI", "GetLeaderboard").OnServerInvoke = function(player, statName)
		if type(statName) ~= "string" or not BOARDS[statName] then
			return {}
		end
		if not limiter:Allow(player.UserId, "Generic") then
			return {}
		end
		return fetchBoard(statName)
	end

	Players.PlayerRemoving:Connect(pushPlayer)

	task.spawn(function()
		while true do
			task.wait(GameConfig.Social.LeaderboardRefreshInterval * 3)
			for _, player in Players:GetPlayers() do
				pushPlayer(player)
				task.wait(1) -- spread out DataStore writes
			end
		end
	end)
end

return LeaderboardService
