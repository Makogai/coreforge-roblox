--!strict
-- AssetConfig: THE asset registry. Every model, icon, sound, particle and
-- animation resolves through here -- never hardcode asset ids in services or UI.
--
-- Two resolution modes per entry:
--   Model = "Zones/EmberIsland"  -> looks up ReplicatedStorage/Assets/<path>
--                                    (drop real models there via Studio/Rojo)
--   Id = "rbxassetid://123"      -> direct asset id (icons, sounds, animations)
--
-- If a Model path is missing at runtime, WorldService/clients build a
-- placeholder primitive using the Placeholder table (color/shape/size).
-- This means the game RUNS with zero uploaded assets, and every asset is
-- individually replaceable later without touching code.

export type ModelEntry = {
	Model: string?, -- path under ReplicatedStorage/Assets
	Placeholder: {
		Shape: string, -- "Ball" | "Block" | "Cylinder" | "Crystal"
		Color: Color3,
		Size: Vector3,
		Material: string, -- Enum.Material name
		Glow: boolean?,
	}?,
}

local AssetConfig = {
	-- ===== Nodes (mining crystals) ==========================================
	Nodes = {
		BasicCore = { Model = "Nodes/BasicCore", Placeholder = { Shape = "Crystal", Color = Color3.fromRGB(90, 220, 130), Size = Vector3.new(4, 6, 4), Material = "Neon", Glow = true } },
		ChargedCore = { Model = "Nodes/ChargedCore", Placeholder = { Shape = "Crystal", Color = Color3.fromRGB(60, 255, 170), Size = Vector3.new(5, 7, 5), Material = "Neon", Glow = true } },
		FireCore = { Model = "Nodes/FireCore", Placeholder = { Shape = "Crystal", Color = Color3.fromRGB(255, 120, 60), Size = Vector3.new(4, 6, 4), Material = "Neon", Glow = true } },
		MagmaCore = { Model = "Nodes/MagmaCore", Placeholder = { Shape = "Crystal", Color = Color3.fromRGB(255, 70, 30), Size = Vector3.new(5, 8, 5), Material = "Neon", Glow = true } },
		EmberBoss = { Model = "Nodes/EmberBoss", Placeholder = { Shape = "Ball", Color = Color3.fromRGB(255, 40, 20), Size = Vector3.new(10, 10, 10), Material = "Neon", Glow = true } },
		IceCore = { Model = "Nodes/IceCore", Placeholder = { Shape = "Crystal", Color = Color3.fromRGB(150, 210, 255), Size = Vector3.new(4, 6, 4), Material = "Glass", Glow = true } },
		GlacialCore = { Model = "Nodes/GlacialCore", Placeholder = { Shape = "Crystal", Color = Color3.fromRGB(90, 170, 255), Size = Vector3.new(5, 8, 5), Material = "Glass", Glow = true } },
		LightningCore = { Model = "Nodes/LightningCore", Placeholder = { Shape = "Crystal", Color = Color3.fromRGB(255, 235, 100), Size = Vector3.new(4, 7, 4), Material = "Neon", Glow = true } },
		TempestCore = { Model = "Nodes/TempestCore", Placeholder = { Shape = "Crystal", Color = Color3.fromRGB(255, 255, 140), Size = Vector3.new(5, 9, 5), Material = "Neon", Glow = true } },
		StormSurge = { Model = "Nodes/StormSurge", Placeholder = { Shape = "Ball", Color = Color3.fromRGB(200, 220, 255), Size = Vector3.new(9, 9, 9), Material = "Neon", Glow = true } },
		VoidCore = { Model = "Nodes/VoidCore", Placeholder = { Shape = "Crystal", Color = Color3.fromRGB(140, 70, 220), Size = Vector3.new(4, 7, 4), Material = "Neon", Glow = true } },
		AbyssCore = { Model = "Nodes/AbyssCore", Placeholder = { Shape = "Crystal", Color = Color3.fromRGB(90, 30, 160), Size = Vector3.new(6, 9, 6), Material = "Neon", Glow = true } },
	},

	-- ===== Zone dressing =====================================================
	Zones = {
		StarterIsland = { Model = "Zones/StarterIsland" }, -- island terrain override (optional)
		EmberIsland = { Model = "Zones/EmberIsland" },
		FrostIsland = { Model = "Zones/FrostIsland" },
		StormIsland = { Model = "Zones/StormIsland" },
		VoidIsland = { Model = "Zones/VoidIsland" },
	},

	-- ===== Eggs ==============================================================
	Eggs = {
		StarterEgg = { Model = "Eggs/StarterEgg", Placeholder = { Shape = "Ball", Color = Color3.fromRGB(240, 240, 220), Size = Vector3.new(3, 4, 3), Material = "SmoothPlastic" } },
		EmberEgg = { Model = "Eggs/EmberEgg", Placeholder = { Shape = "Ball", Color = Color3.fromRGB(240, 130, 80), Size = Vector3.new(3, 4, 3), Material = "SmoothPlastic" } },
		FrostEgg = { Model = "Eggs/FrostEgg", Placeholder = { Shape = "Ball", Color = Color3.fromRGB(160, 210, 250), Size = Vector3.new(3, 4, 3), Material = "SmoothPlastic" } },
		StormEgg = { Model = "Eggs/StormEgg", Placeholder = { Shape = "Ball", Color = Color3.fromRGB(250, 240, 140), Size = Vector3.new(3, 4, 3), Material = "SmoothPlastic" } },
		VoidEgg = { Model = "Eggs/VoidEgg", Placeholder = { Shape = "Ball", Color = Color3.fromRGB(120, 70, 190), Size = Vector3.new(3, 4, 3), Material = "SmoothPlastic" } },
		RoyalEgg = { Model = "Eggs/RoyalEgg", Placeholder = { Shape = "Ball", Color = Color3.fromRGB(255, 215, 0), Size = Vector3.new(3, 4, 3), Material = "Metal" } },
	},

	-- ===== Companions ========================================================
	-- Placeholder: colored balls sized by rarity; replace Model paths with real
	-- pet models (Creator Store or custom) as they're made.
	Companions = {}, -- filled below programmatically for placeholders

	-- ===== Pickaxes ==========================================================
	-- Placeholder: a simple "handle + head" is faked with one elongated part;
	-- drop real models into ReplicatedStorage/Assets/Pickaxes/<key> to replace.
	Pickaxes = {
		Wooden = { Model = "Pickaxes/Wooden", Placeholder = { Shape = "Block", Color = Color3.fromRGB(140, 100, 60), Size = Vector3.new(0.5, 3.2, 0.5), Material = "Wood" } },
		Stone = { Model = "Pickaxes/Stone", Placeholder = { Shape = "Block", Color = Color3.fromRGB(130, 130, 135), Size = Vector3.new(0.5, 3.2, 0.5), Material = "Slate" } },
		Iron = { Model = "Pickaxes/Iron", Placeholder = { Shape = "Block", Color = Color3.fromRGB(180, 185, 195), Size = Vector3.new(0.5, 3.2, 0.5), Material = "Metal" } },
		Golden = { Model = "Pickaxes/Golden", Placeholder = { Shape = "Block", Color = Color3.fromRGB(255, 200, 60), Size = Vector3.new(0.5, 3.2, 0.5), Material = "Metal", Glow = true } },
		Crystal = { Model = "Pickaxes/Crystal", Placeholder = { Shape = "Block", Color = Color3.fromRGB(120, 220, 255), Size = Vector3.new(0.5, 3.2, 0.5), Material = "Glass", Glow = true } },
		Ember = { Model = "Pickaxes/Ember", Placeholder = { Shape = "Block", Color = Color3.fromRGB(255, 110, 60), Size = Vector3.new(0.5, 3.2, 0.5), Material = "Neon", Glow = true } },
		Frost = { Model = "Pickaxes/Frost", Placeholder = { Shape = "Block", Color = Color3.fromRGB(150, 210, 255), Size = Vector3.new(0.5, 3.2, 0.5), Material = "Ice", Glow = true } },
		Void = { Model = "Pickaxes/Void", Placeholder = { Shape = "Block", Color = Color3.fromRGB(150, 90, 220), Size = Vector3.new(0.5, 3.2, 0.5), Material = "Neon", Glow = true } },
	},

	-- ===== Stations ==========================================================
	Stations = {
		SellStation = { Model = "Zones/SellStation", Placeholder = { Shape = "Block", Color = Color3.fromRGB(255, 200, 60), Size = Vector3.new(8, 6, 8), Material = "Metal", Glow = true } },
		UpgradeNPC = { Model = "Zones/UpgradeNPC", Placeholder = { Shape = "Block", Color = Color3.fromRGB(120, 160, 255), Size = Vector3.new(4, 7, 4), Material = "SmoothPlastic" } },
		PickaxeStand = { Model = "Zones/PickaxeStand", Placeholder = { Shape = "Block", Color = Color3.fromRGB(255, 140, 70), Size = Vector3.new(5, 7, 3), Material = "Metal", Glow = true } },
		AscensionPortal = { Model = "Zones/AscensionPortal", Placeholder = { Shape = "Cylinder", Color = Color3.fromRGB(200, 100, 255), Size = Vector3.new(1, 12, 12), Material = "ForceField", Glow = true } },
		ZonePortal = { Model = "Zones/ZonePortal", Placeholder = { Shape = "Cylinder", Color = Color3.fromRGB(100, 220, 255), Size = Vector3.new(1, 10, 10), Material = "ForceField", Glow = true } },
	},

	-- ===== UI icons ==========================================================
	-- ██ PLACEHOLDER icon ids -- replace with uploaded ImageAssets ██
	Icons = {
		Shop = "rbxassetid://0",
		Upgrades = "rbxassetid://0",
		Companions = "rbxassetid://0",
		Quests = "rbxassetid://0",
		Daily = "rbxassetid://0",
		Zones = "rbxassetid://0",
		Trade = "rbxassetid://0",
		Gifts = "rbxassetid://0",
		Settings = "rbxassetid://0",
		Close = "rbxassetid://0",
	},

	-- ===== Sounds ============================================================
	-- PASTE SOUND IDS HERE. Use "rbxassetid://123456789".
	-- Volume is 0-1. PlaybackSpeed is optional. Leave Id as rbxassetid://0 to skip.
	Sounds = {
		MineHit = { Id = "rbxassetid://87668602821268", Volume = 0.8, Positional = false }, -- stone hit
		NodeBreak = { Id = "rbxassetid://135076986499326", Volume = 0.8, Positional = false },
		Sell = { Id = "rbxassetid://9113651695", Volume = 0.6 }, -- coins (placeholder)
		Purchase = { Id = "rbxassetid://9113651695", Volume = 0.6 },
		UIOpen = { Id = "rbxassetid://9113652775", Volume = 0.25 },
		UIClose = { Id = "rbxassetid://9113652775", Volume = 0.2, PlaybackSpeed = 0.9 },
		UIClick = { Id = "rbxassetid://139719503904449", Volume = 0.8, PlaybackSpeed = 1.2 },
		HatchStart = { Id = "rbxassetid://9114065882", Volume = 0.6 },
		HatchReveal = { Id = "rbxassetid://9114065882", Volume = 0.8 },
		PetEquip = { Id = "rbxassetid://9114065882", Volume = 0.8, PlaybackSpeed = 1.15 },
		PetDelete = { Id = "rbxassetid://9113652775", Volume = 0.35, PlaybackSpeed = 0.8 },
		QuestComplete = { Id = "rbxassetid://9114065882", Volume = 0.7 },
		Error = { Id = "rbxassetid://9113652775", Volume = 0.5 },
		Notify = { Id = "rbxassetid://9114065882", Volume = 0.4 },
		ZoneTravel = { Id = "rbxassetid://9114065882", Volume = 0.55 },
		Ascend = { Id = "rbxassetid://9114065882", Volume = 1.0 },
	},

	-- ===== Background music ==================================================
	-- ██ PASTE YOUR MUSIC IDS HERE ██ MusicController loops through them (2D,
	-- non-positional). Leave the list empty to disable music. Volume 0-1.
	Music = {
		Volume = 0.1,
		Tracks = {
			"rbxassetid://135055193420375",
			"rbxassetid://116422145091046",
			"rbxassetid://116559173414570",
		},
	},

	-- ===== VFX hooks =========================================================
	-- Names of ParticleEmitter templates under ReplicatedStorage/Assets/VFX.
	-- If missing, clients skip the effect gracefully.
	VFX = {
		MineHit = "VFX/MineHit",
		NodeBreak = "VFX/NodeBreak",
		HatchBurst = "VFX/HatchBurst",
		AscendBeam = "VFX/AscendBeam",
		VIPAura = "VFX/VIPAura",
	},

	-- ===== Animations ========================================================
	-- ██ PLACEHOLDER animation ids -- upload swing/hatch animations and paste ██
	Animations = {
		MineSwing = "rbxassetid://0",
		HatchCelebrate = "rbxassetid://0",
	},
}

-- Programmatic companion placeholders (colored ball per companion).
local CompanionConfig = require(script.Parent.CompanionConfig)
for id, def in CompanionConfig.Companions do
	local rarity = CompanionConfig.Rarities[def.Rarity]
	AssetConfig.Companions[id] = {
		Model = "Companions/" .. def.ModelAsset,
		Placeholder = {
			Shape = "Ball",
			Color = rarity and rarity.Color or Color3.fromRGB(200, 200, 200),
			Size = Vector3.new(2, 2, 2),
			Material = "SmoothPlastic",
			Glow = rarity ~= nil and rarity.Order >= 5,
		},
	}
end

return AssetConfig
