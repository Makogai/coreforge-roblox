--!strict
-- MailConfig: global "emails" sent to ALL players (rewards attached).
-- TO SEND MAIL: add an entry here, commit, publish. Every player sees it in
-- their Mail inbox on next join and can claim its rewards ONCE (tracked in
-- profile.ClaimedMail). Expired mail disappears automatically.
-- Rewards use the same shape as quest rewards (Coins/Gems/CoreShards/
-- EventTokens/BoostId/EggId -- see QuestConfig.QuestReward).

export type MailDef = {
	Id: string, -- unique, never reuse
	Title: string,
	Body: string,
	From: string,
	SentUnix: number, -- os.time() when written (sort order)
	ExpiresUnix: number?, -- nil = never expires
	Reward: any?, -- nil = informational mail only
}

local Mails: { MailDef } = {
	{
		Id = "welcome_2026",
		Title = "Welcome to CoreForge!",
		Body = "Thanks for playing the very first version of CoreForge: Infinite Isles! Here's a little something to get your forge burning. — The Dev Team",
		From = "The Dev Team",
		SentUnix = 1751500800, -- 2026-07-03
		ExpiresUnix = nil,
		Reward = { Coins = 1000, Gems = 25 },
	},
	-- Example timed reward mail (copy this shape):
	{
		Id = "sorry_downtime_july",
		Title = "Sorry about the downtime!",
		Body = "We had some server hiccups. Please accept this boost!",
		From = "The Dev Team",
		SentUnix = 1751500800,
		 ExpiresUnix = nil, -- fill real times
		Reward = { BoostId = "Boost2xCoins" },
	},
}

return { Mails = Mails }
