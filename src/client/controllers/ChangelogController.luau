--!strict
-- ChangelogController: News modal (design: featured event banner up top,
-- then tagged update rows with thumb, tag pill, date, title, excerpt).
-- Content comes from ChangelogConfig; NEW badge until the latest is seen.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ChangelogConfig = require(Shared.config.ChangelogConfig)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)

local ChangelogController = {}
local Controllers: any

local function latestVersion(): string
	local top = ChangelogConfig.Entries[1]
	return top and top.Version or ""
end

local function refreshBadge()
	local seen = Controllers.DataController:Get("LastSeenChangelog") or ""
	Controllers.UIController:SetBadge("News", seen ~= latestVersion() and 1 or 0)
end

local function buildPanel(parent: Instance): Frame
	local panel, content = Components.Panel({
		Title = "News",
		Subtitle = Theme.PanelSubtitles.News,
		Emoji = Theme.EmojiIcons.News,
		Accent = Theme.Colors.Purple,
		Size = UDim2.fromScale(0.52, 0.8),
		Parent = parent,
		OnClose = function()
			Controllers.UIController:ClosePanel("News")
		end,
	})
	local scroll = Components.ScrollingList(content)

	-- featured banner: the newest entry (design: gradient card + kicker)
	local latest = ChangelogConfig.Entries[1]
	if latest then
		local banner = Instance.new("Frame")
		banner.Size = UDim2.new(1, -8, 0, 96)
		banner.BackgroundColor3 = Color3.fromRGB(26, 47, 87) -- #1a2f57
		banner.LayoutOrder = 0
		banner.ClipsDescendants = true
		Components.ApplyCorner(banner, UDim.new(0, 16))
		Components.ColorStroke(banner, Theme.Colors.Accent, 0.7)
		banner.Parent = scroll

		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 20
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(26, 47, 87)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(21, 34, 56)),
		})
		gradient.Parent = banner

		Components.Label({
			Text = "FEATURED UPDATE",
			Size = UDim2.new(1, -32, 0, 14),
			Position = UDim2.fromOffset(16, 14),
			TextSize = 9,
			Color = Theme.Colors.Accent,
			Parent = banner,
		})
		Components.Label({
			Text = `v{latest.Version} — {latest.Title}`,
			Size = UDim2.new(1, -32, 0, 24),
			Position = UDim2.fromOffset(16, 32),
			TextSize = 16,
			Color = Color3.new(1, 1, 1),
			Parent = banner,
		})
		Components.Label({
			Text = latest.Notes[1] or "",
			Size = UDim2.new(1, -32, 0, 16),
			Position = UDim2.fromOffset(16, 60),
			TextSize = 11,
			Bold = false,
			Color = Theme.Colors.TextSoft,
			Parent = banner,
		})
	end

	-- entry rows
	for i, entry in ChangelogConfig.Entries do
		local height = 62 + #entry.Notes * 18
		local row = Components.Row(scroll, height)
		row.Size = UDim2.new(1, -8, 0, height)
		row.LayoutOrder = i

		-- thumb square, version-tinted
		local thumb = Instance.new("Frame")
		thumb.Size = UDim2.fromOffset(52, 52)
		thumb.Position = UDim2.fromOffset(12, 12)
		thumb.BackgroundColor3 = i == 1 and Theme.Colors.Accent or Theme.Colors.Purple
		Components.ApplyCorner(thumb, UDim.new(0, 12))
		thumb.Parent = row
		local thumbGradient = Instance.new("UIGradient")
		thumbGradient.Rotation = 55
		thumbGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, thumb.BackgroundColor3),
			ColorSequenceKeypoint.new(1, Theme.Colors.Well),
		})
		thumbGradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(1, 0.15),
		})
		thumbGradient.Parent = thumb
		Components.Label({
			Text = "📣",
			Size = UDim2.fromScale(1, 1),
			TextSize = 20,
			XAlign = Enum.TextXAlignment.Center,
			Parent = thumb,
		}).TextYAlignment = Enum.TextYAlignment.Center

		-- tag pill + date
		local tag = Instance.new("TextLabel")
		tag.Position = UDim2.fromOffset(76, 12)
		tag.Size = UDim2.fromOffset(0, 16)
		tag.AutomaticSize = Enum.AutomaticSize.X
		tag.BackgroundColor3 = i == 1 and Theme.Colors.Accent or Theme.Colors.Raised
		tag.Font = Theme.FontBold
		tag.Text = i == 1 and " LATEST " or " UPDATE "
		tag.TextSize = 8
		tag.TextColor3 = i == 1 and Theme.Colors.TextOnAccent or Theme.Colors.TextSoft
		Components.ApplyCorner(tag, UDim.new(0, 6))
		tag.Parent = row

		Components.Label({
			Text = entry.Date,
			Size = UDim2.fromOffset(90, 16),
			Position = UDim2.fromOffset(146, 12),
			TextSize = 9,
			Bold = false,
			Color = Theme.Colors.TextFaint,
			Parent = row,
		})
		Components.Label({
			Text = `v{entry.Version} — {entry.Title}`,
			Size = UDim2.new(1, -90, 0, 18),
			Position = UDim2.fromOffset(76, 32),
			TextSize = 13,
			Color = Theme.Colors.TextBright,
			Parent = row,
		})
		for n, note in entry.Notes do
			Components.Label({
				Text = note,
				Size = UDim2.new(1, -90, 0, 16),
				Position = UDim2.fromOffset(76, 52 + (n - 1) * 18),
				TextSize = 10,
				Bold = false,
				Color = Theme.Colors.TextMuted,
				Parent = row,
			})
		end
	end

	panel.Visible = false
	return panel
end

function ChangelogController:Init(controllers)
	Controllers = controllers
end

function ChangelogController:Start()
	Controllers.UIController:RegisterPanel("News", buildPanel, {
		Icon = "News", Label = "News", Placement = "Utility",
		OnOpen = function()
			Remotes.GetEvent("Mail", "MarkChangelogSeen"):FireServer(latestVersion())
		end,
	})
	Controllers.DataController.Loaded:Connect(refreshBadge)
	Controllers.DataController.Changed:Connect(function(key: string)
		if key == "LastSeenChangelog" then
			refreshBadge()
		end
	end)
end

return ChangelogController
