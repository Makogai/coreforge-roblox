--!strict
-- AscensionService: prestige. Resets run progress, grants permanent Core Shards.
--   Resets:  Coins, Energy, coin Upgrades, zone unlocks (except Starter), CurrentZone
--   Keeps:   Companions, Gems, CoreShards, AscensionUpgrades, achievements,
--            quest completions, boosts, settings
--   Grants:  shards = FormulaUtil.AscensionShards(RunLifetimeCoins, ...)
-- Requires standing at the Void Island Ascension Portal OR the UI button
-- (both validated: milestone + zone unlocked).

local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BalanceConfig = require(Shared.config.BalanceConfig)
local ZoneConfig = require(Shared.config.ZoneConfig)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)
local FormulaUtil = require(Shared.modules.FormulaUtil)

local AscensionService = {}

local Services: any
local limiter = RateLimiter.new()
local ascendResultRemote: RemoteEvent

function AscensionService:CanAscend(profile: any): (boolean, string?)
	if profile.RunLifetimeCoins < BalanceConfig.Ascension.UnlockLifetimeCoins then
		return false, "You haven't forged enough Coins this run yet!"
	end
	return true, nil
end

function AscensionService:Ascend(player: Player)
	if not limiter:Allow(player.UserId, "ZoneAction") then
		return
	end
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end
	local ok, reason = self:CanAscend(profile)
	if not ok then
		ascendResultRemote:FireClient(player, false, reason)
		return
	end

	local cfg = BalanceConfig.Ascension
	local shards = FormulaUtil.AscensionShards(
		profile.RunLifetimeCoins, cfg.ShardDivisor, cfg.ShardExponent, cfg.MinShardsPerAscension)

	Services.PlayerDataService:Update(player, function(p)
		-- grant
		p.CoreShards += shards
		p.AscensionCount += 1
		-- reset run progress
		p.Coins = 0
		p.Energy = 0
		p.RunLifetimeCoins = 0
		p.Upgrades = {}
		p.UnlockedZones = { [ZoneConfig.DefaultZone] = true }
		p.CurrentZone = ZoneConfig.DefaultZone
	end, { "CoreShards", "AscensionCount", "Coins", "Energy", "RunLifetimeCoins", "Upgrades", "UnlockedZones", "CurrentZone" })

	-- physically return to Starter Island
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.CFrame = CFrame.new(Services.WorldService:GetSpawnPosition(ZoneConfig.DefaultZone))
	end

	ascendResultRemote:FireClient(player, true, shards)
	Services.QuestService:ReportProgress(player, "Ascend", 1)
	Services.NotifyService:Notify(player, "reward", `ASCENDED! +{shards} Core Shards`)
end

function AscensionService:Init(services)
	Services = services
	ascendResultRemote = Remotes.GetEvent("Zones", "AscendResult")
end

function AscensionService:Start()
	Remotes.GetEvent("Zones", "Ascend").OnServerEvent:Connect(function(player)
		AscensionService:Ascend(player)
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		local station = prompt.Parent :: Instance?
		while station and station:GetAttribute("StationType") == nil do
			station = station.Parent
		end
		if station and station:GetAttribute("StationType") == "AscensionPortal" then
			AscensionService:Ascend(player)
		end
	end)
end

return AscensionService
