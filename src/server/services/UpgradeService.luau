--!strict
-- UpgradeService: purchase validation for coin AND shard upgrades.
-- Cost formula lives in FormulaUtil; definitions in UpgradeConfig.
-- Side effects (walk speed) applied here on purchase and on spawn.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local UpgradeConfig = require(Shared.config.UpgradeConfig)
local FormulaUtil = require(Shared.modules.FormulaUtil)
local BoostUtil = require(Shared.modules.BoostUtil)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)

local UpgradeService = {}

local Services: any
local limiter = RateLimiter.new()
local purchaseResultRemote: RemoteEvent

local function applyWalkSpeed(player: Player)
	local ctx = Services.BoostService:GetContext(player)
	if not ctx then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = BoostUtil.WalkSpeed(ctx)
	end
end

function UpgradeService:Purchase(player: Player, upgradeId: any)
	if type(upgradeId) ~= "string" then
		return
	end
	if not limiter:Allow(player.UserId, "PurchaseUpgrade") then
		return
	end
	local def = UpgradeConfig[upgradeId]
	if not def then
		purchaseResultRemote:FireClient(player, upgradeId, false, "Unknown upgrade")
		return
	end
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end

	local levels = def.ResetsOnAscension and profile.Upgrades or profile.AscensionUpgrades
	local currentLevel = levels[upgradeId] or 0
	if currentLevel >= def.MaxLevel then
		purchaseResultRemote:FireClient(player, upgradeId, false, "Max level reached")
		return
	end

	local cost = FormulaUtil.UpgradeCost(def.BaseCost, def.Growth, currentLevel)
	local balance = profile[def.Currency] or 0
	if balance < cost then
		purchaseResultRemote:FireClient(player, upgradeId, false, "Not enough " .. def.Currency)
		return
	end

	local newLevel = currentLevel + 1
	local levelsKey = def.ResetsOnAscension and "Upgrades" or "AscensionUpgrades"
	Services.PlayerDataService:Update(player, function(p)
		p[def.Currency] -= cost
		local target = def.ResetsOnAscension and p.Upgrades or p.AscensionUpgrades
		target[upgradeId] = newLevel
	end, { def.Currency, levelsKey })

	purchaseResultRemote:FireClient(player, upgradeId, true, newLevel)
	Services.QuestService:ReportProgress(player, "BuyUpgrade", 1)
	Services.TutorialService:ReportProgress(player, "BuyUpgrade", 1)

	if upgradeId == "WalkSpeed" then
		applyWalkSpeed(player)
	end
end

function UpgradeService:Init(services)
	Services = services
	purchaseResultRemote = Remotes.GetEvent("Upgrades", "PurchaseResult")
end

function UpgradeService:Start()
	Remotes.GetEvent("Upgrades", "Purchase").OnServerEvent:Connect(function(player, upgradeId)
		UpgradeService:Purchase(player, upgradeId)
	end)

	-- Re-apply movement upgrades whenever a character spawns
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			task.wait(0.5) -- let humanoid settle
			applyWalkSpeed(player)
		end)
	end)
	Services.PlayerDataService.ProfileLoaded:Connect(function(player)
		if player.Character then
			applyWalkSpeed(player)
		end
	end)
end

return UpgradeService
