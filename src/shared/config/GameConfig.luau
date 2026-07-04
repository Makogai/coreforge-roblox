--!strict
-- GameConfig: global game settings and feature flags.
-- Every kill switch and top-level tunable lives here.

local GameConfig = {
	GameName = "CoreForge: Infinite Isles",
	DataVersion = 2, -- bump when PlayerData template changes (see PlayerDataService migrations)
	-- v2: companion records gained Level/Xp/Grade; profiles gained Pickaxes/EquippedPickaxe

	Flags = {
		-- Trading is OUT OF SCOPE for launch (economy-boosting risk). All the
		-- code stays dormant behind this flag -- flip to true to bring it back
		-- (server TradeService + client TradeController both early-return).
		TradingEnabled = false,
		GiftingEnabled = true,
		EventsEnabled = false, -- flip on when a live event is configured in EventConfig
		SubscriptionsEnabled = false, -- Core Club; safe to leave off
		ProximityMiningEnabled = true, -- stand-near-node passive mining
		GlobalHatchAnnouncements = true, -- MessagingService broadcast for Mythic/Secret
		FriendBoostEnabled = true,
		LeaderboardsEnabled = true,
	},

	Mining = {
		MaxHitDistance = 18, -- studs; server rejects hits beyond this
		BaseSwingCooldown = 0.45, -- seconds between accepted hits at speed 1
		MinSwingCooldown = 0.08, -- floor no matter how fast the player gets
		ProximityRadius = 12, -- studs for passive proximity mining
		ProximityTickRate = 1.0, -- seconds between proximity ticks
		ProximityEfficiency = 0.35, -- fraction of a normal hit per proximity tick
	},

	Data = {
		AutoSaveInterval = 120, -- seconds
		SessionLockTimeout = 180, -- seconds before a dead lock can be stolen
		GiftInboxPollInterval = 45, -- seconds between offline-gift inbox polls
		MaxProcessedReceipts = 100, -- ring buffer size for receipt idempotency
	},

	Trade = {
		CooldownSeconds = 30, -- between completed/cancelled trades
		MaxItemsPerSide = 4,
		RequestTimeout = 30, -- seconds a trade request stays valid
		MaxHistoryEntries = 25,
	},

	Social = {
		FriendBoostMultiplier = 0.05, -- +5% all gains per friend in server
		FriendBoostMaxFriends = 4, -- cap the stack
		LeaderboardRefreshInterval = 60, -- seconds
		LeaderboardTopN = 50,
	},

	RateLimits = {
		-- token bucket: { capacity, refillPerSecond }
		MineHit = { 12, 6 },
		Sell = { 3, 0.5 },
		PurchaseUpgrade = { 5, 1 },
		Hatch = { 3, 0.5 },
		Equip = { 8, 2 },
		QuestClaim = { 4, 1 },
		PickaxeAction = { 5, 1 },
		TradeAction = { 10, 2 },
		GiftAction = { 4, 0.5 },
		ZoneAction = { 5, 1 },
		Generic = { 10, 3 },
	},
}

return GameConfig
