--!strict
-- GiftController: Gifts modal (design: Received/Send tabs, icon-chip rows,
-- cyan Claim buttons, time-ago stamps). Claims/gift-sends are server-validated.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MonetizationConfig = require(Shared.config.MonetizationConfig)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)

local GiftController = {}

local Controllers: any
local player = Players.LocalPlayer
local receivedScroll: ScrollingFrame?
local sendScroll: ScrollingFrame?
local activeTab = "Received"
local selectedRecipient: number? = nil

local function timeAgo(unix: number): string
	local delta = os.time() - unix
	if delta < 60 then
		return "just now"
	elseif delta < 3600 then
		return `{math.floor(delta / 60)}m ago`
	elseif delta < 86400 then
		return `{math.floor(delta / 3600)}h ago`
	end
	return `{math.floor(delta / 86400)}d ago`
end

local function productEmoji(def: any): (string, Color3)
	if def.Grant.BoostId or def.Grant.Special == "BoostBundle" then
		return "⚡", Theme.Colors.Accent
	elseif def.Grant.Currency == "Gems" then
		return "💎", Theme.Colors.Purple
	elseif def.Grant.Currency == "Coins" then
		return "🪙", Theme.Colors.Gold
	end
	return "🎁", Theme.Colors.Purple
end

-- ---------------------------------------------------------------------------
-- Received tab
-- ---------------------------------------------------------------------------
local function rebuildReceived()
	local Data = Controllers.DataController
	if not receivedScroll or not Data:IsLoaded() then
		return
	end
	for _, child in receivedScroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local inbox = Data:Get("GiftsInbox") or {}

	if #inbox == 0 then
		local row = Components.Row(receivedScroll :: Instance, 46)
		Components.Label({
			Text = "No gifts yet — send one from the Send tab!",
			Size = UDim2.fromScale(1, 1),
			TextSize = 12,
			Bold = false,
			Color = Theme.Colors.TextMuted,
			XAlign = Enum.TextXAlignment.Center,
			Parent = row,
		}).TextYAlignment = Enum.TextYAlignment.Center
		return
	end

	for i, gift in inbox do
		local def = MonetizationConfig.Products[gift.ProductKey]
		local emoji, accent = "🎁", Theme.Colors.Purple
		if def then
			emoji, accent = productEmoji(def)
		end

		local row = Components.Row(receivedScroll :: Instance, 58)
		row.Size = UDim2.new(1, 0, 0, 58)
		row.LayoutOrder = i

		local chip = Components.IconChip({ Emoji = emoji, Color = accent, Size = 38, Parent = row })
		chip.Position = UDim2.fromOffset(12, 10)

		Components.Label({
			Text = `From {gift.FromName}`,
			Size = UDim2.new(0.5, 0, 0, 17),
			Position = UDim2.fromOffset(62, 11),
			TextSize = 13,
			Color = Theme.Colors.TextBright,
			Parent = row,
		})
		Components.Label({
			Text = `Sent you {def and def.DisplayName or gift.ProductKey}`,
			Size = UDim2.new(0.5, 0, 0, 14),
			Position = UDim2.fromOffset(62, 30),
			TextSize = 10,
			Bold = false,
			Color = Theme.Colors.TextMuted,
			Parent = row,
		})
		Components.Label({
			Text = timeAgo(gift.SentAt or os.time()),
			Size = UDim2.fromOffset(60, 14),
			Position = UDim2.new(1, -160, 0.5, -7),
			TextSize = 9,
			Bold = false,
			Color = Theme.Colors.TextFaint,
			XAlign = Enum.TextXAlignment.Right,
			Parent = row,
		})
		Components.Button({
			Text = "Claim",
			Size = UDim2.fromOffset(82, 32),
			Position = UDim2.new(1, -94, 0.5, -16),
			Color = Theme.Colors.Accent,
			TextSize = 12,
			Parent = row,
			OnClick = function()
				Remotes.GetEvent("Gifts", "ClaimGift"):FireServer(gift.GiftId)
			end,
		})
	end
end

-- ---------------------------------------------------------------------------
-- Send tab: pick a player, then a giftable product
-- ---------------------------------------------------------------------------
local function rebuildSend()
	if not sendScroll then
		return
	end
	for _, child in sendScroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local order = 0

	local function sectionHeader(text: string)
		order += 1
		local header = Instance.new("Frame")
		header.Size = UDim2.new(1, -8, 0, 22)
		header.BackgroundTransparency = 1
		header.LayoutOrder = order
		header.Parent = sendScroll
		Components.Label({
			Text = text,
			Size = UDim2.fromScale(1, 1),
			TextSize = 10,
			Color = Theme.Colors.TextMuted,
			Parent = header,
		}).TextYAlignment = Enum.TextYAlignment.Center
	end

	sectionHeader("1 · PICK A PLAYER IN THIS SERVER")
	local others = 0
	for _, other in Players:GetPlayers() do
		if other ~= player then
			others += 1
			order += 1
			local isSelected = selectedRecipient == other.UserId
			local row = Components.Row(sendScroll :: Instance, 40)
			row.Size = UDim2.new(1, -8, 0, 40)
			row.LayoutOrder = order
			if isSelected then
				row.BackgroundColor3 = Theme.Colors.Panel:Lerp(Theme.Colors.Accent, 0.12)
			end
			local pick = Instance.new("TextButton")
			pick.Size = UDim2.fromScale(1, 1)
			pick.BackgroundTransparency = 1
			pick.Font = Theme.Font
			pick.Text = (isSelected and "✓ " or "") .. other.DisplayName
			pick.TextSize = 12
			pick.TextColor3 = isSelected and Theme.Colors.Accent or Theme.Colors.TextPrimary
			pick.Parent = row
			pick.Activated:Connect(function()
				selectedRecipient = other.UserId
				rebuildSend()
			end)
		end
	end
	if others == 0 then
		order += 1
		local row = Components.Row(sendScroll :: Instance, 40)
		row.LayoutOrder = order
		Components.Label({
			Text = "No other players in this server right now.",
			Size = UDim2.fromScale(1, 1),
			TextSize = 11,
			Bold = false,
			Color = Theme.Colors.TextFaint,
			XAlign = Enum.TextXAlignment.Center,
			Parent = row,
		}).TextYAlignment = Enum.TextYAlignment.Center
	end

	sectionHeader("2 · PICK A GIFT (bought with Robux, delivered to them)")
	for key, def in MonetizationConfig.Products do
		if def.Giftable then
			order += 1
			local emoji, accent = productEmoji(def)
			local configured = def.ProductId ~= 0

			local row = Components.Row(sendScroll :: Instance, 52)
			row.Size = UDim2.new(1, -8, 0, 52)
			row.LayoutOrder = order

			local chip = Components.IconChip({ Emoji = emoji, Color = accent, Size = 34, Parent = row })
			chip.Position = UDim2.fromOffset(10, 9)

			Components.Label({
				Text = def.DisplayName,
				Size = UDim2.new(0.55, 0, 1, 0),
				Position = UDim2.fromOffset(54, 0),
				TextSize = 12,
				Parent = row,
			}).TextYAlignment = Enum.TextYAlignment.Center

			local button = Components.Button({
				Text = configured and "GIFT 🎁" or "SOON",
				Size = UDim2.fromOffset(96, 32),
				Position = UDim2.new(1, -106, 0.5, -16),
				Color = configured and Theme.Colors.Purple or Theme.Colors.Raised,
				TextSize = 11,
				Parent = row,
				OnClick = function()
					if not configured then
						return
					end
					if not selectedRecipient then
						Controllers.NotificationController:Toast("error", "Pick a player first!", true)
						return
					end
					Remotes.GetEvent("Monetization", "PromptProduct"):FireServer(key, selectedRecipient)
				end,
			})
			if not configured then
				button.TextColor3 = Theme.Colors.TextFaint
			end
		end
	end
end

local function buildPanel(parent: Instance): Frame
	local panel, content = Components.Panel({
		Title = "Gifts",
		Subtitle = Theme.PanelSubtitles.Gifts,
		Emoji = Theme.EmojiIcons.Gifts,
		Accent = Theme.Colors.Purple,
		Size = UDim2.fromScale(0.5, 0.72),
		Parent = parent,
		OnClose = function()
			Controllers.UIController:ClosePanel("Gifts")
		end,
	})

	local receivedHolder = Instance.new("Frame")
	local sendHolder = Instance.new("Frame")

	local tabs = Components.TabPills({
		Tabs = {
			{ Id = "Received", Label = "Received" },
			{ Id = "Send", Label = "Send a Gift" },
		},
		Active = activeTab,
		Parent = content,
		OnSelect = function(id)
			activeTab = id
			receivedHolder.Visible = id == "Received"
			sendHolder.Visible = id == "Send"
			if id == "Received" then
				rebuildReceived()
			else
				rebuildSend()
			end
		end,
	})
	tabs.Size = UDim2.new(1, 0, 0, 34)

	receivedHolder.Name = "ReceivedHolder"
	receivedHolder.Position = UDim2.fromOffset(0, 42)
	receivedHolder.Size = UDim2.new(1, 0, 1, -42)
	receivedHolder.BackgroundTransparency = 1
	receivedHolder.Parent = content
	receivedScroll = Components.ScrollingList(receivedHolder)

	sendHolder.Name = "SendHolder"
	sendHolder.Position = UDim2.fromOffset(0, 42)
	sendHolder.Size = UDim2.new(1, 0, 1, -42)
	sendHolder.BackgroundTransparency = 1
	sendHolder.Visible = false
	sendHolder.Parent = content
	sendScroll = Components.ScrollingList(sendHolder)

	panel.Visible = false
	return panel
end

function GiftController:Init(controllers)
	Controllers = controllers
end

function GiftController:Start()
	Controllers.UIController:RegisterPanel("Gifts", buildPanel, {
		Icon = "Gifts", Label = "Gifts", Placement = "Rail",
		OnOpen = function()
			if activeTab == "Send" then
				rebuildSend()
			else
				rebuildReceived()
			end
		end,
	})

	Remotes.GetEvent("Gifts", "InboxUpdated").OnClientEvent:Connect(rebuildReceived)
	local function refreshBadge()
		local inbox = Controllers.DataController:Get("GiftsInbox") or {}
		Controllers.UIController:SetBadge("Gifts", #inbox)
	end
	Controllers.DataController.Changed:Connect(function(key: string)
		if key == "GiftsInbox" then
			rebuildReceived()
			refreshBadge()
		end
	end)
	Controllers.DataController.Loaded:Connect(refreshBadge)
end

return GiftController
