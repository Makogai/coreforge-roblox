--!strict
-- ChangelogConfig: in-game news / patch notes. Newest entry FIRST.
-- The Mail/News button shows a "NEW" badge when the top entry's Version
-- differs from profile.LastSeenChangelog.

export type ChangelogEntry = {
	Version: string,
	Date: string, -- display only
	Title: string,
	Notes: { string },
}

local Entries: { ChangelogEntry } = {
	{
		Version = "0.2.0",
		Date = "2026-07-03",
		Title = "The Social Update",
		Notes = {
			"✉️ NEW: Mailbox — claim rewards we send you!",
			"🎟️ NEW: Promo codes — redeem in Settings (try RELEASE!)",
			"🏆 Rank tags above players and in chat (VIP & Ascension)",
			"🐾 Pets are now visible to everyone and never block you",
			"🏝️ Visual island editing with layout markers",
			"✨ Full UI facelift",
		},
	},
	{
		Version = "0.1.0",
		Date = "2026-07-03",
		Title = "First Release",
		Notes = {
			"⛏️ 5 floating islands, mining, forging, upgrades",
			"🥚 25 companions across 6 eggs",
			"📜 Quests, dailies, achievements, tutorial",
			"🌀 Ascension prestige system",
			"🔄 Trading and 💝 gifting",
		},
	},
}

return { Entries = Entries }
