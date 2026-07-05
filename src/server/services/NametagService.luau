--!strict
-- NametagService: the overhead identity banner above every player.
-- Two-line design:
--   line 1: rank-colored TITLE pill (from RankConfig via the RankTier
--           attribute set by RankService) + inline 👑 VIP + ✦ ascensions
--   line 2: the player's DisplayName
-- The engine's own overhead name is suppressed (DisplayDistanceType.None --
-- note this also hides the default health bar, fine for a simulator).
-- ChatTagController reads the same attributes for chat prefixes.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RankConfig = require(Shared.config.RankConfig)

local NametagService = {}
local Services: any

local VIP_COLOR = Color3.fromRGB(255, 200, 60)
local NAME_COLOR = Color3.fromRGB(245, 247, 252)
local PILL_TEXT = Color3.fromRGB(10, 14, 24)

-- The ascension badge EVOLVES with count: the shape morphs and the color/glow
-- escalate. Corner is a scale (1 = circle, 0 = square); Rotation 45 = diamond.
-- A true pentagon/hexagon/star needs an image -- paste those in ASC_SHAPE_IMAGES
-- (index into this list) and they override the code shape for that tier.
local ASC_TIERS = {
	{ Min = 1, Corner = 1.0, Rotation = 0, Color = Color3.fromRGB(255, 205, 70), Glow = false }, -- circle, gold
	{ Min = 3, Corner = 0.35, Rotation = 0, Color = Color3.fromRGB(255, 172, 60), Glow = false }, -- squircle, amber
	{ Min = 5, Corner = 0.12, Rotation = 0, Color = Color3.fromRGB(255, 132, 52), Glow = false }, -- square, orange
	{ Min = 10, Corner = 0.12, Rotation = 45, Color = Color3.fromRGB(255, 92, 72), Glow = true }, -- diamond, red
	{ Min = 25, Corner = 0.12, Rotation = 45, Color = Color3.fromRGB(196, 110, 255), Glow = true }, -- diamond, purple
	{ Min = 50, Corner = 0.22, Rotation = 0, Color = Color3.fromRGB(90, 232, 255), Glow = true }, -- rounded, cyan
}

-- ██ optional pasteable shape graphics per tier (index into ASC_TIERS above) ██
-- e.g. a pentagon/hexagon/star PNG for high tiers. Empty = the code shape.
local ASC_SHAPE_IMAGES: { [number]: string } = {
	-- [4] = "rbxassetid://0", -- shown at 10+ ascensions
	-- [5] = "rbxassetid://0", -- 25+
	-- [6] = "rbxassetid://0", -- 50+
}

type AscTier = { Min: number, Corner: number, Rotation: number, Color: Color3, Glow: boolean }

local function ascTierFor(count: number): (number, AscTier)
	local index = 1
	for i, t in ASC_TIERS do
		if count >= t.Min then
			index = i
		end
	end
	return index, ASC_TIERS[index]
end

-- When true, the ascension badge takes the color of the EQUIPPED TITLE (so it
-- "pops off" to match the title you're flexing); the SHAPE still evolves with
-- count. Set false to color it purely by ascension count (ASC_TIERS).
local ASC_COLOR_BY_TITLE = true

-- the DISPLAYED rank = equipped title (EquippedTitleTier) if set, else earned.
local function rankFor(player: Player): RankConfig.RankDef
	local tier = player:GetAttribute("EquippedTitleTier") or player:GetAttribute("RankTier")
	local ranks = RankConfig.Ranks
	if type(tier) == "number" and ranks[tier] then
		return ranks[tier]
	end
	return ranks[1]
end

local function buildTag(head: BasePart): BillboardGui
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "RankTag"
	billboard.Size = UDim2.fromOffset(340, 78)
	billboard.StudsOffset = Vector3.new(0, 3.5, 0)
	billboard.MaxDistance = 120
	billboard.LightInfluence = 0
	billboard.ResetOnSpawn = false

	-- line 1: [⭐N] [ TITLE PILL / IMAGE ] [👑]  (auto-centered row)
	local topRow = Instance.new("Frame")
	topRow.Name = "TopRow"
	topRow.BackgroundTransparency = 1
	topRow.Size = UDim2.new(1, 0, 0, 38)
	topRow.Parent = billboard
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = topRow

	-- ascension badge: an EVOLVING shape (circle -> squircle -> square -> diamond,
	-- color + glow escalating with count). The number stays upright on top of the
	-- shape, which may rotate. See ASC_TIERS.
	local ascBadge = Instance.new("Frame")
	ascBadge.Name = "Asc"
	ascBadge.BackgroundTransparency = 1
	ascBadge.Size = UDim2.fromOffset(30, 30)
	ascBadge.Visible = false
	ascBadge.LayoutOrder = 1
	ascBadge.Parent = topRow

	local ascGlow = Instance.new("Frame")
	ascGlow.Name = "Glow"
	ascGlow.AnchorPoint = Vector2.new(0.5, 0.5)
	ascGlow.Position = UDim2.fromScale(0.5, 0.5)
	ascGlow.Size = UDim2.fromScale(1.5, 1.5)
	ascGlow.BackgroundColor3 = VIP_COLOR
	ascGlow.BackgroundTransparency = 0.6
	ascGlow.BorderSizePixel = 0
	ascGlow.ZIndex = 1
	ascGlow.Visible = false
	local ascGlowCorner = Instance.new("UICorner")
	ascGlowCorner.CornerRadius = UDim.new(1, 0)
	ascGlowCorner.Parent = ascGlow
	ascGlow.Parent = ascBadge

	local ascShape = Instance.new("Frame")
	ascShape.Name = "Shape"
	ascShape.AnchorPoint = Vector2.new(0.5, 0.5)
	ascShape.Position = UDim2.fromScale(0.5, 0.5)
	ascShape.Size = UDim2.fromScale(1, 1)
	ascShape.BackgroundColor3 = VIP_COLOR
	ascShape.BorderSizePixel = 0
	ascShape.ZIndex = 2
	local ascShapeCorner = Instance.new("UICorner")
	ascShapeCorner.Name = "ShapeCorner"
	ascShapeCorner.CornerRadius = UDim.new(1, 0)
	ascShapeCorner.Parent = ascShape
	local ascStroke = Instance.new("UIStroke")
	ascStroke.Color = PILL_TEXT
	ascStroke.Thickness = 2
	ascStroke.Transparency = 0.3
	ascStroke.Parent = ascShape
	ascShape.Parent = ascBadge

	local ascShapeImage = Instance.new("ImageLabel")
	ascShapeImage.Name = "ShapeImage"
	ascShapeImage.AnchorPoint = Vector2.new(0.5, 0.5)
	ascShapeImage.Position = UDim2.fromScale(0.5, 0.5)
	ascShapeImage.Size = UDim2.fromScale(1.2, 1.2)
	ascShapeImage.BackgroundTransparency = 1
	ascShapeImage.ScaleType = Enum.ScaleType.Fit
	ascShapeImage.ZIndex = 3
	ascShapeImage.Visible = false
	ascShapeImage.Parent = ascBadge

	local ascNumber = Instance.new("TextLabel")
	ascNumber.Name = "Number"
	ascNumber.AnchorPoint = Vector2.new(0.5, 0.5)
	ascNumber.Position = UDim2.fromScale(0.5, 0.5)
	ascNumber.Size = UDim2.fromScale(1, 1)
	ascNumber.BackgroundTransparency = 1
	ascNumber.Font = Enum.Font.FredokaOne
	ascNumber.TextSize = 15
	ascNumber.TextColor3 = PILL_TEXT
	ascNumber.Text = ""
	ascNumber.ZIndex = 4
	ascNumber.Parent = ascBadge

	-- text title pill (shown when the rank has no TitleImage)
	local pill = Instance.new("TextLabel")
	pill.Name = "TitlePill"
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Size = UDim2.fromOffset(0, 30)
	pill.Font = Enum.Font.FredokaOne
	pill.TextSize = 19
	pill.TextColor3 = Color3.new(1, 1, 1)
	pill.TextStrokeColor3 = PILL_TEXT
	pill.TextStrokeTransparency = 0.3
	pill.Text = ""
	pill.LayoutOrder = 2
	pill.Parent = topRow
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = pill
	local pillStroke = Instance.new("UIStroke")
	pillStroke.Color = PILL_TEXT
	pillStroke.Thickness = 2.5
	pillStroke.Transparency = 0.2
	pillStroke.Parent = pill
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = pill

	-- pasteable title graphic (shown when the rank HAS a TitleImage id)
	local titleImage = Instance.new("ImageLabel")
	titleImage.Name = "TitleImage"
	titleImage.BackgroundTransparency = 1
	titleImage.Size = UDim2.fromOffset(170, 56)
	titleImage.ScaleType = Enum.ScaleType.Fit
	titleImage.Visible = false
	titleImage.LayoutOrder = 2
	titleImage.Parent = topRow

	local vipLabel = Instance.new("TextLabel")
	vipLabel.Name = "Vip"
	vipLabel.BackgroundTransparency = 1
	vipLabel.AutomaticSize = Enum.AutomaticSize.X
	vipLabel.Size = UDim2.fromOffset(0, 28)
	vipLabel.Font = Enum.Font.GothamBold
	vipLabel.TextSize = 22
	vipLabel.TextColor3 = VIP_COLOR
	vipLabel.Text = ""
	vipLabel.LayoutOrder = 3
	vipLabel.Parent = topRow

	-- line 2: display name (rank-colored; gold gradient for VIP)
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "PlayerName"
	nameLabel.BackgroundTransparency = 1
	nameLabel.Size = UDim2.new(1, 0, 0, 32)
	nameLabel.Position = UDim2.fromOffset(0, 42)
	nameLabel.Font = Enum.Font.FredokaOne
	nameLabel.TextSize = 23
	nameLabel.TextColor3 = NAME_COLOR
	nameLabel.TextStrokeColor3 = PILL_TEXT
	nameLabel.TextStrokeTransparency = 0.35
	nameLabel.Text = ""
	nameLabel.Parent = billboard
	local nameGradient = Instance.new("UIGradient")
	nameGradient.Name = "VipGradient"
	nameGradient.Rotation = 90 -- top -> bottom
	nameGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 150)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(235, 158, 30)),
	})
	nameGradient.Enabled = false
	nameGradient.Parent = nameLabel

	billboard.Parent = head
	return billboard
end

local function refreshTag(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local billboard = (head:FindFirstChild("RankTag") :: BillboardGui?) or buildTag(head)
	local rank = rankFor(player)
	local tier = (player:GetAttribute("EquippedTitleTier") or player:GetAttribute("RankTier")) :: number?
	local isVip = player:GetAttribute("IsVIP") == true
	local topRow = billboard:FindFirstChild("TopRow")
	local nameLabel = billboard:FindFirstChild("PlayerName") :: TextLabel?
	if not topRow or not nameLabel then
		return
	end

	-- title: pasteable image if the rank has one, otherwise the text pill
	local pill = topRow:FindFirstChild("TitlePill") :: TextLabel
	local titleImage = topRow:FindFirstChild("TitleImage") :: ImageLabel
	local hasTitleImage = type(rank.TitleImage) == "string"
		and rank.TitleImage ~= ""
		and rank.TitleImage ~= "rbxassetid://0"
	if hasTitleImage then
		titleImage.Image = rank.TitleImage :: string
		titleImage.Visible = true
		pill.Visible = false
	else
		titleImage.Visible = false
		pill.Visible = true
		pill.Text = `{rank.Emoji} {rank.Title:upper()}`
		pill.BackgroundColor3 = rank.Color
	end

	local ascensions = player:GetAttribute("Ascensions")
	local ascBadge = topRow:FindFirstChild("Asc") :: Frame
	local hasAsc = type(ascensions) == "number" and ascensions > 0
	ascBadge.Visible = hasAsc
	if hasAsc then
		local count = ascensions :: number
		local tierIndex, ascTier = ascTierFor(count)
		local shape = ascBadge:FindFirstChild("Shape") :: Frame
		local shapeCorner = shape:FindFirstChild("ShapeCorner") :: UICorner
		local shapeImage = ascBadge:FindFirstChild("ShapeImage") :: ImageLabel
		local number = ascBadge:FindFirstChild("Number") :: TextLabel
		local glow = ascBadge:FindFirstChild("Glow") :: Frame

		-- shape/glow evolve with COUNT; color can follow the equipped TITLE
		local ascColor = if ASC_COLOR_BY_TITLE then rank.Color else ascTier.Color
		number.Text = tostring(count)
		local img = ASC_SHAPE_IMAGES[tierIndex]
		if img and img ~= "" and img ~= "rbxassetid://0" then
			shapeImage.Image = img
			shapeImage.ImageColor3 = ascColor
			shapeImage.Visible = true
			shape.Visible = false
		else
			shapeImage.Visible = false
			shape.Visible = true
			shape.BackgroundColor3 = ascColor
			shape.Rotation = ascTier.Rotation
			-- a rotated square's diagonal overflows the badge -- shrink it to fit
			shape.Size = if ascTier.Rotation ~= 0 then UDim2.fromScale(0.72, 0.72) else UDim2.fromScale(1, 1)
			shapeCorner.CornerRadius = UDim.new(ascTier.Corner, 0)
		end
		glow.Visible = ascTier.Glow
		glow.BackgroundColor3 = ascColor
	end

	local vipLabel = topRow:FindFirstChild("Vip") :: TextLabel
	vipLabel.Text = isVip and "👑" or ""

	-- name color: rank tint everywhere; VIP = gold gradient over white
	nameLabel.Text = player.DisplayName
	local nameGradient = nameLabel:FindFirstChild("VipGradient") :: UIGradient?
	if isVip then
		nameLabel.TextColor3 = Color3.new(1, 1, 1)
		if nameGradient then
			nameGradient.Enabled = true
		end
	else
		nameLabel.TextColor3 = RankConfig.NameColor(tier, false)
		if nameGradient then
			nameGradient.Enabled = false
		end
	end
end

local function refreshAttributes(player: Player)
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end
	player:SetAttribute("IsVIP", Services.MonetizationService:GetOwnedPasses(player).VIP == true)
	player:SetAttribute("Ascensions", profile.AscensionCount)
	refreshTag(player)
end

function NametagService:Init(services)
	Services = services
end

function NametagService:Start()
	Services.PlayerDataService.ProfileLoaded:Connect(function(player)
		refreshAttributes(player)
		player:GetAttributeChangedSignal("RankTier"):Connect(function()
			refreshTag(player)
		end)
		player:GetAttributeChangedSignal("EquippedTitleTier"):Connect(function()
			refreshTag(player)
		end)
		player.CharacterAdded:Connect(function(character)
			task.wait(0.5)
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			end
			refreshTag(player)
		end)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end)
	-- periodic refresh catches pass purchases and ascensions mid-session
	task.spawn(function()
		while true do
			task.wait(15)
			for _, player in Players:GetPlayers() do
				if Services.PlayerDataService:IsLoaded(player) then
					refreshAttributes(player)
				end
			end
		end
	end)
end

return NametagService
