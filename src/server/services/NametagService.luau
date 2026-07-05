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

local function rankFor(player: Player): RankConfig.RankDef
	local tier = player:GetAttribute("RankTier")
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

	-- ascension = a gold badge (⭐ N). ⭐ is a real emoji so it renders; the old
	-- ✦ (U+2726) is a symbol with no emoji-font route, so it showed as tofu.
	local ascLabel = Instance.new("TextLabel")
	ascLabel.Name = "Asc"
	ascLabel.BackgroundColor3 = VIP_COLOR
	ascLabel.AutomaticSize = Enum.AutomaticSize.X
	ascLabel.Size = UDim2.fromOffset(0, 28)
	ascLabel.Font = Enum.Font.FredokaOne
	ascLabel.TextSize = 17
	ascLabel.TextColor3 = PILL_TEXT
	ascLabel.Text = ""
	ascLabel.Visible = false
	ascLabel.LayoutOrder = 1
	ascLabel.Parent = topRow
	local ascCorner = Instance.new("UICorner")
	ascCorner.CornerRadius = UDim.new(1, 0)
	ascCorner.Parent = ascLabel
	local ascPad = Instance.new("UIPadding")
	ascPad.PaddingLeft = UDim.new(0, 8)
	ascPad.PaddingRight = UDim.new(0, 8)
	ascPad.Parent = ascLabel
	local ascStroke = Instance.new("UIStroke")
	ascStroke.Color = PILL_TEXT
	ascStroke.Thickness = 2
	ascStroke.Transparency = 0.35
	ascStroke.Parent = ascLabel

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
	titleImage.Size = UDim2.fromOffset(170, 36)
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
	local tier = player:GetAttribute("RankTier") :: number?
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
	local ascLabel = topRow:FindFirstChild("Asc") :: TextLabel
	local hasAsc = type(ascensions) == "number" and ascensions > 0
	ascLabel.Visible = hasAsc
	ascLabel.Text = hasAsc and `⭐{ascensions}` or ""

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
