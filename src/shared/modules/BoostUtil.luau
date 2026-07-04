--!strict
-- BoostUtil: pure functions that compose ALL multiplier sources into final
-- energy/coin/luck multipliers. Both server (authoritative) and client
-- (display prediction) use this so numbers always agree.
--
-- Inputs are plain data (profile fields + owned pass set + friend count), so
-- this module stays testable and context-free.

local UpgradeConfig = require(script.Parent.Parent.config.UpgradeConfig)
local CompanionConfig = require(script.Parent.Parent.config.CompanionConfig)
local BalanceConfig = require(script.Parent.Parent.config.BalanceConfig)
local GameConfig = require(script.Parent.Parent.config.GameConfig)
local FormulaUtil = require(script.Parent.FormulaUtil)

export type MultiplierContext = {
	Upgrades: { [string]: number }, -- upgradeId -> level
	AscensionUpgrades: { [string]: number },
	Companions: { [string]: any }, -- uid -> companion record
	EquippedCompanions: { string }, -- uids
	Boosts: { [string]: number }, -- boostId -> expiry unix
	Passes: { [string]: boolean }, -- passKey -> owned
	HasCoreClub: boolean,
	FriendsInServer: number,
	Now: number, -- unix time for boost expiry checks
}

local BoostUtil = {}

local function upgradeValue(levels: { [string]: number }, id: string): number
	local def = UpgradeConfig[id]
	if not def then
		return 0
	end
	local level = levels[id] or 0
	return FormulaUtil.UpgradeValue(def.BaseValue, def.PerLevel, level, def.ValueMode)
end

function BoostUtil.IsBoostActive(ctx: MultiplierContext, effect: string): boolean
	local MonetizationConfig = require(script.Parent.Parent.config.MonetizationConfig)
	for boostId, expiry in ctx.Boosts do
		local def = MonetizationConfig.Boosts[boostId]
		if def and def.Effect == effect and expiry > ctx.Now then
			return true
		end
	end
	return false
end

-- Sum of equipped companion bonuses for a stat ("EnergyMult" | "CoinMult").
function BoostUtil.CompanionBonus(ctx: MultiplierContext, stat: string): number
	local total = 0
	for _, uid in ctx.EquippedCompanions do
		local record = ctx.Companions[uid]
		if record then
			local def = CompanionConfig.Companions[record.Id]
			if def then
				local bonus = (def :: any)[stat] or 0
				if record.Shiny then
					bonus *= CompanionConfig.ShinyMultBonus
				end
				total += bonus
			end
		end
	end
	return total
end

function BoostUtil.FriendBoost(ctx: MultiplierContext): number
	if not GameConfig.Flags.FriendBoostEnabled then
		return 1
	end
	local capped = math.min(ctx.FriendsInServer, GameConfig.Social.FriendBoostMaxFriends)
	return 1 + capped * GameConfig.Social.FriendBoostMultiplier
end

-- Final ENERGY multiplier (applied to base node rewards).
function BoostUtil.EnergyMultiplier(ctx: MultiplierContext): number
	return FormulaUtil.ComposeMultiplicative({
		1 + BoostUtil.CompanionBonus(ctx, "EnergyMult"),
		upgradeValue(ctx.AscensionUpgrades, "ShardMiningMult"),
		ctx.Passes.DoubleEnergy and 2 or 1,
		BoostUtil.IsBoostActive(ctx, "Energy2x") and 2 or 1,
		ctx.HasCoreClub and (1 + BalanceConfig.CoreClubAllGainsBonus) or 1,
		BoostUtil.FriendBoost(ctx),
	})
end

-- Final COIN multiplier (applied when refining energy -> coins).
function BoostUtil.CoinMultiplier(ctx: MultiplierContext): number
	return FormulaUtil.ComposeMultiplicative({
		upgradeValue(ctx.Upgrades, "SellMultiplier"),
		1 + BoostUtil.CompanionBonus(ctx, "CoinMult"),
		upgradeValue(ctx.AscensionUpgrades, "ShardCoinMult"),
		ctx.Passes.VIP and (1 + BalanceConfig.VIPCoinBonus) or 1,
		ctx.Passes.DoubleCoins and 2 or 1,
		BoostUtil.IsBoostActive(ctx, "Coins2x") and 2 or 1,
		ctx.HasCoreClub and (1 + BalanceConfig.CoreClubAllGainsBonus) or 1,
		BoostUtil.FriendBoost(ctx),
	})
end

-- Rare-weight multiplier for hatches (applied to Rare+ pool weights).
function BoostUtil.LuckWeightMultiplier(ctx: MultiplierContext): number
	local mult = 1
	if BoostUtil.IsBoostActive(ctx, "LuckyHatch") then
		mult *= BalanceConfig.Hatch.LuckyBoostRareWeightMult
	end
	local shardLuckLevel = ctx.AscensionUpgrades.ShardLuck or 0
	mult *= 1 + shardLuckLevel * BalanceConfig.Hatch.AscensionLuckPerLevel
	return mult
end

-- Mining damage per hit.
function BoostUtil.MiningDamage(ctx: MultiplierContext): number
	local power = upgradeValue(ctx.Upgrades, "MiningPower")
	return power * upgradeValue(ctx.AscensionUpgrades, "ShardMiningMult")
end

-- Backpack capacity.
function BoostUtil.BackpackCapacity(ctx: MultiplierContext): number
	return upgradeValue(ctx.Upgrades, "BackpackCapacity")
		+ upgradeValue(ctx.AscensionUpgrades, "ShardBackpack")
end

-- Total equipped-companion slots.
function BoostUtil.CompanionSlots(ctx: MultiplierContext): number
	local slots = upgradeValue(ctx.Upgrades, "CompanionSlots")
	if ctx.Passes.ExtraCompanionSlots then
		slots += 3
	end
	return math.floor(slots)
end

-- Walk speed.
function BoostUtil.WalkSpeed(ctx: MultiplierContext): number
	return upgradeValue(ctx.Upgrades, "WalkSpeed")
end

-- Forge (sell interaction) speed multiplier.
function BoostUtil.ForgeSpeed(ctx: MultiplierContext): number
	return upgradeValue(ctx.Upgrades, "ForgeSpeed") * upgradeValue(ctx.AscensionUpgrades, "ShardForgeSpeed")
end

return BoostUtil
