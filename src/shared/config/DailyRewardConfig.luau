--!strict
-- DailyRewardConfig: 7-day login streak track.
-- Streak advances if the player claims on consecutive UTC days; a missed day
-- resets to day 1. After day 7 the track loops (streak keeps counting for stats).

export type DailyReward = {
	Day: number,
	Coins: number?,
	Gems: number?,
	BoostId: string?,
	EggId: string?, -- free hatch of this egg
	Label: string,
}

local Track: { DailyReward } = {
	{ Day = 1, Coins = 250, Label = "250 Coins" },
	{ Day = 2, Coins = 500, Label = "500 Coins" },
	{ Day = 3, Gems = 10, Label = "10 Gems" },
	{ Day = 4, Coins = 1_500, Label = "1,500 Coins" },
	{ Day = 5, BoostId = "Boost2xCoins", Label = "2x Coins Boost" },
	{ Day = 6, Gems = 25, Label = "25 Gems" },
	{ Day = 7, EggId = "RoyalEgg", Gems = 15, Label = "Royal Egg + 15 Gems" },
}

return {
	Track = Track,
	-- claim window: a "day" is a UTC calendar day
	StreakGraceHours = 0, -- extend if you want a grace period past midnight
}
