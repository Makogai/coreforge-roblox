--!strict
-- AuraService: a rank-colored particle aura around each player that grows denser
-- with rank tier. Uses a built-in particle texture (ZERO uploaded assets); a
-- rank can override with a pasteable VFX template via RankConfig.Aura (a
-- ParticleEmitter or Model under ReplicatedStorage/Assets/VFX).
--
-- HOW TO USE:
--   * Do nothing -> every player tier 2+ gets a procedural aura in their rank
--     color, denser at higher ranks.
--   * For a custom aura on a rank: build a ParticleEmitter (or a Model of
--     emitters) in Studio, save it under assets/VFX/<Name> (Rojo mounts it to
--     ReplicatedStorage/Assets/VFX), then set that rank's `Aura = "VFX/<Name>"`
--     in the Auras table in RankConfig. The template is cloned onto the player's
--     HumanoidRootPart whenever their rank matches.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RankConfig = require(Shared.config.RankConfig)

local AuraService = {}
local Services: any

local AURA_NAME = "RankAura"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

local function findTemplate(name: string?): Instance?
	if not name or name == "" then
		return nil
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local vfx = assets and assets:FindFirstChild("VFX")
	local leaf = name:match("([^/]+)$")
	return (vfx and leaf and vfx:FindFirstChild(leaf)) or nil
end

local function clearAura(hrp: BasePart)
	local existing = hrp:FindFirstChild(AURA_NAME)
	if existing then
		existing:Destroy()
	end
end

local function buildProceduralAura(hrp: BasePart, color: Color3, tier: number)
	local attachment = Instance.new("Attachment")
	attachment.Name = AURA_NAME
	attachment.Position = Vector3.new(0, -2.2, 0) -- near the feet
	attachment.Parent = hrp

	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SPARKLE
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.6
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.8, 1.3)
	emitter.Rate = 5 + tier * 4 -- denser aura at higher rank
	emitter.Speed = NumberRange.new(2, 3.5)
	emitter.SpreadAngle = Vector2.new(18, 18)
	emitter.Acceleration = Vector3.new(0, 3.5, 0) -- rise
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-40, 40)
	emitter.Parent = attachment
end

local function apply(player: Player)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	clearAura(hrp)

	local tierAttr = player:GetAttribute("RankTier")
	local tier = if type(tierAttr) == "number" then tierAttr else 1
	local rank = RankConfig.Ranks[tier] or RankConfig.Ranks[1]
	if tier < 2 then
		return -- base rank: no aura (it's a reward for ranking up)
	end

	local template = findTemplate(rank.Aura)
	if template then
		local clone = template:Clone()
		clone.Name = AURA_NAME
		clone.Parent = hrp
		return
	end
	buildProceduralAura(hrp, rank.Color, tier)
end

function AuraService:Init(services)
	Services = services
end

function AuraService:Start()
	Services.PlayerDataService.ProfileLoaded:Connect(function(player: Player)
		apply(player)
		player:GetAttributeChangedSignal("RankTier"):Connect(function()
			apply(player)
		end)
		player.CharacterAdded:Connect(function()
			task.wait(0.4) -- let the HumanoidRootPart exist
			apply(player)
		end)
	end)
end

return AuraService
