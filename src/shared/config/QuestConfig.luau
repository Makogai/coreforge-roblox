--!strict
-- QuestConfig: main (progression), daily (rotating), repeatable quests,
-- and achievements. QuestService tracks progress via typed stat events.
--
-- Objective Types (emitted by services through QuestService:ReportProgress):
--   "MineEnergy"     amount of energy mined
--   "SellCount"      number of sell/refine actions
--   "SellEnergy"     amount of energy sold
--   "Hatch"          companions hatched
--   "UnlockZone"     Param = zoneId
--   "BuyUpgrade"     upgrade purchases (any)
--   "Ascend"         ascensions performed
--   "EquipCompanion" companions equipped
--   "EarnCoins"      coins earned (lifetime delta)

export type QuestReward = {
	Coins: number?,
	Gems: number?,
	CoreShards: number?,
	EventTokens: number?,
	BoostId: string?, -- grants a boost (see MonetizationConfig.Boosts)
	EggId: string?, -- grants a free hatch of this egg
}

export type QuestDef = {
	Id: string,
	Kind: string, -- "Main" | "Daily" | "Repeatable" | "Achievement"
	DisplayName: string,
	Description: string,
	ObjectiveType: string,
	Target: number,
	Param: string?, -- e.g. zone id for UnlockZone
	Reward: QuestReward,
	NextQuestId: string?, -- main quest chain
	BadgeId: number?, -- PLACEHOLDER: real Badge id for achievements
	Order: number,
}

local Quests: { [string]: QuestDef } = {
	-- ===== Main chain (doubles as post-tutorial progression) ================
	Main_Mine100 = {
		Id = "Main_Mine100", Kind = "Main", DisplayName = "Power Up",
		Description = "Mine 100 Energy from core nodes.",
		ObjectiveType = "MineEnergy", Target = 100,
		Reward = { Coins = 200 }, NextQuestId = "Main_Sell5", Order = 1,
	},
	Main_Sell5 = {
		Id = "Main_Sell5", Kind = "Main", DisplayName = "Forge Apprentice",
		Description = "Refine Energy at a Forge 5 times.",
		ObjectiveType = "SellCount", Target = 5,
		Reward = { Coins = 350 }, NextQuestId = "Main_Hatch3", Order = 2,
	},
	Main_Hatch3 = {
		Id = "Main_Hatch3", Kind = "Main", DisplayName = "New Friends",
		Description = "Hatch 3 companions.",
		ObjectiveType = "Hatch", Target = 3,
		Reward = { Coins = 500, Gems = 10 }, NextQuestId = "Main_UnlockEmber", Order = 3,
	},
	Main_UnlockEmber = {
		Id = "Main_UnlockEmber", Kind = "Main", DisplayName = "Into the Fire",
		Description = "Unlock Ember Island.",
		ObjectiveType = "UnlockZone", Target = 1, Param = "EmberIsland",
		Reward = { Coins = 1_500, Gems = 15 }, NextQuestId = "Main_Mine5000", Order = 4,
	},
	Main_Mine5000 = {
		Id = "Main_Mine5000", Kind = "Main", DisplayName = "Core Harvester",
		Description = "Mine 5,000 Energy.",
		ObjectiveType = "MineEnergy", Target = 5_000,
		Reward = { Coins = 10_000, BoostId = "Boost2xEnergy" }, NextQuestId = "Main_UnlockFrost", Order = 5,
	},
	Main_UnlockFrost = {
		Id = "Main_UnlockFrost", Kind = "Main", DisplayName = "Cold Snap",
		Description = "Unlock Frost Island.",
		ObjectiveType = "UnlockZone", Target = 1, Param = "FrostIsland",
		Reward = { Coins = 25_000, Gems = 30 }, NextQuestId = "Main_Ascend1", Order = 6,
	},
	Main_Ascend1 = {
		Id = "Main_Ascend1", Kind = "Main", DisplayName = "Beyond the Core",
		Description = "Perform your first Ascension.",
		ObjectiveType = "Ascend", Target = 1,
		Reward = { Gems = 100, CoreShards = 3 }, NextQuestId = nil, Order = 7,
	},

	-- ===== Daily pool (QuestService picks DailyQuestCount per day) ==========
	Daily_Mine1000 = {
		Id = "Daily_Mine1000", Kind = "Daily", DisplayName = "Daily Digger",
		Description = "Mine 1,000 Energy today.",
		ObjectiveType = "MineEnergy", Target = 1_000,
		Reward = { Coins = 2_500, Gems = 5 }, Order = 1,
	},
	Daily_Sell10 = {
		Id = "Daily_Sell10", Kind = "Daily", DisplayName = "Forge Regular",
		Description = "Refine Energy 10 times today.",
		ObjectiveType = "SellCount", Target = 10,
		Reward = { Coins = 2_000, Gems = 5 }, Order = 2,
	},
	Daily_Hatch5 = {
		Id = "Daily_Hatch5", Kind = "Daily", DisplayName = "Egg Enthusiast",
		Description = "Hatch 5 companions today.",
		ObjectiveType = "Hatch", Target = 5,
		Reward = { Gems = 10 }, Order = 3,
	},
	Daily_Upgrade3 = {
		Id = "Daily_Upgrade3", Kind = "Daily", DisplayName = "Self Improvement",
		Description = "Buy 3 upgrades today.",
		ObjectiveType = "BuyUpgrade", Target = 3,
		Reward = { Coins = 3_000 }, Order = 4,
	},
	Daily_Earn25k = {
		Id = "Daily_Earn25k", Kind = "Daily", DisplayName = "Coin Collector",
		Description = "Earn 25,000 Coins today.",
		ObjectiveType = "EarnCoins", Target = 25_000,
		Reward = { Gems = 8, BoostId = "Boost2xCoins" }, Order = 5,
	},

	-- ===== Repeatable ========================================================
	Repeat_Mine10k = {
		Id = "Repeat_Mine10k", Kind = "Repeatable", DisplayName = "Endless Energy",
		Description = "Mine 10,000 Energy. Repeatable forever.",
		ObjectiveType = "MineEnergy", Target = 10_000,
		Reward = { Coins = 5_000 }, Order = 1,
	},

	-- ===== Achievements ======================================================
	Ach_FirstMine = {
		Id = "Ach_FirstMine", Kind = "Achievement", DisplayName = "First Spark",
		Description = "Mine your first Energy.",
		ObjectiveType = "MineEnergy", Target = 1,
		Reward = { Coins = 50 }, BadgeId = 0, Order = 1, -- PLACEHOLDER BadgeId
	},
	Ach_FirstHatch = {
		Id = "Ach_FirstHatch", Kind = "Achievement", DisplayName = "It's Alive!",
		Description = "Hatch your first companion.",
		ObjectiveType = "Hatch", Target = 1,
		Reward = { Gems = 5 }, BadgeId = 0, Order = 2, -- PLACEHOLDER BadgeId
	},
	Ach_Millionaire = {
		Id = "Ach_Millionaire", Kind = "Achievement", DisplayName = "Millionaire",
		Description = "Earn 1,000,000 lifetime Coins.",
		ObjectiveType = "EarnCoins", Target = 1_000_000,
		Reward = { Gems = 50 }, BadgeId = 0, Order = 3, -- PLACEHOLDER BadgeId
	},
	Ach_FirstAscension = {
		Id = "Ach_FirstAscension", Kind = "Achievement", DisplayName = "Ascended",
		Description = "Perform your first Ascension.",
		ObjectiveType = "Ascend", Target = 1,
		Reward = { Gems = 75 }, BadgeId = 0, Order = 4, -- PLACEHOLDER BadgeId
	},
	Ach_MythicCollector = {
		Id = "Ach_MythicCollector", Kind = "Achievement", DisplayName = "Mythic Collector",
		Description = "Hatch a Mythic companion.",
		ObjectiveType = "HatchRarity", Target = 1, Param = "Mythic",
		Reward = { Gems = 150 }, BadgeId = 0, Order = 5, -- PLACEHOLDER BadgeId
	},
}

return {
	Quests = Quests,
	FirstMainQuestId = "Main_Mine100",
	DailyQuestCount = 3, -- how many dailies roll per day
	CoreClubExtraDailyQuest = 1, -- extra daily for subscribers (if enabled)
}
