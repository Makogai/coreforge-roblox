--!strict
-- LeaderboardController: Leaderboards modal (design: tab pills, medal ranks
-- for top 3, avatar circles, cyan values, highlighted "you" row) + player
-- profile viewer dialog.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CompanionConfig = require(Shared.config.CompanionConfig)
local ZoneConfig = require(Shared.config.ZoneConfig)
local NumberFormatter = require(Shared.modules.NumberFormatter)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)

local LeaderboardController = {}

local Controllers: any
local player = Players.LocalPlayer
local listScroll: ScrollingFrame?
local statusLabel: TextLabel?
local currentStat = "CoinsEarned"

local STATS = {
	{ Id = "CoinsEarned", Label = "Coins" },
	{ Id = "Ascensions", Label = "Ascensions" },
	{ Id = "EnergyMined", Label = "Energy" },
	{ Id = "RarestCompanion", Label = "Rare Companions" },
}

local MEDALS = { "🥇", "🥈", "🥉" }
local MEDAL_COLORS = {
	Color3.fromRGB(255, 215, 0),
	Color3.fromRGB(201, 211, 224),
	Color3.fromRGB(224, 164, 88),
}

-- ---------------------------------------------------------------------------
-- Profile viewer dialog (opened by tapping a row)
-- ---------------------------------------------------------------------------
local function showProfile(userId: number)
	task.spawn(function()
		local ok, view = pcall(function()
			return Remotes.GetFunction("UI", "GetProfileView"):InvokeServer(userId)
		end)
		if not ok or not view then
			Controllers.NotificationController:Toast("error", "That player isn't in this server.")
			return
		end
		local gui = Controllers.UIController:GetScreenGui()
		local dialog, content = Components.Panel({
			Title = view.Name .. "'s Profile",
			Subtitle = "Player stats & companions",
			Emoji = "👤",
			Accent = Theme.Colors.Blue,
			Size = UDim2.fromScale(0.32, 0.55),
			Parent = gui,
		})
		local scroll = Components.ScrollingList(content)
		local zoneDef = ZoneConfig.Zones[view.CurrentZone]
		local lines = {
			`✦ Ascensions: {view.AscensionCount}`,
			`🪙 Lifetime Coins: {NumberFormatter.FormatShort(view.LifetimeCoins)}`,
			`⚡ Lifetime Energy: {NumberFormatter.FormatShort(view.LifetimeEnergy)}`,
			`🏝️ Current Island: {zoneDef and zoneDef.DisplayName or "?"}`,
			`🐾 Companions owned: {view.CompanionCount}`,
		}
		for i, line in lines do
			local row = Components.Row(scroll, 32)
			row.LayoutOrder = i
			row.BackgroundTransparency = 1
			Components.Label({
				Text = line,
				Size = UDim2.fromScale(1, 1),
				TextSize = 12,
				Bold = false,
				Color = Theme.Colors.TextSoft,
				Parent = row,
			}).TextYAlignment = Enum.TextYAlignment.Center
		end
		for i, equipped in view.EquippedCompanions do
			local def = CompanionConfig.Companions[equipped.Id]
			local rarityColor = def and (Theme.RarityColors :: any)[def.Rarity] or Theme.Colors.TextPrimary
			local row = Components.Row(scroll, 30)
			row.LayoutOrder = 100 + i
			Components.Label({
				Text = "  🐾 " .. (equipped.Shiny and "✨ " or "") .. (def and def.DisplayName or equipped.Id),
				Size = UDim2.fromScale(1, 1),
				TextSize = 11,
				Color = rarityColor,
				Parent = row,
			}).TextYAlignment = Enum.TextYAlignment.Center
		end
		task.delay(30, function()
			if dialog.Parent then
				dialog:Destroy()
			end
		end)
	end)
end

-- ---------------------------------------------------------------------------
-- Board rows
-- ---------------------------------------------------------------------------
local function loadBoard(statId: string)
	currentStat = statId
	if not listScroll or not statusLabel then
		return
	end
	for _, child in listScroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	statusLabel.Text = "Loading..."
	task.spawn(function()
		local ok, entries = pcall(function()
			return Remotes.GetFunction("UI", "GetLeaderboard"):InvokeServer(statId)
		end)
		if currentStat ~= statId then
			return -- user switched tabs while loading
		end
		if not ok or type(entries) ~= "table" then
			statusLabel.Text = "Failed to load leaderboard. Try again!"
			return
		end
		statusLabel.Text = #entries == 0 and "No entries yet — be the first!" or ""

		for _, entry in entries do
			local isYou = entry.UserId == player.UserId
			local row = Components.Row(listScroll :: Instance, 46)
			row.Size = UDim2.new(1, 0, 0, 46)
			row.LayoutOrder = entry.Rank
			if isYou then
				row.BackgroundColor3 = Theme.Colors.Panel:Lerp(Theme.Colors.Accent, 0.12)
				local stroke = row:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Color = Theme.Colors.Accent
					stroke.Transparency = 0.55
				end
			end

			-- rank: medal for top 3, #N otherwise
			local rankLabel = Components.Label({
				Text = entry.Rank <= 3 and MEDALS[entry.Rank] or `#{entry.Rank}`,
				Size = UDim2.fromOffset(34, 46),
				Position = UDim2.fromOffset(12, 0),
				TextSize = entry.Rank <= 3 and 16 or 12,
				Color = MEDAL_COLORS[entry.Rank] or Theme.Colors.TextFaint,
				XAlign = Enum.TextXAlignment.Center,
				Parent = row,
			})
			rankLabel.TextYAlignment = Enum.TextYAlignment.Center

			-- avatar circle
			local avatar = Instance.new("ImageLabel")
			avatar.Size = UDim2.fromOffset(32, 32)
			avatar.Position = UDim2.fromOffset(52, 7)
			avatar.BackgroundColor3 = Theme.Colors.Raised
			Components.ApplyCorner(avatar, UDim.new(1, 0))
			avatar.Parent = row
			if entry.UserId then
				task.spawn(function()
					local okThumb, thumb = pcall(function()
						return Players:GetUserThumbnailAsync(entry.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
					end)
					if okThumb and avatar.Parent then
						avatar.Image = thumb
					end
				end)
			end

			local nameLabel = Components.Label({
				Text = isYou and (entry.Name .. " (You)") or entry.Name,
				Size = UDim2.new(0.5, 0, 1, 0),
				Position = UDim2.fromOffset(94, 0),
				TextSize = 13,
				Color = isYou and Theme.Colors.Accent or Theme.Colors.TextPrimary,
				Parent = row,
			})
			nameLabel.TextYAlignment = Enum.TextYAlignment.Center

			local valueLabel = Components.Label({
				Text = NumberFormatter.FormatShort(entry.Value),
				Size = UDim2.new(0.25, -14, 1, 0),
				Position = UDim2.new(0.75, 0, 0, 0),
				TextSize = 13,
				Color = Theme.Colors.Accent,
				XAlign = Enum.TextXAlignment.Right,
				Parent = row,
			})
			valueLabel.TextYAlignment = Enum.TextYAlignment.Center

			if entry.UserId then
				local viewButton = Instance.new("TextButton")
				viewButton.Size = UDim2.fromScale(1, 1)
				viewButton.BackgroundTransparency = 1
				viewButton.Text = ""
				viewButton.Parent = row
				viewButton.Activated:Connect(function()
					showProfile(entry.UserId)
				end)
			end
		end
	end)
end

local function buildPanel(parent: Instance): Frame
	local panel, content = Components.Panel({
		Title = "Leaderboards",
		Subtitle = Theme.PanelSubtitles.Leaderboards,
		Emoji = Theme.EmojiIcons.Leaderboards,
		Accent = Theme.Colors.Gold,
		Size = UDim2.fromScale(0.46, 0.82),
		Parent = parent,
		OnClose = function()
			Controllers.UIController:ClosePanel("Leaderboards")
		end,
	})

	local tabs = Components.TabPills({
		Tabs = STATS,
		Active = currentStat,
		Parent = content,
		OnSelect = loadBoard,
	})
	tabs.Size = UDim2.new(1, 0, 0, 34)

	statusLabel = Components.Label({
		Text = "",
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.fromOffset(0, 40),
		TextSize = 11,
		Bold = false,
		Color = Theme.Colors.TextMuted,
		XAlign = Enum.TextXAlignment.Center,
		Parent = content,
	})

	local holder = Instance.new("Frame")
	holder.Position = UDim2.fromOffset(0, 62)
	holder.Size = UDim2.new(1, 0, 1, -62)
	holder.BackgroundTransparency = 1
	holder.Parent = content
	listScroll = Components.ScrollingList(holder)

	panel.Visible = false
	return panel
end

function LeaderboardController:Init(controllers)
	Controllers = controllers
end

function LeaderboardController:Start()
	Controllers.UIController:RegisterPanel("Leaderboards", buildPanel, {
		Icon = "Leaderboards", Label = "Boards", Placement = "Utility",
		OnOpen = function()
			loadBoard(currentStat)
		end,
	})
end

return LeaderboardController
