--!strict
-- EventConfig: architecture for limited-time events.
-- Inert while GameConfig.Flags.EventsEnabled = false.
-- To run an event: define it here, flip the flag, optionally add an event zone
-- model under Assets/Zones, and add event products in MonetizationConfig.

export type EventDef = {
	Id: string,
	DisplayName: string,
	StartUnix: number, -- UTC start
	EndUnix: number, -- UTC end
	TokenCurrency: string, -- always "EventTokens" for now
	EggId: string?, -- event egg (define in EggConfig with Currency = "EventTokens")
	QuestIds: { string }, -- event quests (define in QuestConfig, Kind = "Daily" or custom)
	ShopItems: { { ItemId: string, Cost: number, Grant: { Currency: string?, Amount: number?, BoostId: string?, CompanionId: string? } } },
	ZoneId: string?, -- optional event zone placeholder (define in ZoneConfig)
	LeaderboardStat: string?, -- e.g. "EventTokensEarned"
}

local Events: { [string]: EventDef } = {
	-- EXAMPLE (disabled -- past dates). Copy this shape for real events.
	SolarFlare2026 = {
		Id = "SolarFlare2026",
		DisplayName = "Solar Flare Festival",
		StartUnix = 0, -- ██ set real UTC timestamps ██
		EndUnix = 0,
		TokenCurrency = "EventTokens",
		EggId = nil,
		QuestIds = {},
		ShopItems = {
			{ ItemId = "SolarBoost", Cost = 50, Grant = { BoostId = "Boost2xEnergy" } },
		},
		ZoneId = nil,
		LeaderboardStat = "EventTokensEarned",
	},
}

return {
	Events = Events,
	ActiveEventId = nil :: string?, -- set to run an event (plus flip the flag)
}
