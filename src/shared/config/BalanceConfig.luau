--!strict
-- BalanceConfig: every tuning curve in one place. See BALANCING.md for the math.
-- Services must NEVER hardcode these numbers.

local BalanceConfig = {
	-- Backpack ------------------------------------------------------------
	BaseBackpackCapacity = 50,

	-- Upgrade cost scaling: cost(level) = BaseCost * Growth^level ----------
	-- (per-upgrade BaseCost/Growth live in UpgradeConfig; these are defaults)
	DefaultUpgradeGrowth = 1.35,

	-- Node scaling ---------------------------------------------------------
	-- Effective node health = NodeConfig.Health * ZoneConfig.NodeHealthMult
	-- Effective node reward = NodeConfig.Reward * ZoneConfig.RewardMult

	-- Ascension --------------------------------------------------------------
	Ascension = {
		UnlockLifetimeCoins = 25_000_000, -- lifetime coins needed to Ascend
		-- shards = floor( (lifetimeCoinsThisRun / ShardDivisor) ^ ShardExponent )
		ShardDivisor = 5_000_000,
		ShardExponent = 0.6,
		MinShardsPerAscension = 1,
	},

	-- Hatch luck -------------------------------------------------------------
	Hatch = {
		-- LuckyHatch boost / Core Club etc. multiply the WEIGHT of Rare+ tiers.
		LuckyBoostRareWeightMult = 2.5,
		AscensionLuckPerLevel = 0.10, -- +10% rare weight per "Lucky Cores" shard upgrade level
	},

	-- Boost stacking rules -----------------------------------------------------
	-- Same-type boosts do NOT stack; buying again extends duration.
	-- Different sources (pass x2, boost x2) DO multiply.
	Boosts = {
		MaxStackedDuration = 4 * 3600, -- cap on banked boost time (seconds)
	},

	-- Sell -----------------------------------------------------------------
	VIPCoinBonus = 0.20, -- +20%
	CoreClubAllGainsBonus = 0.10, -- +10% (only if SubscriptionsEnabled)

	-- Tutorial completion reward ---------------------------------------------
	TutorialReward = { Coins = 500, Gems = 25 },
}

return BalanceConfig
