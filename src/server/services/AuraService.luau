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
	local ring = hrp:FindFirstChild(AURA_NAME .. "_Ring")
	if ring then
		ring:Destroy()
	end
end

local function buildProceduralAura(hrp: BasePart, color: Color3, tier: number)
	local attachment = Instance.new("Attachment")
	attachment.Name = AURA_NAME
	attachment.Position = Vector3.new(0, -1.4, 0) -- lower torso, so motes rise past the body
	attachment.Parent = hrp

	-- 1) big glowing motes that rise AROUND the whole character (wide spread)
	local motes = Instance.new("ParticleEmitter")
	motes.Name = "Motes"
	motes.Texture = SPARKLE
	motes.Color = ColorSequence.new(color)
	motes.LightEmission = 0.9
	motes.LightInfluence = 0
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, 2.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	motes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	motes.Lifetime = NumberRange.new(1.1, 1.7)
	motes.Rate = 22 + tier * 8 -- lots of particles; denser at higher rank
	motes.Speed = NumberRange.new(3, 5)
	motes.SpreadAngle = Vector2.new(60, 60) -- wide cone -> surrounds the body
	motes.Acceleration = Vector3.new(0, 6, 0)
	motes.Rotation = NumberRange.new(0, 360)
	motes.RotSpeed = NumberRange.new(-80, 80)
	motes.EmissionDirection = Enum.NormalId.Top
	motes.Parent = attachment

	-- 2) a bright swirling ring low on the body for a grounded "aura" read
	local ring = Instance.new("Attachment")
	ring.Name = AURA_NAME .. "_Ring"
	ring.Position = Vector3.new(0, -2.6, 0)
	ring.Parent = hrp
	local ringEmitter = Instance.new("ParticleEmitter")
	ringEmitter.Name = "Ring"
	ringEmitter.Texture = SPARKLE
	ringEmitter.Color = ColorSequence.new(color)
	ringEmitter.LightEmission = 1
	ringEmitter.LightInfluence = 0
	ringEmitter.Size = NumberSequence.new(1.6, 0.2)
	ringEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	ringEmitter.Lifetime = NumberRange.new(0.7, 1.0)
	ringEmitter.Rate = 18 + tier * 6
	ringEmitter.Speed = NumberRange.new(3.5, 5)
	ringEmitter.SpreadAngle = Vector2.new(180, 8) -- flat disc that fans outward
	ringEmitter.Acceleration = Vector3.new(0, 1, 0)
	ringEmitter.Parent = ring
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
