--!strict
-- AssetResolver: turns AssetConfig entries into Instances.
-- 1. If a real model exists at ReplicatedStorage/Assets/<Model path>, clone it.
-- 2. Otherwise build a placeholder primitive from the Placeholder spec.
-- Works on server (world building) and client (pet models, hatch previews).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetResolver = {}

local function findAsset(path: string?): Instance?
	if not path then
		return nil
	end
	local current: Instance? = ReplicatedStorage:FindFirstChild("Assets")
	for segment in path:gmatch("[^/]+") do
		if not current then
			return nil
		end
		current = current:FindFirstChild(segment)
	end
	return current
end

local function buildPlaceholder(spec: any): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.Color = spec.Color
	part.Size = spec.Size
	part.Material = (Enum.Material :: any)[spec.Material] or Enum.Material.SmoothPlastic

	if spec.Shape == "Ball" then
		part.Shape = Enum.PartType.Ball
	elseif spec.Shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	elseif spec.Shape == "Crystal" then
		-- placeholder "crystal": a block rotated on two axes reads as a gem
		part.Shape = Enum.PartType.Block
		part.CFrame = CFrame.Angles(math.rad(45), math.rad(30), math.rad(45))
	end

	if spec.Glow then
		local light = Instance.new("PointLight")
		light.Color = spec.Color
		light.Range = 12
		light.Brightness = 1.5
		light.Parent = part
	end
	return part
end

-- Returns a Model or BasePart ready to position/parent, or nil when the entry
-- has neither a present model nor a placeholder spec (caller should skip).
function AssetResolver.Resolve(entry: any): Instance?
	if not entry then
		return nil
	end
	local asset = findAsset(entry.Model)
	if asset then
		return asset:Clone()
	end
	if entry.Placeholder then
		return buildPlaceholder(entry.Placeholder)
	end
	return nil
end

-- Position an instance (Model or BasePart) so its bottom sits at `position`.
-- Model rotation from the asset file is preserved (only position changes).
function AssetResolver.PlaceAt(instance: Instance, position: Vector3)
	if instance:IsA("Model") then
		local pivot = instance:GetPivot()
		local rotation = pivot - pivot.Position
		local bbCF, bbSize = instance:GetBoundingBox()
		local bottomCenter = bbCF.Position - Vector3.new(0, bbSize.Y / 2, 0)
		local pivotOffset = pivot.Position - bottomCenter
		instance:PivotTo(CFrame.new(position + pivotOffset) * rotation)
	elseif instance:IsA("BasePart") then
		local rotation = instance.CFrame - instance.CFrame.Position
		instance.CFrame = CFrame.new(position + Vector3.new(0, instance.Size.Y / 2, 0)) * rotation
	end
end

return AssetResolver
