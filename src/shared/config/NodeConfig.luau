--!strict
-- NodeConfig: minable core node definitions.
-- Health/Reward here are BASE values; ZoneConfig multipliers scale them.
-- Visuals resolve through AssetConfig (swap placeholder parts for real models).

export type NodeDef = {
	Id: string,
	DisplayName: string,
	Rarity: string, -- Common | Uncommon | Rare | Epic | Boss
	Health: number, -- base hits-worth of health (scaled by zone + player power)
	Reward: number, -- base Energy granted on destruction (scaled by zone)
	RewardPerHit: number, -- Energy trickle per hit (feels good on mobile)
	RespawnTime: number, -- seconds
	Weight: number, -- spawn weight within its zone
	SizeScale: number, -- placeholder visual scale
	IsEventNode: boolean?,
	EventDurationActive: number?, -- for timed event nodes: seconds active
	EventCooldown: number?, -- seconds between event activations
}

local NodeConfig: { [string]: NodeDef } = {
	-- Starter --------------------------------------------------------------
	BasicCore = {
		Id = "BasicCore", DisplayName = "Basic Core", Rarity = "Common",
		Health = 5, Reward = 8, RewardPerHit = 1,
		RespawnTime = 4, Weight = 80, SizeScale = 1.0,
	},
	ChargedCore = {
		Id = "ChargedCore", DisplayName = "Charged Core", Rarity = "Uncommon",
		Health = 12, Reward = 25, RewardPerHit = 2,
		RespawnTime = 8, Weight = 20, SizeScale = 1.25,
	},

	-- Ember ----------------------------------------------------------------
	FireCore = {
		Id = "FireCore", DisplayName = "Fire Core", Rarity = "Common",
		Health = 10, Reward = 12, RewardPerHit = 1,
		RespawnTime = 5, Weight = 75, SizeScale = 1.0,
	},
	MagmaCore = {
		Id = "MagmaCore", DisplayName = "Magma Core", Rarity = "Rare",
		Health = 30, Reward = 45, RewardPerHit = 3,
		RespawnTime = 12, Weight = 25, SizeScale = 1.4,
	},
	EmberBoss = {
		Id = "EmberBoss", DisplayName = "Ember Golem Core", Rarity = "Boss",
		Health = 400, Reward = 600, RewardPerHit = 5,
		RespawnTime = 300, Weight = 0, SizeScale = 2.5,
		IsEventNode = true, EventDurationActive = 120, EventCooldown = 300,
	},

	-- Frost ----------------------------------------------------------------
	IceCore = {
		Id = "IceCore", DisplayName = "Ice Core", Rarity = "Common",
		Health = 14, Reward = 14, RewardPerHit = 1,
		RespawnTime = 6, Weight = 70, SizeScale = 1.0,
	},
	GlacialCore = {
		Id = "GlacialCore", DisplayName = "Glacial Core", Rarity = "Rare",
		Health = 45, Reward = 60, RewardPerHit = 4,
		RespawnTime = 15, Weight = 30, SizeScale = 1.5,
	},

	-- Storm ----------------------------------------------------------------
	LightningCore = {
		Id = "LightningCore", DisplayName = "Lightning Core", Rarity = "Uncommon",
		Health = 18, Reward = 16, RewardPerHit = 2,
		RespawnTime = 6, Weight = 70, SizeScale = 1.0,
	},
	TempestCore = {
		Id = "TempestCore", DisplayName = "Tempest Core", Rarity = "Epic",
		Health = 65, Reward = 85, RewardPerHit = 5,
		RespawnTime = 20, Weight = 30, SizeScale = 1.6,
	},
	StormSurge = {
		Id = "StormSurge", DisplayName = "Storm Surge", Rarity = "Boss",
		Health = 900, Reward = 1500, RewardPerHit = 8,
		RespawnTime = 600, Weight = 0, SizeScale = 2.2,
		IsEventNode = true, EventDurationActive = 90, EventCooldown = 600,
	},

	-- Void -----------------------------------------------------------------
	VoidCore = {
		Id = "VoidCore", DisplayName = "Void Core", Rarity = "Rare",
		Health = 25, Reward = 20, RewardPerHit = 2,
		RespawnTime = 8, Weight = 75, SizeScale = 1.1,
	},
	AbyssCore = {
		Id = "AbyssCore", DisplayName = "Abyss Core", Rarity = "Epic",
		Health = 120, Reward = 160, RewardPerHit = 8,
		RespawnTime = 30, Weight = 25, SizeScale = 1.8,
	},
}

return NodeConfig
