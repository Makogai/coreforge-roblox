--!strict
-- EggConfig: hatchable eggs per zone. Weighted odds; luck modifiers multiply
-- the weights of Rare+ tiers (see BalanceConfig.Hatch and FormulaUtil.pickWeighted).

export type EggDef = {
	Id: string,
	DisplayName: string,
	ZoneId: string, -- egg physically sits on this island
	Currency: string, -- "Coins" | "Gems" | "EventTokens"
	Cost: number,
	Pool: { { CompanionId: string, Weight: number } },
	ModelAsset: string, -- AssetConfig key
	HatchDuration: number, -- seconds of hatch animation (FastHatch pass halves it)
}

local EggConfig: { [string]: EggDef } = {
	StarterEgg = {
		Id = "StarterEgg", DisplayName = "Starter Egg", ZoneId = "StarterIsland",
		Currency = "Coins", Cost = 250,
		Pool = {
			{ CompanionId = "SparkPup", Weight = 40 },
			{ CompanionId = "PebbleTot", Weight = 40 },
			{ CompanionId = "LeafWisp", Weight = 15 },
			{ CompanionId = "CrystalKit", Weight = 4.5 },
			{ CompanionId = "AuroraFox", Weight = 0.5 },
		},
		ModelAsset = "StarterEgg", HatchDuration = 3,
	},
	EmberEgg = {
		Id = "EmberEgg", DisplayName = "Ember Egg", ZoneId = "EmberIsland",
		Currency = "Coins", Cost = 7_500,
		Pool = {
			{ CompanionId = "CinderMouse", Weight = 45 },
			{ CompanionId = "AshHound", Weight = 32 },
			{ CompanionId = "MagmaTurtle", Weight = 17 },
			{ CompanionId = "BlazePhoenix", Weight = 5.9 },
			{ CompanionId = "InfernoDrake", Weight = 0.1 },
		},
		ModelAsset = "EmberEgg", HatchDuration = 3,
	},
	FrostEgg = {
		Id = "FrostEgg", DisplayName = "Frost Egg", ZoneId = "FrostIsland",
		Currency = "Coins", Cost = 120_000,
		Pool = {
			{ CompanionId = "SnowBun", Weight = 44 },
			{ CompanionId = "FrostOwl", Weight = 30 },
			{ CompanionId = "GlacierBear", Weight = 18 },
			{ CompanionId = "CrystalStag", Weight = 7 },
			{ CompanionId = "PolarSpirit", Weight = 1 },
		},
		ModelAsset = "FrostEgg", HatchDuration = 3,
	},
	StormEgg = {
		Id = "StormEgg", DisplayName = "Storm Egg", ZoneId = "StormIsland",
		Currency = "Coins", Cost = 1_800_000,
		Pool = {
			{ CompanionId = "StaticSprite", Weight = 45 },
			{ CompanionId = "ThunderCat", Weight = 30 },
			{ CompanionId = "VoltGriffin", Weight = 18 },
			{ CompanionId = "TempestRoc", Weight = 6.5 },
			{ CompanionId = "StormTitan", Weight = 0.5 },
		},
		ModelAsset = "StormEgg", HatchDuration = 3,
	},
	VoidEgg = {
		Id = "VoidEgg", DisplayName = "Void Egg", ZoneId = "VoidIsland",
		Currency = "Coins", Cost = 25_000_000,
		Pool = {
			{ CompanionId = "ShadeImp", Weight = 50 },
			{ CompanionId = "NullWraith", Weight = 32 },
			{ CompanionId = "EchoLeviathan", Weight = 15 },
			{ CompanionId = "VoidSovereign", Weight = 2.99 },
			{ CompanionId = "THE_CORE", Weight = 0.01 },
		},
		ModelAsset = "VoidEgg", HatchDuration = 4,
	},
	-- Premium example (purchasable anywhere via UI, gem sink):
	RoyalEgg = {
		Id = "RoyalEgg", DisplayName = "Royal Egg", ZoneId = "StarterIsland",
		Currency = "Gems", Cost = 199,
		Pool = {
			{ CompanionId = "CrystalKit", Weight = 40 },
			{ CompanionId = "BlazePhoenix", Weight = 30 },
			{ CompanionId = "CrystalStag", Weight = 20 },
			{ CompanionId = "AuroraFox", Weight = 8 },
			{ CompanionId = "InfernoDrake", Weight = 2 },
		},
		ModelAsset = "RoyalEgg", HatchDuration = 3,
	},
}

-- Rarity tiers whose weights get multiplied by luck bonuses:
local LuckAffectedRarities = { Rare = true, Epic = true, Legendary = true, Mythic = true, Secret = true }

return {
	Eggs = EggConfig,
	LuckAffectedRarities = LuckAffectedRarities,
	TripleHatchCount = 3, -- companions per hatch with TripleHatch pass
	FastHatchDurationMult = 0.4, -- hatch anim duration multiplier with FastHatch pass
}
