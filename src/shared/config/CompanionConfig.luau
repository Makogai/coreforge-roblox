--!strict
-- CompanionConfig: rarities and companion definitions.
-- EnergyMult / CoinMult are the per-companion bonuses ADDED while equipped
-- (e.g. 0.25 = +25%). Totals compose in BoostUtil.
-- Model/Icon assets resolve via AssetConfig keys so art is swappable.

export type RarityDef = {
	Id: string,
	Order: number,
	Color: Color3,
	AnnounceGlobally: boolean, -- MessagingService server-wide shoutout
	Score: number, -- for "rarest companion" leaderboard scoring
}

export type CompanionDef = {
	Id: string,
	DisplayName: string,
	Rarity: string,
	EnergyMult: number, -- additive bonus while equipped (0.25 = +25% energy)
	CoinMult: number, -- additive bonus while equipped
	ModelAsset: string, -- AssetConfig key: Companions/<key>
	IconAsset: string, -- AssetConfig key
	PreviewYaw: number?, -- optional UI viewport yaw override, in degrees
	FollowYaw: number?, -- optional equipped-world yaw offset, in degrees
	ModelScale: number?, -- optional model scale for UI previews and equipped pets
	Tradable: boolean,
}

local Rarities: { [string]: RarityDef } = {
	Common = { Id = "Common", Order = 1, Color = Color3.fromRGB(180, 180, 180), AnnounceGlobally = false, Score = 1 },
	Uncommon = { Id = "Uncommon", Order = 2, Color = Color3.fromRGB(110, 220, 110), AnnounceGlobally = false, Score = 5 },
	Rare = { Id = "Rare", Order = 3, Color = Color3.fromRGB(90, 150, 255), AnnounceGlobally = false, Score = 25 },
	Epic = { Id = "Epic", Order = 4, Color = Color3.fromRGB(190, 100, 255), AnnounceGlobally = false, Score = 125 },
	Legendary = { Id = "Legendary", Order = 5, Color = Color3.fromRGB(255, 180, 60), AnnounceGlobally = false, Score = 800 },
	Mythic = { Id = "Mythic", Order = 6, Color = Color3.fromRGB(255, 90, 90), AnnounceGlobally = true, Score = 6000 },
	Secret = { Id = "Secret", Order = 7, Color = Color3.fromRGB(30, 30, 40), AnnounceGlobally = true, Score = 50000 },
}

-- Shiny evolution (future extension -- data model already supports .Shiny):
local ShinyMultBonus = 1.5 -- shiny companions get 1.5x their stat bonuses

local Companions: { [string]: CompanionDef } = {
	-- Starter Egg pool -------------------------------------------------------
	SparkPup = { Id = "SparkPup", DisplayName = "Spark Pup", Rarity = "Common", EnergyMult = 0.10, CoinMult = 0.05, ModelAsset = "SparkPup", IconAsset = "SparkPup", PreviewYaw = 180, Tradable = true },
	PebbleTot = { Id = "PebbleTot", DisplayName = "Pebble Tot", Rarity = "Common", EnergyMult = 0.05, CoinMult = 0.10, ModelAsset = "PebbleTot", IconAsset = "PebbleTot", PreviewYaw = 180, Tradable = true },
	LeafWisp = { Id = "LeafWisp", DisplayName = "Leaf Wisp", Rarity = "Uncommon", EnergyMult = 0.18, CoinMult = 0.10, ModelAsset = "LeafWisp", IconAsset = "LeafWisp", PreviewYaw = 180, Tradable = true },
	CrystalKit = { Id = "CrystalKit", DisplayName = "Crystal Kit", Rarity = "Rare", EnergyMult = 0.30, CoinMult = 0.20, ModelAsset = "CrystalKit", IconAsset = "CrystalKit",PreviewYaw = 180, Tradable = true },
	AuroraFox = { Id = "AuroraFox", DisplayName = "Aurora Fox", Rarity = "Legendary", EnergyMult = 0.90, CoinMult = 0.70, ModelAsset = "AuroraFox", IconAsset = "AuroraFox",PreviewYaw = 180, Tradable = true, ModelScale = 1.25 },

	-- Ember Egg pool ---------------------------------------------------------
	CinderMouse = { Id = "CinderMouse", DisplayName = "Cinder Mouse", Rarity = "Common", EnergyMult = 0.15, CoinMult = 0.08, ModelAsset = "CinderMouse", IconAsset = "CinderMouse", Tradable = true },
	AshHound = { Id = "AshHound", DisplayName = "Ash Hound", Rarity = "Uncommon", EnergyMult = 0.25, CoinMult = 0.15, ModelAsset = "AshHound", IconAsset = "AshHound", Tradable = true },
	MagmaTurtle = { Id = "MagmaTurtle", DisplayName = "Magma Turtle", Rarity = "Rare", EnergyMult = 0.35, CoinMult = 0.35, ModelAsset = "MagmaTurtle", IconAsset = "MagmaTurtle", Tradable = true },
	BlazePhoenix = { Id = "BlazePhoenix", DisplayName = "Blaze Phoenix", Rarity = "Epic", EnergyMult = 0.60, CoinMult = 0.45, ModelAsset = "BlazePhoenix", IconAsset = "BlazePhoenix", Tradable = true },
	InfernoDrake = { Id = "InfernoDrake", DisplayName = "Inferno Drake", Rarity = "Mythic", EnergyMult = 2.0, CoinMult = 1.6, ModelAsset = "InfernoDrake", IconAsset = "InfernoDrake", Tradable = true },

	-- Frost Egg pool ---------------------------------------------------------
	SnowBun = { Id = "SnowBun", DisplayName = "Snow Bun", Rarity = "Common", EnergyMult = 0.20, CoinMult = 0.10, ModelAsset = "SnowBun", IconAsset = "SnowBun", Tradable = true },
	FrostOwl = { Id = "FrostOwl", DisplayName = "Frost Owl", Rarity = "Uncommon", EnergyMult = 0.30, CoinMult = 0.20, ModelAsset = "FrostOwl", IconAsset = "FrostOwl", Tradable = true },
	GlacierBear = { Id = "GlacierBear", DisplayName = "Glacier Bear", Rarity = "Rare", EnergyMult = 0.45, CoinMult = 0.40, ModelAsset = "GlacierBear", IconAsset = "GlacierBear", Tradable = true },
	CrystalStag = { Id = "CrystalStag", DisplayName = "Crystal Stag", Rarity = "Epic", EnergyMult = 0.75, CoinMult = 0.60, ModelAsset = "CrystalStag", IconAsset = "CrystalStag", Tradable = true },
	PolarSpirit = { Id = "PolarSpirit", DisplayName = "Polar Spirit", Rarity = "Legendary", EnergyMult = 1.20, CoinMult = 1.00, ModelAsset = "PolarSpirit", IconAsset = "PolarSpirit", Tradable = true },

	-- Storm Egg pool ---------------------------------------------------------
	StaticSprite = { Id = "StaticSprite", DisplayName = "Static Sprite", Rarity = "Uncommon", EnergyMult = 0.40, CoinMult = 0.25, ModelAsset = "StaticSprite", IconAsset = "StaticSprite", Tradable = true },
	ThunderCat = { Id = "ThunderCat", DisplayName = "Thunder Cat", Rarity = "Rare", EnergyMult = 0.60, CoinMult = 0.45, ModelAsset = "ThunderCat", IconAsset = "ThunderCat", Tradable = true },
	VoltGriffin = { Id = "VoltGriffin", DisplayName = "Volt Griffin", Rarity = "Epic", EnergyMult = 0.90, CoinMult = 0.75, ModelAsset = "VoltGriffin", IconAsset = "VoltGriffin", Tradable = true },
	TempestRoc = { Id = "TempestRoc", DisplayName = "Tempest Roc", Rarity = "Legendary", EnergyMult = 1.50, CoinMult = 1.30, ModelAsset = "TempestRoc", IconAsset = "TempestRoc", Tradable = true },
	StormTitan = { Id = "StormTitan", DisplayName = "Storm Titan", Rarity = "Mythic", EnergyMult = 3.0, CoinMult = 2.5, ModelAsset = "StormTitan", IconAsset = "StormTitan", Tradable = true },

	-- Void Egg pool ----------------------------------------------------------
	ShadeImp = { Id = "ShadeImp", DisplayName = "Shade Imp", Rarity = "Rare", EnergyMult = 0.80, CoinMult = 0.60, ModelAsset = "ShadeImp", IconAsset = "ShadeImp", Tradable = true },
	NullWraith = { Id = "NullWraith", DisplayName = "Null Wraith", Rarity = "Epic", EnergyMult = 1.20, CoinMult = 1.00, ModelAsset = "NullWraith", IconAsset = "NullWraith", Tradable = true },
	EchoLeviathan = { Id = "EchoLeviathan", DisplayName = "Echo Leviathan", Rarity = "Legendary", EnergyMult = 2.00, CoinMult = 1.80, ModelAsset = "EchoLeviathan", IconAsset = "EchoLeviathan", Tradable = true },
	VoidSovereign = { Id = "VoidSovereign", DisplayName = "Void Sovereign", Rarity = "Mythic", EnergyMult = 4.0, CoinMult = 3.5, ModelAsset = "VoidSovereign", IconAsset = "VoidSovereign", Tradable = true },
	THE_CORE = { Id = "THE_CORE", DisplayName = "T H E  C O R E", Rarity = "Secret", EnergyMult = 8.0, CoinMult = 8.0, ModelAsset = "TheCore", IconAsset = "TheCore", Tradable = true },
}

-- ===== Leveling & Grades ====================================================
-- Every companion levels up from mining XP while EQUIPPED, and every hatch
-- rolls a GRADE (E worst → S best) that multiplies the pet's base stats.
-- Final stat = base × Grade.StatMult × (1 + (Level-1) × LevelBonusPerLevel)
-- (× ShinyMultBonus if shiny). Composed in BoostUtil.CompanionBonus.

export type GradeDef = {
	Id: string,
	Order: number,
	Chance: number, -- weighted roll at hatch
	StatMult: number,
}

local Grades: { [string]: GradeDef } = {
	E = { Id = "E", Order = 1, Chance = 35, StatMult = 1.0 },
	D = { Id = "D", Order = 2, Chance = 25, StatMult = 1.1 },
	C = { Id = "C", Order = 3, Chance = 18, StatMult = 1.25 },
	B = { Id = "B", Order = 4, Chance = 12, StatMult = 1.45 },
	A = { Id = "A", Order = 5, Chance = 7, StatMult = 1.7 },
	S = { Id = "S", Order = 6, Chance = 3, StatMult = 2.0 },
}

return {
	Rarities = Rarities,
	Companions = Companions,
	ShinyMultBonus = ShinyMultBonus,
	MaxStoredCompanions = 200, -- inventory cap

	-- leveling
	MaxLevel = 25,
	LevelBonusPerLevel = 0.02, -- +2% of base stats per level above 1
	XpPerEnergy = 1, -- mining energy -> pet XP (split across equipped pets)
	XpForLevel = function(level: number): number
		return math.floor(50 * level ^ 1.6) -- XP needed to go level -> level+1
	end,

	-- grades
	Grades = Grades,
	GradeOrder = { "E", "D", "C", "B", "A", "S" },
}
