--!strict
-- QuestController: Quests modal (tabbed, design rows with icon chips, reward
-- pills, tri-state claim buttons) + Daily Rewards modal (7-day card row with
-- claim/claimed/locked states and a live countdown to the next reward).

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local QuestConfig = require(Shared.config.QuestConfig)
local DailyRewardConfig = require(Shared.config.DailyRewardConfig)
local NumberFormatter = require(Shared.modules.NumberFormatter)
local TimeUtil = require(Shared.modules.TimeUtil)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)

local QuestController = {}

local Controllers: any
local questScroll: ScrollingFrame?
local dailyGrid: ScrollingFrame?
local dailyPanel: Frame?
local countdownLabel: TextLabel?
local activeQuestTab = "Daily"

local QUEST_TABS = {
	{ Id = "Daily", Label = "Daily" },
	{ Id = "Main", Label = "Main" },
	{ Id = "Repeatable", Label = "Repeatable" },
	{ Id = "Achievements", Label = "Achievements" },
}

local KIND_EMOJI: { [string]: string } = {
	Daily = "📅", Main = "📜", Repeatable = "🔁", Achievement = "🏆",
}

local function rewardText(reward: any): string
	local parts = {}
	if reward.Coins then
		table.insert(parts, "+" .. NumberFormatter.FormatShort(reward.Coins) .. " Coins")
	end
	if reward.Gems then
		table.insert(parts, "+" .. reward.Gems .. " Gems")
	end
	if reward.CoreShards then
		table.insert(parts, "+" .. reward.CoreShards .. " Shards")
	end
	if reward.BoostId then
		table.insert(parts, "+1 Boost")
	end
	if reward.EggId then
		table.insert(parts, "+1 Egg")
	end
	return table.concat(parts, ", ")
end

-- Quest row (design): icon chip | name + thin progress + n/target | reward
-- pill | Claim (cyan) / Claimed (ghost) / In Progress (muted).
local function addQuestRow(parent: Instance, def: any, entry: any, order: number)
	local row = Components.Row(parent, 72)
	row.Size = UDim2.new(1, 0, 0, 72)
	row.LayoutOrder = order

	local accent = def.Kind == "Daily" and Theme.Colors.Accent
		or def.Kind == "Main" and Theme.Colors.Blue
		or def.Kind == "Achievement" and Theme.Colors.Gold
		or Theme.Colors.Purple

	local chip = Components.IconChip({
		Emoji = KIND_EMOJI[def.Kind] or "📜",
		Color = accent,
		Size = 40,
		Parent = row,
	})
	chip.Position = UDim2.fromOffset(14, 16)

	Components.Label({
		Text = def.DisplayName,
		Size = UDim2.new(0.45, 0, 0, 18),
		Position = UDim2.fromOffset(66, 12),
		TextSize = 13,
		Color = Theme.Colors.TextBright,
		Parent = row,
	})

	local progress = entry and entry.Progress or 0
	local isDone = entry and entry.Completed or false
	local isClaimed = entry and entry.Claimed or false
	if def.Kind == "Achievement" then
		isDone = entry == true
		isClaimed = entry == true
		progress = isDone and def.Target or 0
	end

	local _, fill = Components.ProgressBar({
		Size = UDim2.new(0.34, 0, 0, 8),
		Position = UDim2.fromOffset(66, 36),
		Color = accent,
		Parent = row,
	})
	Components.SetProgress(fill, progress / math.max(def.Target, 1))

	Components.Label({
		Text = `{NumberFormatter.FormatShort(progress)}/{NumberFormatter.FormatShort(def.Target)}`,
		Size = UDim2.new(0.3, 0, 0, 12),
		Position = UDim2.fromOffset(66, 48),
		TextSize = 9,
		Bold = false,
		Color = Theme.Colors.TextMuted,
		Parent = row,
	})

	-- reward pill
	local pill = Instance.new("TextLabel")
	pill.AnchorPoint = Vector2.new(1, 0.5)
	pill.Position = UDim2.new(1, -132, 0.5, 0)
	pill.Size = UDim2.fromOffset(0, 26)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.BackgroundColor3 = Theme.Colors.Well
	pill.Font = Theme.FontBold
	pill.Text = " " .. rewardText(def.Reward) .. " "
	pill.TextSize = 10
	pill.TextColor3 = Theme.Colors.Gold
	Components.ApplyCorner(pill, UDim.new(0, 9))
	Components.Hairline(pill, 0.92)
	pill.Parent = row

	-- claim button states
	local buttonText: string
	local buttonColor: Color3
	local textColor: Color3? = nil
	if isClaimed then
		buttonText = def.Kind == "Achievement" and "Done" or "Claimed"
		buttonColor = Theme.Colors.Raised
		textColor = Theme.Colors.TextFaint
	elseif isDone then
		buttonText = "Claim"
		buttonColor = Theme.Colors.Accent
	else
		buttonText = "In Progress"
		buttonColor = Theme.Colors.Panel
		textColor = Theme.Colors.TextFaint
	end
	local claim = Components.Button({
		Text = buttonText,
		Size = UDim2.fromOffset(112, 34),
		Position = UDim2.new(1, -122, 0.5, -17),
		Color = buttonColor,
		TextSize = 11,
		Parent = row,
		OnClick = function()
			if isDone and not isClaimed and def.Kind ~= "Achievement" then
				Remotes.GetEvent("Quests", "ClaimQuest"):FireServer(def.Id)
			end
		end,
	})
	if textColor then
		claim.TextColor3 = textColor
	end
end

local function rebuildQuests()
	local Data = Controllers.DataController
	if not questScroll or not Data:IsLoaded() then
		return
	end
	for _, child in questScroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local quests = Data:Get("Quests") or { Active = {}, Daily = {} }
	local achievements = Data:Get("Achievements") or {}
	local order = 0

	if activeQuestTab == "Daily" then
		for questId, entry in quests.Daily do
			local def = QuestConfig.Quests[questId]
			if def then
				order += 1
				addQuestRow(questScroll :: Instance, def, entry, order)
			end
		end
	elseif activeQuestTab == "Main" then
		for questId, entry in quests.Active do
			local def = QuestConfig.Quests[questId]
			if def and def.Kind == "Main" then
				order += 1
				addQuestRow(questScroll :: Instance, def, entry, def.Order)
			end
		end
	elseif activeQuestTab == "Repeatable" then
		for questId, entry in quests.Active do
			local def = QuestConfig.Quests[questId]
			if def and def.Kind == "Repeatable" then
				order += 1
				addQuestRow(questScroll :: Instance, def, entry, order)
			end
		end
	else -- Achievements
		local defs = {}
		for questId, def in QuestConfig.Quests do
			if def.Kind == "Achievement" then
				table.insert(defs, def)
			end
		end
		table.sort(defs, function(a, b)
			return a.Order < b.Order
		end)
		for _, def in defs do
			order += 1
			addQuestRow(questScroll :: Instance, def, achievements[def.Id], def.Order)
		end
	end

	if order == 0 then
		local row = Components.Row(questScroll :: Instance, 46)
		Components.Label({
			Text = "Nothing here right now — check back soon!",
			Size = UDim2.fromScale(1, 1),
			TextSize = 12,
			Bold = false,
			Color = Theme.Colors.TextMuted,
			XAlign = Enum.TextXAlignment.Center,
			Parent = row,
		}).TextYAlignment = Enum.TextYAlignment.Center
	end
end

local function buildQuestPanel(parent: Instance): Frame
	local panel, content = Components.Panel({
		Title = "Quests",
		Subtitle = Theme.PanelSubtitles.Quests,
		Emoji = Theme.EmojiIcons.Quests,
		Accent = Theme.Colors.Accent,
		Size = UDim2.fromScale(0.58, 0.8),
		Parent = parent,
		OnClose = function()
			Controllers.UIController:ClosePanel("Quests")
		end,
	})

	local tabs = Components.TabPills({
		Tabs = QUEST_TABS,
		Active = activeQuestTab,
		Parent = content,
		OnSelect = function(id)
			activeQuestTab = id
			rebuildQuests()
		end,
	})
	tabs.Size = UDim2.new(1, 0, 0, 34)

	local holder = Instance.new("Frame")
	holder.Position = UDim2.fromOffset(0, 42)
	holder.Size = UDim2.new(1, 0, 1, -42)
	holder.BackgroundTransparency = 1
	holder.Parent = content
	questScroll = Components.ScrollingList(holder)

	panel.Visible = false
	return panel
end

-- ===========================================================================
-- Daily Rewards: 7 day-cards in a row (design) + countdown + VIP chest
-- ===========================================================================
local function refreshCountdown()
	if not countdownLabel then
		return
	end
	local Data = Controllers.DataController
	local daily = Data:Get("DailyRewards") or { Streak = 0, LastClaimUnix = 0 }
	local now = TimeUtil.Now()
	local claimedToday = daily.LastClaimUnix > 0 and TimeUtil.IsSameUTCDay(daily.LastClaimUnix, now)
	if claimedToday then
		local remaining = TimeUtil.SecondsUntilNextUTCDay(now)
		countdownLabel.Text = `Next reward in {NumberFormatter.FormatDuration(remaining)} — come back tomorrow!`
	else
		countdownLabel.Text = "Your reward is ready — claim it below!"
	end
end

local function rebuildDaily()
	local Data = Controllers.DataController
	if not dailyGrid or not Data:IsLoaded() then
		return
	end
	for _, child in dailyGrid:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local daily = Data:Get("DailyRewards") or { Streak = 0, LastClaimUnix = 0 }
	local now = TimeUtil.Now()
	local claimedToday = daily.LastClaimUnix > 0 and TimeUtil.IsSameUTCDay(daily.LastClaimUnix, now)
	local trackLength = #DailyRewardConfig.Track
	-- highest day shown as claimed, and which day (if any) is claimable now
	local claimedUpTo = if daily.Streak > 0 then ((daily.Streak - 1) % trackLength) + 1 else 0
	local currentDay = if claimedToday then 0 else (daily.Streak % trackLength) + 1
	if not claimedToday and currentDay <= claimedUpTo then
		claimedUpTo = currentDay - 1 -- new lap of the track: earlier days reset
	end

	for _, reward in DailyRewardConfig.Track do
		local day = reward.Day
		local isClaimed = day <= claimedUpTo
		local isClaimable = not claimedToday and day == currentDay
		local isLocked = not isClaimed and not isClaimable

		local card = Instance.new("Frame")
		card.Name = "Day" .. day
		card.BackgroundColor3 = if isClaimable
			then Theme.Colors.Panel:Lerp(Theme.Colors.Accent, 0.1)
			else Theme.Colors.Panel
		card.BackgroundTransparency = 0.04
		card.LayoutOrder = day
		Components.ApplyCorner(card, UDim.new(0, 14))
		if isClaimable then
			Components.ColorStroke(card, Theme.Colors.Accent, 0.4)
		else
			Components.Hairline(card, 0.9)
		end
		card.Parent = dailyGrid

		Components.Label({
			Text = `DAY {day}`,
			Size = UDim2.new(1, 0, 0, 14),
			Position = UDim2.fromOffset(0, 10),
			TextSize = 9,
			Color = if isClaimable then Theme.Colors.Accent else Theme.Colors.TextFaint,
			XAlign = Enum.TextXAlignment.Center,
			Parent = card,
		})

		local chip = Components.IconChip({
			Emoji = day == 7 and "🥚" or "🪙",
			Color = if isLocked then Theme.Colors.Slate else (day == 7 and Theme.Colors.Purple or Theme.Colors.Gold),
			Size = 36,
			Parent = card,
		})
		chip.AnchorPoint = Vector2.new(0.5, 0)
		chip.Position = UDim2.new(0.5, 0, 0, 28)

		Components.Label({
			Text = reward.Label,
			Size = UDim2.new(1, -8, 0, 24),
			Position = UDim2.fromOffset(4, 68),
			TextSize = 10,
			Color = Theme.Colors.TextPrimary,
			XAlign = Enum.TextXAlignment.Center,
			Parent = card,
		})

		if isClaimable then
			Components.Button({
				Text = "CLAIM",
				Size = UDim2.new(1, -16, 0, 22),
				Position = UDim2.new(0, 8, 1, -30),
				Color = Theme.Colors.Accent,
				TextSize = 10,
				Parent = card,
				OnClick = function()
					Remotes.GetEvent("Quests", "ClaimDaily"):FireServer()
				end,
			})
		else
			Components.Label({
				Text = isClaimed and "✓" or "🔒",
				Size = UDim2.new(1, 0, 0, 22),
				Position = UDim2.new(0, 0, 1, -30),
				TextSize = 13,
				Color = isClaimed and Theme.Colors.Accent or Theme.Colors.TextFaint,
				XAlign = Enum.TextXAlignment.Center,
				Parent = card,
			})
		end
	end

	-- VIP chest card sits at the end of the row
	if Controllers.DataController.Passes.VIP then
		local card = Instance.new("Frame")
		card.Name = "VIPChest"
		card.BackgroundColor3 = Theme.Colors.Panel
		card.BackgroundTransparency = 0.04
		card.LayoutOrder = 8
		Components.ApplyCorner(card, UDim.new(0, 14))
		Components.ColorStroke(card, Theme.Colors.VIPGold, 0.5)
		card.Parent = dailyGrid

		Components.Label({
			Text = "VIP",
			Size = UDim2.new(1, 0, 0, 14),
			Position = UDim2.fromOffset(0, 10),
			TextSize = 9,
			Color = Theme.Colors.VIPGold,
			XAlign = Enum.TextXAlignment.Center,
			Parent = card,
		})
		local chip = Components.IconChip({
			Emoji = "👑",
			Color = Theme.Colors.VIPGold,
			Size = 36,
			Parent = card,
		})
		chip.AnchorPoint = Vector2.new(0.5, 0)
		chip.Position = UDim2.new(0.5, 0, 0, 28)
		Components.Label({
			Text = "Daily Chest",
			Size = UDim2.new(1, -8, 0, 24),
			Position = UDim2.fromOffset(4, 68),
			TextSize = 10,
			Color = Theme.Colors.TextPrimary,
			XAlign = Enum.TextXAlignment.Center,
			Parent = card,
		})
		Components.Button({
			Text = "OPEN",
			Variant = "gold",
			Size = UDim2.new(1, -16, 0, 22),
			Position = UDim2.new(0, 8, 1, -30),
			TextSize = 10,
			Parent = card,
			OnClick = function()
				Remotes.GetEvent("Quests", "ClaimVIPChest"):FireServer()
			end,
		})
	end

	refreshCountdown()
end

local function buildDailyPanel(parent: Instance): Frame
	local panel, content = Components.Panel({
		Title = "Daily Rewards",
		Subtitle = Theme.PanelSubtitles.Daily,
		Emoji = Theme.EmojiIcons.Daily,
		Accent = Theme.Colors.Gold,
		Size = UDim2.fromScale(0.58, 0.46), -- compact: one card row + countdown
		Parent = parent,
		OnClose = function()
			Controllers.UIController:ClosePanel("Daily")
		end,
	})
	dailyPanel = panel

	local gridHolder = Instance.new("Frame")
	gridHolder.Size = UDim2.new(1, 0, 1, -40)
	gridHolder.BackgroundTransparency = 1
	gridHolder.Parent = content
	dailyGrid = Components.GridList(gridHolder, 7, 130)

	-- countdown to the next reward: the headline of this panel
	countdownLabel = Components.Label({
		Text = "",
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.new(0, 0, 1, -32),
		TextSize = 15,
		Color = Theme.Colors.Gold,
		XAlign = Enum.TextXAlignment.Center,
		Parent = content,
	})

	panel.Visible = false
	return panel
end

function QuestController:Init(controllers)
	Controllers = controllers
end

function QuestController:Start()
	Controllers.UIController:RegisterPanel("Quests", buildQuestPanel, {
		Icon = "Quests", Label = "Quests", Placement = "Rail",
		OnOpen = rebuildQuests,
	})
	Controllers.UIController:RegisterPanel("Daily", buildDailyPanel, {
		Icon = "Daily", Label = "Daily", Placement = "Rail",
		OnOpen = rebuildDaily,
	})

	Controllers.DataController.Changed:Connect(function(key: string)
		if key == "Quests" or key == "Achievements" then
			rebuildQuests()
		elseif key == "DailyRewards" then
			rebuildDaily()
		end
	end)

	Remotes.GetEvent("Quests", "QuestCompleted").OnClientEvent:Connect(function(questId)
		local def = QuestConfig.Quests[questId]
		if def then
			Controllers.NotificationController:Toast("success", `Quest complete: {def.DisplayName}!`)
		end
		rebuildQuests()
	end)

	-- live countdown while the Daily panel is open
	task.spawn(function()
		while true do
			task.wait(30)
			if dailyPanel and dailyPanel.Visible then
				refreshCountdown()
			end
		end
	end)
end

return QuestController
