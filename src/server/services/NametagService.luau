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
	billboard.Size = UDim2.fromOffset(220, 48)
	billboard.StudsOffset = Vector3.new(0, 3.1, 0)
	billboard.MaxDistance = 100
	billboard.LightInfluence = 0
	billboard.ResetOnSpawn = false

	-- line 1: [✦N] [ TITLE PILL ] [👑]  (auto-centered row)
	local topRow = Instance.new("Frame")
	topRow.Name = "TopRow"
	topRow.BackgroundTransparency = 1
	topRow.Size = UDim2.new(1, 0, 0, 22)
	topRow.Parent = billboard
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 4)
	layout.Parent = topRow

	-- ascension = a gold badge (⭐ N). ⭐ is a real emoji so it renders; the old
	-- ✦ (U+2726) is a symbol with no emoji-font route, so it showed as tofu.
	local ascLabel = Instance.new("TextLabel")
	ascLabel.Name = "Asc"
	ascLabel.BackgroundColor3 = VIP_COLOR
	ascLabel.AutomaticSize = Enum.AutomaticSize.X
	ascLabel.Size = UDim2.fromOffset(0, 20)
	ascLabel.Font = Enum.Font.FredokaOne
	ascLabel.TextSize = 13
	ascLabel.TextColor3 = PILL_TEXT
	ascLabel.Text = ""
	ascLabel.Visible = false
	ascLabel.LayoutOrder = 1
	ascLabel.Parent = topRow
	local ascCorner = Instance.new("UICorner")
	ascCorner.CornerRadius = UDim.new(1, 0)
	ascCorner.Parent = ascLabel
	local ascPad = Instance.new("UIPadding")
	ascPad.PaddingLeft = UDim.new(0, 6)
	ascPad.PaddingRight = UDim.new(0, 6)
	ascPad.Parent = ascLabel
	local ascStroke = Instance.new("UIStroke")
	ascStroke.Color = PILL_TEXT
	ascStroke.Thickness = 1.5
	ascStroke.Transparency = 0.4
	ascStroke.Parent = ascLabel

	local pill = Instance.new("TextLabel")
	pill.Name = "TitlePill"
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Size = UDim2.fromOffset(0, 22)
	pill.Font = Enum.Font.FredokaOne
	pill.TextSize = 14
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
	pillStroke.Thickness = 2
	pillStroke.Transparency = 0.25
	pillStroke.Parent = pill
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = pill

	local vipLabel = Instance.new("TextLabel")
	vipLabel.Name = "Vip"
	vipLabel.BackgroundTransparency = 1
	vipLabel.AutomaticSize = Enum.AutomaticSize.X
	vipLabel.Size = UDim2.fromOffset(0, 20)
	vipLabel.Font = Enum.Font.GothamBold
	vipLabel.TextSize = 13
	vipLabel.TextColor3 = VIP_COLOR
	vipLabel.Text = ""
	vipLabel.LayoutOrder = 3
	vipLabel.Parent = topRow

	-- line 2: display name
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "PlayerName"
	nameLabel.BackgroundTransparency = 1
	nameLabel.Size = UDim2.new(1, 0, 0, 22)
	nameLabel.Position = UDim2.fromOffset(0, 24)
	nameLabel.Font = Enum.Font.FredokaOne
	nameLabel.TextSize = 15
	nameLabel.TextColor3 = NAME_COLOR
	nameLabel.TextStrokeTransparency = 0.4
	nameLabel.Text = ""
	nameLabel.Parent = billboard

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
	local topRow = billboard:FindFirstChild("TopRow")
	local nameLabel = billboard:FindFirstChild("PlayerName") :: TextLabel?
	if not topRow or not nameLabel then
		return
	end

	local pill = topRow:FindFirstChild("TitlePill") :: TextLabel
	pill.Text = `{rank.Emoji} {rank.Title:upper()}`
	pill.BackgroundColor3 = rank.Color

	local ascensions = player:GetAttribute("Ascensions")
	local ascLabel = topRow:FindFirstChild("Asc") :: TextLabel
	local hasAsc = type(ascensions) == "number" and ascensions > 0
	ascLabel.Visible = hasAsc
	ascLabel.Text = hasAsc and `⭐{ascensions}` or ""

	local vipLabel = topRow:FindFirstChild("Vip") :: TextLabel
	vipLabel.Text = player:GetAttribute("IsVIP") and "👑" or ""

	nameLabel.Text = player.DisplayName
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
