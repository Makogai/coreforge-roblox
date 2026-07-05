--!strict
-- RanksController: the player-rank tier ladder panel. Rank is DERIVED from
-- lifetime stats + achievements (RankConfig, same math as the server) --
-- this panel shows every tier as a card with per-requirement progress bars,
-- highlights the current tier, and dims earned ones.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RankConfig = require(Shared.config.RankConfig)
local NumberFormatter = require(Shared.modules.NumberFormatter)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)

local RanksController = {}

local Controllers: any
local ladderScroll: ScrollingFrame?
local panelRef: Frame?

local function currentStats(): RankConfig.RankStats
	local Data = Controllers.DataController
	return RankConfig.StatsFrom({
		LifetimeCoins = Data:Get("LifetimeCoins"),
		LifetimeEnergy = Data:Get("LifetimeEnergy"),
		AscensionCount = Data:Get("AscensionCount"),
		Stats = Data:Get("Stats"),
		Achievements = Data:Get("Achievements"),
	})
end

local function rebuild()
	local Data = Controllers.DataController
	if not ladderScroll or not Data:IsLoaded() then
		return
	end
	for _, child in ladderScroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local stats = currentStats()
	local currentTier = RankConfig.EvaluateTier(stats)

	-- which title is currently equipped/displayed ("" = auto = highest earned)
	local equippedId = Data:Get("EquippedTitle")
	local displayTier = currentTier
	if type(equippedId) == "string" and equippedId ~= "" then
		local t = RankConfig.TierOfId(equippedId)
		if t and t <= currentTier then
			displayTier = t
		end
	end

	for index, def in RankConfig.Ranks do
		local isCurrent = index == currentTier
		local isEarned = index < currentTier
		local rows = RankConfig.RequirementProgress(def, stats)
		local height = 64 + #rows * 30

		local card = Components.Row(ladderScroll :: Instance, height)
		card.Size = UDim2.new(1, 0, 0, height)
		card.LayoutOrder = index
		if isCurrent then
			card.BackgroundColor3 = Theme.Colors.Panel:Lerp(def.Color, 0.1)
			local stroke = card:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = def.Color
				stroke.Transparency = 0.4
			end
		elseif not isEarned then
			card.BackgroundTransparency = 0.45 -- future tiers recede
		end

		local chip = Components.IconChip({
			Emoji = def.Emoji,
			Color = def.Color,
			Size = 40,
			Parent = card,
		})
		chip.Position = UDim2.fromOffset(14, 12)

		Components.Label({
			Text = def.Title,
			Size = UDim2.new(0.5, 0, 0, 20),
			Position = UDim2.fromOffset(66, 12),
			TextSize = 15,
			Color = def.Color,
			Parent = card,
		})
		Components.Label({
			Text = `TIER {index}`,
			Size = UDim2.new(0.3, 0, 0, 14),
			Position = UDim2.fromOffset(66, 34),
			TextSize = 9,
			Color = Theme.Colors.TextFaint,
			Parent = card,
		})

		-- top-right: earned/current tiers get an EQUIP button; locked tiers a badge
		if index <= currentTier then
			local isEquipped = index == displayTier
			local eq = Components.Button({
				Text = isEquipped and "EQUIPPED" or "EQUIP TITLE",
				Size = UDim2.fromOffset(104, 26),
				Position = UDim2.new(1, -116, 0, 12),
				Color = isEquipped and def.Color or Theme.Colors.Raised,
				TextSize = 11,
				Parent = card,
				OnClick = function()
					-- equipping the current-tier card resets to auto ("")
					local target = if index == currentTier then "" else def.Id
					Remotes.GetEvent("Ranks", "SetTitle"):FireServer(target)
				end,
			})
			eq.ZIndex = 3
			if isEquipped then
				eq.AutoButtonColor = false
			end
		else
			local badge = Instance.new("TextLabel")
			badge.AnchorPoint = Vector2.new(1, 0)
			badge.Position = UDim2.new(1, -12, 0, 14)
			badge.Size = UDim2.fromOffset(0, 18)
			badge.AutomaticSize = Enum.AutomaticSize.X
			badge.BackgroundColor3 = Theme.Colors.Raised
			badge.BackgroundTransparency = 0.3
			badge.Font = Theme.FontBold
			badge.Text = " LOCKED "
			badge.TextSize = 9
			badge.TextColor3 = Theme.Colors.TextFaint
			Components.ApplyCorner(badge, UDim.new(1, 0))
			badge.Parent = card
		end

		-- per-requirement progress rows
		if #rows == 0 then
			Components.Label({
				Text = "Everyone starts here!",
				Size = UDim2.new(1, -80, 0, 22),
				Position = UDim2.fromOffset(66, 52),
				TextSize = 11,
				Bold = false,
				Color = Theme.Colors.TextMuted,
				Parent = card,
			})
		end
		for i, row in rows do
			local y = 52 + (i - 1) * 30
			Components.Label({
				Text = row.Label,
				Size = UDim2.new(0.32, 0, 0, 14),
				Position = UDim2.fromOffset(66, y),
				TextSize = 10,
				Bold = false,
				Color = Theme.Colors.TextSoft,
				Parent = card,
			})
			local _, fill, text = Components.ProgressBar({
				Size = UDim2.new(0.5, -20, 0, 14),
				Position = UDim2.new(0.36, 60, 0, y),
				Color = def.Color,
				Parent = card,
			})
			Components.SetProgress(fill, row.Current / math.max(row.Target, 1))
			text.Text = `{NumberFormatter.FormatShort(math.min(row.Current, row.Target))}/{NumberFormatter.FormatShort(row.Target)}`
		end
	end
end

local function buildPanel(parent: Instance): Frame
	local panel, content = Components.Panel({
		Title = "Player Ranks",
		Subtitle = Theme.PanelSubtitles.Ranks,
		Emoji = Theme.EmojiIcons.Ranks,
		Accent = Theme.FeatureColors.Ranks,
		Size = UDim2.fromScale(0.55, 0.86),
		Parent = parent,
		OnClose = function()
			Controllers.UIController:ClosePanel("Ranks")
		end,
	})
	ladderScroll = Components.ScrollingList(content)
	panelRef = panel
	panel.Visible = false
	return panel
end

function RanksController:Init(controllers)
	Controllers = controllers
end

function RanksController:Start()
	Controllers.UIController:RegisterPanel("Ranks", buildPanel, {
		Icon = "Ranks", Label = "Ranks", Placement = "Rail",
		OnOpen = rebuild,
	})
	Controllers.DataController.Changed:Connect(function(key: string)
		if key == "LifetimeCoins" or key == "LifetimeEnergy" or key == "AscensionCount"
			or key == "Stats" or key == "Achievements" or key == "EquippedTitle" then
			-- cheap: only rebuild while the panel is actually open
			if panelRef and panelRef.Visible then
				rebuild()
			end
		end
	end)
end

return RanksController
