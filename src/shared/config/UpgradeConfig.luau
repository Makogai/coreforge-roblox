--!strict
-- UpgradeConfig: coin-purchased upgrades AND shard-purchased permanent upgrades.
-- cost(level) = BaseCost * Growth ^ level   (level is 0-indexed: cost of NEXT level)
-- value(level) = BaseValue + PerLevel * level   (linear) unless ValueMode = "mult"
--   ValueMode "mult": value(level) = BaseValue * PerLevel ^ level

export type UpgradeDef = {
	Id: string,
	DisplayName: string,
	Description: string,
	Currency: string, -- "Coins" | "CoreShards"
	BaseCost: number,
	Growth: number,
	MaxLevel: number,
	BaseValue: number,
	PerLevel: number,
	ValueMode: string, -- "add" | "mult"
	Icon: string, -- placeholder asset id
	Order: number,
	ResetsOnAscension: boolean,
}

local Upgrades: { [string]: UpgradeDef } = {
	-- ===== Coin upgrades (reset on Ascension) ==============================
	MiningPower = {
		Id = "MiningPower", DisplayName = "Pickaxe Power",
		Description = "Deal more damage to core nodes per hit.",
		Currency = "Coins", BaseCost = 25, Growth = 1.32, MaxLevel = 100,
		BaseValue = 1, PerLevel = 1, ValueMode = "add",
		Icon = "rbxassetid://0", Order = 1, ResetsOnAscension = true,
	},
	BackpackCapacity = {
		Id = "BackpackCapacity", DisplayName = "Backpack Capacity",
		Description = "Carry more Energy before you need to refine.",
		-- MULTIPLICATIVE: capacity = 60 * 1.16^level, so it scales with the
		-- geometric zone reward curve (level 0 = 60, level 75 ~= 4.7M) instead
		-- of the old linear +35/level that got dwarfed on late islands.
		Currency = "Coins", BaseCost = 25, Growth = 1.30, MaxLevel = 75,
		BaseValue = 60, PerLevel = 1.16, ValueMode = "mult",
		Icon = "rbxassetid://0", Order = 2, ResetsOnAscension = true,
	},
	SellMultiplier = {
		Id = "SellMultiplier", DisplayName = "Forge Efficiency",
		Description = "Earn more Coins for every Energy refined.",
		Currency = "Coins", BaseCost = 100, Growth = 1.45, MaxLevel = 50,
		BaseValue = 1, PerLevel = 0.10, ValueMode = "add", -- +10% per level
		Icon = "rbxassetid://0", Order = 3, ResetsOnAscension = true,
	},
	WalkSpeed = {
		Id = "WalkSpeed", DisplayName = "Swift Boots",
		Description = "Move faster between islands and nodes.",
		Currency = "Coins", BaseCost = 150, Growth = 1.6, MaxLevel = 15,
		BaseValue = 16, PerLevel = 1, ValueMode = "add",
		Icon = "rbxassetid://0", Order = 4, ResetsOnAscension = true,
	},
	ForgeSpeed = {
		Id = "ForgeSpeed", DisplayName = "Forge Speed",
		Description = "Refine Energy faster at any Forge station.",
		Currency = "Coins", BaseCost = 120, Growth = 1.42, MaxLevel = 40,
		BaseValue = 1, PerLevel = 0.08, ValueMode = "add",
		Icon = "rbxassetid://0", Order = 5, ResetsOnAscension = true,
	},
	AutoForge = {
		Id = "AutoForge", DisplayName = "Auto-Forge Efficiency",
		Description = "Auto-Sell (game pass) keeps this fraction of the forge bonus.",
		Currency = "Coins", BaseCost = 500, Growth = 1.5, MaxLevel = 20,
		BaseValue = 0.5, PerLevel = 0.025, ValueMode = "add",
		Icon = "rbxassetid://0", Order = 6, ResetsOnAscension = true,
	},
	CompanionSlots = {
		Id = "CompanionSlots", DisplayName = "Companion Slots",
		Description = "Equip more companions at once.",
		Currency = "Coins", BaseCost = 2_000, Growth = 4.0, MaxLevel = 5,
		BaseValue = 2, PerLevel = 1, ValueMode = "add",
		Icon = "rbxassetid://0", Order = 7, ResetsOnAscension = true,
	},

	-- ===== Core Shard upgrades (PERMANENT, survive Ascension) ===============
	ShardMiningMult = {
		Id = "ShardMiningMult", DisplayName = "Eternal Pickaxe",
		Description = "Permanent mining multiplier.",
		Currency = "CoreShards", BaseCost = 3, Growth = 1.8, MaxLevel = 25,
		BaseValue = 1, PerLevel = 0.15, ValueMode = "add", -- +15%/level
		Icon = "rbxassetid://0", Order = 101, ResetsOnAscension = false,
	},
	ShardCoinMult = {
		Id = "ShardCoinMult", DisplayName = "Golden Forge",
		Description = "Permanent coin multiplier.",
		Currency = "CoreShards", BaseCost = 3, Growth = 1.8, MaxLevel = 25,
		BaseValue = 1, PerLevel = 0.15, ValueMode = "add",
		Icon = "rbxassetid://0", Order = 102, ResetsOnAscension = false,
	},
	ShardLuck = {
		Id = "ShardLuck", DisplayName = "Lucky Cores",
		Description = "Permanently better odds for rare companions.",
		Currency = "CoreShards", BaseCost = 5, Growth = 2.0, MaxLevel = 10,
		BaseValue = 1, PerLevel = 0.10, ValueMode = "add",
		Icon = "rbxassetid://0", Order = 103, ResetsOnAscension = false,
	},
	ShardBackpack = {
		Id = "ShardBackpack", DisplayName = "Void Satchel",
		Description = "Permanent backpack multiplier (stacks on top of capacity).",
		-- MULTIPLIER on the whole backpack: 1 + 0.3/level, up to 7x permanent.
		Currency = "CoreShards", BaseCost = 4, Growth = 1.9, MaxLevel = 20,
		BaseValue = 1, PerLevel = 0.3, ValueMode = "add",
		Icon = "rbxassetid://0", Order = 104, ResetsOnAscension = false,
	},
	ShardForgeSpeed = {
		Id = "ShardForgeSpeed", DisplayName = "Ancient Bellows",
		Description = "Permanently faster forging.",
		Currency = "CoreShards", BaseCost = 4, Growth = 1.9, MaxLevel = 15,
		BaseValue = 1, PerLevel = 0.10, ValueMode = "add",
		Icon = "rbxassetid://0", Order = 105, ResetsOnAscension = false,
	},
}

return Upgrades
