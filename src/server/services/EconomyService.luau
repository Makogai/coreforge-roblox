--!strict
-- EconomyService: refining (selling) Energy into Coins.
--   * Sell All via UI button (validated against nearest sell station distance)
--     or via the Forge station's ProximityPrompt.
--   * Zone sell multipliers + full multiplier stack from BoostService.
--   * AutoSell (game pass) path used by MiningService when backpack is full;
--     it applies the AutoForge efficiency upgrade instead of full value.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ZoneConfig = require(Shared.config.ZoneConfig)
local UpgradeConfig = require(Shared.config.UpgradeConfig)
local FormulaUtil = require(Shared.modules.FormulaUtil)
local BoostUtil = require(Shared.modules.BoostUtil)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)

local EconomyService = {}

local Services: any
local limiter = RateLimiter.new()
local sellResultRemote: RemoteEvent

local SELL_STATION_RANGE = 25 -- studs from a Forge for the UI "Sell All" button

-- Find the sell multiplier of the station the player is standing near.
-- Returns nil if no unlocked station is in range.
local function nearestStationZone(player: Player): string?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return nil
	end
	for zoneId, zoneDef in ZoneConfig.Zones do
		if zoneDef.HasSellStation and profile.UnlockedZones[zoneId] then
			local zoneFolder = Services.WorldService:GetZoneFolder(zoneId)
			local station = zoneFolder and zoneFolder:FindFirstChild("Stations")
				and zoneFolder.Stations:FindFirstChild("SellStation")
			if station then
				local part = station:IsA("BasePart") and station
					or station:FindFirstChildWhichIsA("BasePart")
				if part and (part.Position - root.Position).Magnitude <= SELL_STATION_RANGE then
					return zoneId
				end
			end
		end
	end
	return nil
end

-- Core sell logic. `zoneId` determines the station multiplier.
-- `efficiency` scales the payout (AutoSell pass uses AutoForge upgrade value).
local function performSell(player: Player, zoneId: string, efficiency: number): (number, number)
	local profile = Services.PlayerDataService:Get(player)
	local ctx = Services.BoostService:GetContext(player)
	if not profile or not ctx then
		return 0, 0
	end
	local energy = profile.Energy
	if energy <= 0 then
		return 0, 0
	end
	-- lock hardening: never sell against a zone the player hasn't unlocked
	-- (AutoSell trusts profile.CurrentZone; this closes that trust gap)
	if not profile.UnlockedZones[zoneId] then
		return 0, 0
	end
	local zoneDef = ZoneConfig.Zones[zoneId] or ZoneConfig.Zones[ZoneConfig.DefaultZone]

	local coins = math.floor(energy * zoneDef.SellMultiplier * BoostUtil.CoinMultiplier(ctx) * efficiency)
	coins = math.max(coins, energy > 0 and 1 or 0)

	Services.PlayerDataService:Update(player, function(p)
		p.Energy = 0
	end, { "Energy" })
	Services.PlayerDataService:AddCurrency(player, "Coins", coins)
	Services.PlayerDataService:Update(player, function(p)
		p.Stats.SellCount = (p.Stats.SellCount or 0) + 1
		p.Stats.EnergySold = (p.Stats.EnergySold or 0) + energy
	end, { "Stats" })

	Services.QuestService:ReportProgress(player, "SellCount", 1)
	Services.QuestService:ReportProgress(player, "SellEnergy", energy)
	Services.QuestService:ReportProgress(player, "EarnCoins", coins)
	Services.TutorialService:ReportProgress(player, "SellCount", 1)

	return energy, coins
end

-- Public: manual sell (UI button / prompt)
function EconomyService:SellAll(player: Player)
	if not limiter:Allow(player.UserId, "Sell") then
		return
	end
	local zoneId = nearestStationZone(player)
	if not zoneId then
		Services.NotifyService:Notify(player, "error", "Stand next to a Forge to refine your Energy!")
		return
	end
	local energy, coins = performSell(player, zoneId, 1)
	if energy > 0 then
		sellResultRemote:FireClient(player, energy, coins)
	end
end

-- Public: called by MiningService when backpack is full and AutoSell owned.
-- Sells at the player's CURRENT zone rate scaled by the AutoForge upgrade.
function EconomyService:AutoSell(player: Player)
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end
	local autoForgeDef = UpgradeConfig.AutoForge
	local level = profile.Upgrades.AutoForge or 0
	local efficiency = FormulaUtil.UpgradeValue(
		autoForgeDef.BaseValue, autoForgeDef.PerLevel, level, autoForgeDef.ValueMode)
	local energy, coins = performSell(player, profile.CurrentZone, efficiency)
	if energy > 0 then
		sellResultRemote:FireClient(player, energy, coins)
	end
end

function EconomyService:Init(services)
	Services = services
	sellResultRemote = Remotes.GetEvent("Economy", "SellResult")
end

function EconomyService:Start()
	Remotes.GetEvent("Economy", "SellAll").OnServerEvent:Connect(function(player)
		EconomyService:SellAll(player)
	end)

	-- Forge station ProximityPrompts sell directly
	local ProximityPromptService = game:GetService("ProximityPromptService")
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		local station = prompt.Parent
		while station and station:GetAttribute("StationType") == nil do
			station = station.Parent
		end
		if station and station:GetAttribute("StationType") == "Sell" then
			EconomyService:SellAll(player)
		end
	end)
end

return EconomyService
