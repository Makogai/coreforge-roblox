--!strict
-- PickaxeConfig: pickaxes are GEAR, not upgrades -- you own several, equip
-- one, and upgrade each individually. They multiply mining damage ON TOP of
-- the "Pickaxe Power" coin upgrade (which still resets on Ascension).
-- Pickaxes deliberately SURVIVE Ascension (like AscensionUpgrades): buying a
-- better pickaxe is permanent account progress.
--
-- Damage = MiningPower upgrade × PickaxePower × ShardMiningMult
-- where PickaxePower = BasePower + Level × PowerPerLevel (see Power()).
-- Upgrade cost curve reuses FormulaUtil.UpgradeCost(base, growth, level).

export type PickaxePrice = { Currency: string, Amount: number }

export type PickaxeDef = {
	Id: string,
	DisplayName: string,
	Description: string,
	Tier: number,
	Order: number,
	BasePower: number,
	PowerPerLevel: number,
	Price: PickaxePrice?, -- nil = starter (granted free, never buyable)
	UpgradeMaxLevel: number,
	UpgradeBaseCost: number,
	UpgradeGrowth: number,
	UpgradeCurrency: string,
	ModelAsset: string, -- key into AssetConfig.Pickaxes
	Emoji: string,
}

local Pickaxes: { [string]: PickaxeDef } = {
	Wooden = {
		Id = "Wooden", DisplayName = "Wooden Pickaxe",
		Description = "Every legend starts somewhere.",
		Tier = 1, Order = 1,
		BasePower = 1.0, PowerPerLevel = 0.08,
		Price = nil, -- starter
		UpgradeMaxLevel = 10, UpgradeBaseCost = 100, UpgradeGrowth = 1.35,
		UpgradeCurrency = "Coins",
		ModelAsset = "Wooden", Emoji = "🪵",
	},
	Stone = {
		Id = "Stone", DisplayName = "Stone Pickaxe",
		Description = "Sturdier, heavier, hits harder.",
		Tier = 2, Order = 2,
		BasePower = 1.3, PowerPerLevel = 0.1,
		Price = { Currency = "Coins", Amount = 2_500 },
		UpgradeMaxLevel = 12, UpgradeBaseCost = 800, UpgradeGrowth = 1.35,
		UpgradeCurrency = "Coins",
		ModelAsset = "Stone", Emoji = "🪨",
	},
	Iron = {
		Id = "Iron", DisplayName = "Iron Pickaxe",
		Description = "Forged for serious mining.",
		Tier = 3, Order = 3,
		BasePower = 1.7, PowerPerLevel = 0.14,
		Price = { Currency = "Coins", Amount = 12_000 },
		UpgradeMaxLevel = 14, UpgradeBaseCost = 4_000, UpgradeGrowth = 1.35,
		UpgradeCurrency = "Coins",
		ModelAsset = "Iron", Emoji = "⚒️",
	},
	Golden = {
		Id = "Golden", DisplayName = "Golden Pickaxe",
		Description = "Style AND substance.",
		Tier = 4, Order = 4,
		BasePower = 2.2, PowerPerLevel = 0.18,
		Price = { Currency = "Coins", Amount = 60_000 },
		UpgradeMaxLevel = 15, UpgradeBaseCost = 20_000, UpgradeGrowth = 1.35,
		UpgradeCurrency = "Coins",
		ModelAsset = "Golden", Emoji = "🥇",
	},
	Crystal = {
		Id = "Crystal", DisplayName = "Crystal Pickaxe",
		Description = "Cut from the isles' own cores.",
		Tier = 5, Order = 5,
		BasePower = 3.0, PowerPerLevel = 0.24,
		Price = { Currency = "Coins", Amount = 300_000 },
		UpgradeMaxLevel = 16, UpgradeBaseCost = 100_000, UpgradeGrowth = 1.35,
		UpgradeCurrency = "Coins",
		ModelAsset = "Crystal", Emoji = "💠",
	},
	Ember = {
		Id = "Ember", DisplayName = "Ember Pickaxe",
		Description = "Still warm from the volcano's heart.",
		Tier = 6, Order = 6,
		BasePower = 4.0, PowerPerLevel = 0.32,
		Price = { Currency = "Coins", Amount = 1_500_000 },
		UpgradeMaxLevel = 18, UpgradeBaseCost = 500_000, UpgradeGrowth = 1.35,
		UpgradeCurrency = "Coins",
		ModelAsset = "Ember", Emoji = "🔥",
	},
	Frost = {
		Id = "Frost", DisplayName = "Frost Pickaxe",
		Description = "Cold enough to shatter anything.",
		Tier = 7, Order = 7,
		BasePower = 5.5, PowerPerLevel = 0.44,
		Price = { Currency = "Coins", Amount = 8_000_000 },
		UpgradeMaxLevel = 20, UpgradeBaseCost = 2_500_000, UpgradeGrowth = 1.35,
		UpgradeCurrency = "Coins",
		ModelAsset = "Frost", Emoji = "❄️",
	},
	Void = {
		Id = "Void", DisplayName = "Void Pickaxe",
		Description = "It hums with impossible energy.",
		Tier = 8, Order = 8,
		BasePower = 7.5, PowerPerLevel = 0.6,
		Price = { Currency = "Coins", Amount = 40_000_000 },
		UpgradeMaxLevel = 20, UpgradeBaseCost = 12_000_000, UpgradeGrowth = 1.35,
		UpgradeCurrency = "Coins",
		ModelAsset = "Void", Emoji = "🌌",
	},
}

local Ordered: { PickaxeDef } = {}
for _, def in Pickaxes do
	table.insert(Ordered, def)
end
table.sort(Ordered, function(a, b)
	return a.Order < b.Order
end)

local PickaxeConfig = {
	Pickaxes = Pickaxes,
	Ordered = Ordered,
	StarterPickaxe = "Wooden",
}

function PickaxeConfig.Power(def: PickaxeDef, level: number): number
	return def.BasePower + level * def.PowerPerLevel
end

return PickaxeConfig
