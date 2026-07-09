--!strict
-- PlayerDataTypes: the canonical shape of a player profile.
-- PlayerDataService owns the template; this file documents/types it.

export type CompanionRecord = {
	Id: string, -- CompanionConfig id
	Uid: string, -- unique instance id (GUID)
	Shiny: boolean, -- golden/shiny evolution flag (future extension)
	Locked: boolean, -- player-set trade/delete protection
	ObtainedAt: number, -- unix
	Level: number, -- 1..CompanionConfig.MaxLevel (XP while equipped)
	Xp: number, -- progress toward next level
	Grade: string, -- E/D/C/B/A/S rolled at hatch (CompanionConfig.Grades)
}

export type QuestProgress = {
	Id: string,
	Progress: number,
	Claimed: boolean,
	Completed: boolean,
}

export type GiftRecord = {
	GiftId: string, -- unique id
	FromUserId: number,
	FromName: string,
	ProductKey: string, -- MonetizationConfig.Products key
	SentAt: number,
}

export type TradeRecord = {
	TradeId: string,
	PartnerUserId: number,
	PartnerName: string,
	Gave: { string }, -- companion ids (config ids, for readability)
	Got: { string },
	CompletedAt: number,
}

export type PlayerData = {
	Version: number,

	-- Currencies
	Coins: number,
	Gems: number,
	Energy: number,
	CoreShards: number,
	EventTokens: number,

	-- Lifetime stats
	LifetimeEnergy: number,
	LifetimeCoins: number,
	RunLifetimeCoins: number, -- coins earned since last Ascension (shard formula input)
	AscensionCount: number,

	-- World
	CurrentZone: string,
	UnlockedZones: { [string]: boolean },

	-- Progression
	Upgrades: { [string]: number }, -- coin upgrades (reset on ascension)
	AscensionUpgrades: { [string]: number }, -- shard upgrades (permanent)

	-- Gear (permanent: survives Ascension)
	Pickaxes: { [string]: { Level: number } }, -- owned pickaxes by id
	EquippedPickaxe: string,

	-- Companions
	Companions: { [string]: CompanionRecord }, -- keyed by Uid
	EquippedCompanions: { string }, -- array of Uids

	-- Quests
	Quests: {
		Active: { [string]: QuestProgress }, -- main + repeatable
		Completed: { [string]: boolean },
		DailyDate: string, -- UTC date key the dailies were rolled for
		Daily: { [string]: QuestProgress },
	},
	Achievements: { [string]: boolean }, -- id -> claimed

	-- Dailies
	DailyRewards: { Streak: number, LastClaimUnix: number },
	VIPChestLastClaimUnix: number,

	-- Boosts: boostId -> expiry unix (stacking extends expiry, capped)
	Boosts: { [string]: number },

	-- Social
	GiftsInbox: { GiftRecord },
	TradeHistory: { TradeRecord },

	-- Meta
	Settings: { Music: boolean, SFX: boolean, MusicVolume: number, SFXVolume: number, TradesEnabled: boolean },
	TutorialState: { Step: number, Progress: number, Completed: boolean },
	Stats: { [string]: number }, -- generic counters (SellCount, HatchCount, ...)
	ProcessedReceipts: { string }, -- receipt idempotency ring buffer
}

return {}
