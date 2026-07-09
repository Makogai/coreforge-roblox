--!strict
-- CodesConfig: redeemable promo codes (social media, updates, events).
-- Codes are CASE-INSENSITIVE. Each player can redeem each code once
-- (tracked in profile.RedeemedCodes). Set Active = false to kill a code.

export type CodeDef = {
	Code: string, -- what players type (store UPPERCASE here)
	Active: boolean,
	ExpiresUnix: number?, -- nil = never
	Reward: any, -- QuestReward shape
}

local Codes: { [string]: CodeDef } = {
	RELEASE = {
		Code = "RELEASE", Active = true, ExpiresUnix = nil,
		Reward = { Coins = 500, Gems = 10 },
	},
	FORGE2026 = {
		Code = "FORGE2026", Active = true, ExpiresUnix = nil,
		Reward = { BoostId = "Boost2xEnergy" },
	},
	MONEY2 = {
		Code = "MONEY2", Active = true, ExpiresUnix = nil,
		Reward = { BoostId = "Boost2xCoins" },
	},
	RICH2 = {
		Code = "RICH1", Active = true, ExpiresUnix = nil,
		Reward = { Coins = 10000000000 },
	},
		RICH3 = {
		Code = "RICH2", Active = true, ExpiresUnix = nil,
		Reward = { Coins = 10000000000 },
	},
	RICH4 = {
		Code = "RICH3", Active = true, ExpiresUnix = nil,
		Reward = { Coins = 10000000000 },
	},
	SHARDS = {
		Code = "SHARDS", Active = true, ExpiresUnix = nil,
		Reward = { CoreShards = 100000 },
	},
	FC = {
		Code = "FC", Active = true, ExpiresUnix = nil,
		Reward = { Gems = 1000 },
	},
	-- Add new codes above. NEVER delete old ones (set Active = false instead)
	-- so RedeemedCodes bookkeeping stays consistent.
}

return { Codes = Codes }
