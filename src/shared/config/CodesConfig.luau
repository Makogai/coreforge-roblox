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
	-- Add new codes above. NEVER delete old ones (set Active = false instead)
	-- so RedeemedCodes bookkeeping stays consistent.
}

return { Codes = Codes }
