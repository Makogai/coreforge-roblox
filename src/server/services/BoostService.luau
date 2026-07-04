--!strict
-- BoostService: single authoritative source for every multiplier.
-- Other services NEVER compute multipliers themselves -- they ask BoostService
-- for a context (or a final number) so stacking rules live in exactly one
-- place (shared/modules/BoostUtil).

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BoostUtil = require(Shared.modules.BoostUtil)
local MonetizationConfig = require(Shared.config.MonetizationConfig)
local BalanceConfig = require(Shared.config.BalanceConfig)

local BoostService = {}

local Services: any

function BoostService:Init(services)
	Services = services
end

-- Build the multiplier context for a player. Returns nil if data not loaded.
function BoostService:GetContext(player: Player): BoostUtil.MultiplierContext?
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return nil
	end
	return {
		Upgrades = profile.Upgrades,
		AscensionUpgrades = profile.AscensionUpgrades,
		Companions = profile.Companions,
		EquippedCompanions = profile.EquippedCompanions,
		Pickaxes = profile.Pickaxes or {},
		EquippedPickaxe = profile.EquippedPickaxe,
		Boosts = profile.Boosts,
		Passes = Services.MonetizationService:GetOwnedPasses(player),
		HasCoreClub = Services.MonetizationService:HasCoreClub(player),
		FriendsInServer = Services.SocialService:GetFriendsInServer(player),
		Now = os.time(),
	}
end

-- Grant/extend a timed boost. Stacking = duration extension, capped.
function BoostService:GrantBoost(player: Player, boostId: string): boolean
	local def = MonetizationConfig.Boosts[boostId]
	if not def then
		warn(`[BoostService] Unknown boost: {boostId}`)
		return false
	end
	Services.PlayerDataService:Update(player, function(profile)
		local now = os.time()
		local current = math.max(profile.Boosts[boostId] or 0, now)
		local newExpiry = math.min(current + def.Duration, now + BalanceConfig.Boosts.MaxStackedDuration)
		profile.Boosts[boostId] = newExpiry
	end, { "Boosts" })
	return true
end

function BoostService:Start()
	-- Periodically clear expired boosts so profiles stay tidy and clients see
	-- timers disappear.
	task.spawn(function()
		while true do
			task.wait(30)
			local now = os.time()
			for _, player in game:GetService("Players"):GetPlayers() do
				local profile = Services.PlayerDataService:Get(player)
				if profile then
					local removed = false
					for boostId, expiry in profile.Boosts do
						if expiry <= now then
							removed = true
							break
						end
					end
					if removed then
						Services.PlayerDataService:Update(player, function(p)
							for boostId, expiry in p.Boosts do
								if expiry <= now then
									p.Boosts[boostId] = nil
								end
							end
						end, { "Boosts" })
					end
				end
			end
		end
	end)
end

return BoostService
