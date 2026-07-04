--!strict
-- MailController: Mail modal (design: split view -- mail list on the left
-- with unread dots, reading pane on the right with an attachment claim box).
-- Mails come from MailConfig; claims are server-validated (MailService).

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MailConfig = require(Shared.config.MailConfig)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)

local MailController = {}
local Controllers: any

local listScroll: ScrollingFrame?
local readerPane: Frame?
local selectedMailId: string? = nil

local function timeAgo(unix: number): string
	local delta = os.time() - unix
	if delta < 3600 then
		return `{math.max(1, math.floor(delta / 60))}m ago`
	elseif delta < 86400 then
		return `{math.floor(delta / 3600)}h ago`
	end
	return `{math.floor(delta / 86400)}d ago`
end

local function activeMails(): { any }
	local now = os.time()
	local list = {}
	for _, mail in MailConfig.Mails do
		if not mail.ExpiresUnix or now <= mail.ExpiresUnix then
			table.insert(list, mail)
		end
	end
	table.sort(list, function(a, b)
		return a.SentUnix > b.SentUnix
	end)
	return list
end

local function unclaimedCount(): number
	local claimed = Controllers.DataController:Get("ClaimedMail") or {}
	local count = 0
	for _, mail in activeMails() do
		if mail.Reward and not claimed[mail.Id] then
			count += 1
		end
	end
	return count
end

-- ---------------------------------------------------------------------------
-- Reading pane
-- ---------------------------------------------------------------------------
local function renderReader(mail: any?)
	if not readerPane then
		return
	end
	for _, child in readerPane:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	if not mail then
		Components.Label({
			Text = "Select a mail to read it.",
			Size = UDim2.fromScale(1, 1),
			TextSize = 12,
			Bold = false,
			Color = Theme.Colors.TextFaint,
			XAlign = Enum.TextXAlignment.Center,
			Parent = readerPane,
		}).TextYAlignment = Enum.TextYAlignment.Center
		return
	end

	local claimed = Controllers.DataController:Get("ClaimedMail") or {}
	local isClaimed = claimed[mail.Id] == true

	Components.Label({
		Text = mail.Title,
		Size = UDim2.new(1, -32, 0, 22),
		Position = UDim2.fromOffset(16, 14),
		TextSize = 15,
		Color = Theme.Colors.TextBright,
		Parent = readerPane,
	})
	Components.Label({
		Text = `From {mail.From} · {timeAgo(mail.SentUnix)}`,
		Size = UDim2.new(1, -32, 0, 15),
		Position = UDim2.fromOffset(16, 38),
		TextSize = 10,
		Bold = false,
		Color = Theme.Colors.TextMuted,
		Parent = readerPane,
	})
	local body = Components.Label({
		Text = mail.Body,
		Size = UDim2.new(1, -32, 0, 120),
		Position = UDim2.fromOffset(16, 62),
		TextSize = 12,
		Bold = false,
		Color = Color3.fromRGB(195, 206, 230),
		Parent = readerPane,
	})
	body.TextYAlignment = Enum.TextYAlignment.Top

	-- attachment claim box
	if mail.Reward then
		local box = Instance.new("Frame")
		box.Size = UDim2.new(1, -32, 0, 52)
		box.Position = UDim2.new(0, 16, 1, -66)
		box.BackgroundColor3 = Theme.Colors.Well
		Components.ApplyCorner(box, UDim.new(0, 12))
		Components.ColorStroke(box, Theme.Colors.Gold, 0.6)
		box.Parent = readerPane

		local parts = {}
		if mail.Reward.Coins then
			table.insert(parts, `{mail.Reward.Coins} Coins`)
		end
		if mail.Reward.Gems then
			table.insert(parts, `{mail.Reward.Gems} Gems`)
		end
		if mail.Reward.CoreShards then
			table.insert(parts, `{mail.Reward.CoreShards} Shards`)
		end
		if mail.Reward.BoostId then
			table.insert(parts, "1 Boost")
		end
		if mail.Reward.EggId then
			table.insert(parts, "1 Egg")
		end
		Components.Label({
			Text = "📎 " .. table.concat(parts, " + "),
			Size = UDim2.new(0.6, 0, 1, 0),
			Position = UDim2.fromOffset(14, 0),
			TextSize = 12,
			Color = Theme.Colors.Gold,
			Parent = box,
		}).TextYAlignment = Enum.TextYAlignment.Center

		local claim = Components.Button({
			Text = isClaimed and "Claimed ✓" or "Claim",
			Variant = isClaimed and "ghost" or "gold",
			Size = UDim2.fromOffset(96, 32),
			Position = UDim2.new(1, -108, 0.5, -16),
			TextSize = 12,
			Parent = box,
			OnClick = function()
				if not isClaimed then
					Remotes.GetEvent("Mail", "ClaimMail"):FireServer(mail.Id)
				end
			end,
		})
		if isClaimed then
			claim.TextColor3 = Theme.Colors.TextFaint
		end
	end
end

-- ---------------------------------------------------------------------------
-- Mail list (left column)
-- ---------------------------------------------------------------------------
local function rebuild()
	local Data = Controllers.DataController
	if not listScroll or not Data:IsLoaded() then
		return
	end
	for _, child in listScroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local claimed = Data:Get("ClaimedMail") or {}
	local mails = activeMails()

	if #mails == 0 then
		renderReader(nil)
		local row = Components.Row(listScroll :: Instance, 44)
		Components.Label({
			Text = "Your mailbox is empty!",
			Size = UDim2.fromScale(1, 1),
			TextSize = 11,
			Bold = false,
			Color = Theme.Colors.TextMuted,
			XAlign = Enum.TextXAlignment.Center,
			Parent = row,
		}).TextYAlignment = Enum.TextYAlignment.Center
		return
	end

	if not selectedMailId then
		selectedMailId = mails[1].Id
	end
	local selectedMail: any = nil

	for i, mail in mails do
		local isSelected = mail.Id == selectedMailId
		if isSelected then
			selectedMail = mail
		end
		local unread = mail.Reward and not claimed[mail.Id]

		local row = Components.Row(listScroll :: Instance, 52)
		row.Size = UDim2.new(1, 0, 0, 52)
		row.LayoutOrder = i
		if isSelected then
			row.BackgroundColor3 = Theme.Colors.Panel:Lerp(Theme.Colors.Blue, 0.14)
			local stroke = row:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = Theme.Colors.Blue
				stroke.Transparency = 0.55
			end
		end

		Components.Label({
			Text = mail.From,
			Size = UDim2.new(1, -36, 0, 16),
			Position = UDim2.fromOffset(12, 9),
			TextSize = 12,
			Color = Theme.Colors.TextBright,
			Parent = row,
		})
		local subject = Components.Label({
			Text = mail.Title,
			Size = UDim2.new(1, -36, 0, 14),
			Position = UDim2.fromOffset(12, 28),
			TextSize = 10,
			Bold = false,
			Color = Theme.Colors.TextMuted,
			Parent = row,
		})
		subject.TextTruncate = Enum.TextTruncate.AtEnd

		if unread then
			local dot = Instance.new("Frame")
			dot.Size = UDim2.fromOffset(8, 8)
			dot.AnchorPoint = Vector2.new(1, 0)
			dot.Position = UDim2.new(1, -10, 0, 10)
			dot.BackgroundColor3 = Theme.Colors.Accent
			Components.ApplyCorner(dot, UDim.new(1, 0))
			dot.Parent = row
		end

		local hit = Instance.new("TextButton")
		hit.Size = UDim2.fromScale(1, 1)
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.Parent = row
		hit.Activated:Connect(function()
			selectedMailId = mail.Id
			rebuild()
		end)
	end

	renderReader(selectedMail)
end

local function buildPanel(parent: Instance): Frame
	local panel, content = Components.Panel({
		Title = "Mail",
		Subtitle = Theme.PanelSubtitles.Mail,
		Emoji = Theme.EmojiIcons.Mail,
		Accent = Theme.Colors.Blue,
		Size = UDim2.fromScale(0.58, 0.76),
		Parent = parent,
		OnClose = function()
			Controllers.UIController:ClosePanel("Mail")
		end,
	})

	-- left: mail list (fixed 240px)
	local listHolder = Instance.new("Frame")
	listHolder.Size = UDim2.new(0, 240, 1, 0)
	listHolder.BackgroundTransparency = 1
	listHolder.Parent = content
	listScroll = Components.ScrollingList(listHolder)

	-- right: reading pane card
	readerPane = Instance.new("Frame")
	readerPane.Position = UDim2.fromOffset(254, 0)
	readerPane.Size = UDim2.new(1, -254, 1, 0)
	readerPane.BackgroundColor3 = Theme.Colors.Panel
	readerPane.BackgroundTransparency = 0.04
	Components.ApplyCorner(readerPane, UDim.new(0, 14))
	Components.Hairline(readerPane, 0.9)
	readerPane.Parent = content

	panel.Visible = false
	return panel
end

function MailController:Init(controllers)
	Controllers = controllers
end

function MailController:Start()
	Controllers.UIController:RegisterPanel("Mail", buildPanel, {
		Icon = "Mail", Label = "Mail", Placement = "Utility",
		OnOpen = rebuild,
	})
	local function refreshBadge()
		Controllers.UIController:SetBadge("Mail", unclaimedCount())
	end
	Controllers.DataController.Loaded:Connect(refreshBadge)
	Controllers.DataController.Changed:Connect(function(key: string)
		if key == "ClaimedMail" then
			rebuild()
			refreshBadge()
		end
	end)
end

return MailController
