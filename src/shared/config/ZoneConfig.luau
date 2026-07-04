--!strict
-- ZoneConfig: island definitions -- unlock requirements, multipliers, layout.
-- WorldService builds placeholder geometry from this config; swap ModelAsset
-- entries in AssetConfig for real models later.

export type ZoneUnlock = {
	Coins: number?, -- coin cost to unlock (server-deducted)
	QuestId: string?, -- quest that must be completed first
	AscensionLevel: number?, -- minimum ascension count
}

export type ZoneDef = {
	Id: string,
	DisplayName: string,
	Order: number, -- progression order; also leaderstat sort
	Unlock: ZoneUnlock?, -- nil = unlocked by default
	Origin: Vector3, -- island center in world space (placeholder layout)
	IslandSize: Vector3,
	ThemeColor: Color3,
	NodeIds: { string }, -- which node types spawn here (see NodeConfig)
	NodeCount: number, -- how many node spawn points
	SellMultiplier: number, -- coins per energy multiplier at this zone's forge
	RewardMult: number, -- node reward scale
	NodeHealthMult: number, -- node health scale
	EggId: string?, -- egg available on this island (see EggConfig)
	HasSellStation: boolean,
	HasUpgradeNPC: boolean,
	HasAscensionPortal: boolean,
	EventNodeId: string?, -- mini-boss / event node (see NodeConfig)
}

local ZoneConfig: { [string]: ZoneDef } = {
	StarterIsland = {
		Id = "StarterIsland",
		DisplayName = "Starter Island",
		Order = 1,
		Unlock = nil,
		Origin = Vector3.new(0, 50, 0),
		IslandSize = Vector3.new(160, 8, 160),
		ThemeColor = Color3.fromRGB(110, 200, 120),
		NodeIds = { "BasicCore", "ChargedCore" },
		NodeCount = 10,
		SellMultiplier = 1.0,
		RewardMult = 1.0,
		NodeHealthMult = 1.0,
		EggId = "StarterEgg",
		HasSellStation = true,
		HasUpgradeNPC = true,
		HasAscensionPortal = false,
		EventNodeId = nil,
	},

	EmberIsland = {
		Id = "EmberIsland",
		DisplayName = "Ember Island",
		Order = 2,
		Unlock = { Coins = 2_500 },
		Origin = Vector3.new(260, 65, 0),
		IslandSize = Vector3.new(150, 8, 150),
		ThemeColor = Color3.fromRGB(235, 110, 70),
		NodeIds = { "FireCore", "MagmaCore" },
		NodeCount = 9,
		SellMultiplier = 2.5,
		RewardMult = 4.0,
		NodeHealthMult = 3.0,
		EggId = "EmberEgg",
		HasSellStation = true,
		HasUpgradeNPC = false,
		HasAscensionPortal = false,
		EventNodeId = "EmberBoss", -- first mini-boss node
	},

	FrostIsland = {
		Id = "FrostIsland",
		DisplayName = "Frost Island",
		Order = 3,
		Unlock = { Coins = 50_000 },
		Origin = Vector3.new(520, 80, 60),
		IslandSize = Vector3.new(150, 8, 150),
		ThemeColor = Color3.fromRGB(140, 200, 255),
		NodeIds = { "IceCore", "GlacialCore" },
		NodeCount = 9,
		SellMultiplier = 6.0, -- "frozen forge" -- best sell rate so far
		RewardMult = 15.0,
		NodeHealthMult = 10.0,
		EggId = "FrostEgg",
		HasSellStation = true,
		HasUpgradeNPC = false,
		HasAscensionPortal = false,
		EventNodeId = nil,
	},

	StormIsland = {
		Id = "StormIsland",
		DisplayName = "Storm Island",
		Order = 4,
		Unlock = { Coins = 750_000 },
		Origin = Vector3.new(780, 100, -40),
		IslandSize = Vector3.new(150, 8, 150),
		ThemeColor = Color3.fromRGB(255, 230, 90),
		NodeIds = { "LightningCore", "TempestCore" },
		NodeCount = 8,
		SellMultiplier = 14.0,
		RewardMult = 60.0,
		NodeHealthMult = 35.0,
		EggId = "StormEgg",
		HasSellStation = true,
		HasUpgradeNPC = false,
		HasAscensionPortal = false,
		EventNodeId = "StormSurge", -- timed storm event node
	},

	VoidIsland = {
		Id = "VoidIsland",
		DisplayName = "Void Island",
		Order = 5,
		Unlock = { Coins = 10_000_000 },
		Origin = Vector3.new(1060, 125, 30),
		IslandSize = Vector3.new(140, 8, 140),
		ThemeColor = Color3.fromRGB(150, 90, 220),
		NodeIds = { "VoidCore", "AbyssCore" },
		NodeCount = 7,
		SellMultiplier = 35.0,
		RewardMult = 300.0,
		NodeHealthMult = 150.0,
		EggId = "VoidEgg",
		HasSellStation = true,
		HasUpgradeNPC = false,
		HasAscensionPortal = true, -- Ascension happens here
		EventNodeId = nil,
	},
}

-- Ordered list helper (ascending progression order)
local Ordered: { ZoneDef } = {}
for _, def in ZoneConfig do
	table.insert(Ordered, def)
end
table.sort(Ordered, function(a, b)
	return a.Order < b.Order
end)

return {
	Zones = ZoneConfig,
	Ordered = Ordered,
	DefaultZone = "StarterIsland",
}
