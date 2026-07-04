--!strict
-- TradeController: Trade modal (design: two offer boxes with 2x2 slots --
-- yours cyan-tinted, theirs gold-tinted -- ⇄ divider, offer-changed warning
-- banner, ghost Cancel + gold Confirm). State is fully server-owned; this
-- file only renders TradeState and sends intents.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CompanionConfig = require(Shared.config.CompanionConfig)
local GameConfig = require(Shared.config.GameConfig)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)

local TradeController = {}

local Controllers: any
local player = Players.LocalPlayer

local pickerHolder: Frame?
local pickerScroll: ScrollingFrame?
local tradeFrame: Frame?
local myOfferGrid: Frame?
local theirOfferGrid: Frame?
local myOfferTitle: TextLabel?
local theirOfferTitle: TextLabel?
local inventoryScroll: ScrollingFrame?
local warningBar: Frame?
local confirmButton: TextButton?
local currentState: any = nil
local prevHadConfirm = false

local SLOTS_PER_SIDE = GameConfig.Trade.MaxItemsPerSide

local function companionLabel(id: string, shiny: boolean?): (string, Color3)
	local def = CompanionConfig.Companions[id]
	if not def then
		return id, Theme.Colors.TextPrimary
	end
	local rarityColor = (Theme.RarityColors :: any)[def.Rarity] or Theme.Colors.TextPrimary
	return (shiny and "✨ " or "") .. def.DisplayName, rarityColor
end

-- ---------------------------------------------------------------------------
-- Player picker (no active trade)
-- ---------------------------------------------------------------------------
local function rebuildPicker()
	if not pickerScroll then
		return
	end
	for _, child in pickerScroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local order = 0
	for _, other in Players:GetPlayers() do
		if other ~= player then
			order += 1
			local row = Components.Row(pickerScroll :: Instance, 46)
			row.Size = UDim2.new(1, 0, 0, 46)
			row.LayoutOrder = order

			local avatar = Instance.new("ImageLabel")
			avatar.Size = UDim2.fromOffset(32, 32)
			avatar.Position = UDim2.fromOffset(10, 7)
			avatar.BackgroundColor3 = Theme.Colors.Raised
			Components.ApplyCorner(avatar, UDim.new(1, 0))
			avatar.Parent = row
			task.spawn(function()
				local ok, thumb = pcall(function()
					return Players:GetUserThumbnailAsync(other.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
				end)
				if ok and avatar.Parent then
					avatar.Image = thumb
				end
			end)

			Components.Label({
				Text = other.DisplayName,
				Size = UDim2.new(0.5, 0, 1, 0),
				Position = UDim2.fromOffset(52, 0),
				TextSize = 12,
				Parent = row,
			}).TextYAlignment = Enum.TextYAlignment.Center
			Components.Button({
				Text = "Trade",
				Size = UDim2.fromOffset(84, 30),
				Position = UDim2.new(1, -94, 0.5, -15),
				Color = Theme.Colors.Blue,
				TextSize = 11,
				Parent = row,
				OnClick = function()
					Remotes.GetEvent("Trading", "RequestTrade"):FireServer(other.UserId)
				end,
			})
		end
	end
	if order == 0 then
		local row = Components.Row(pickerScroll :: Instance, 46)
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
end

-- ---------------------------------------------------------------------------
-- Offer slot grids (2x2, dashed empty slots per design)
-- ---------------------------------------------------------------------------
local function fillOfferGrid(grid: Frame, entries: { any }, removable: boolean)
	for _, child in grid:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for slotIndex = 1, SLOTS_PER_SIDE do
		local entry = entries[slotIndex]
		local slot = Instance.new("Frame")
		slot.Name = "Slot" .. slotIndex
		slot.BackgroundColor3 = entry and Theme.Colors.Well or Theme.Colors.PanelDeep
		slot.BackgroundTransparency = entry and 0.1 or 0.55
		slot.LayoutOrder = slotIndex
		Components.ApplyCorner(slot, UDim.new(0, 12))
		local stroke = Components.Hairline(slot, entry and 0.88 or 0.86)
		if not entry then
			stroke.LineJoinMode = Enum.LineJoinMode.Round
		end
		slot.Parent = grid

		if entry then
			local text, color = companionLabel(entry.Id, entry.Shiny)
			Components.Label({
				Text = "🐾",
				Size = UDim2.new(1, 0, 0, 26),
				Position = UDim2.new(0, 0, 0.5, -26),
				TextSize = 20,
				XAlign = Enum.TextXAlignment.Center,
				Parent = slot,
			})
			local nameLabel = Components.Label({
				Text = text,
				Size = UDim2.new(1, -8, 0, 16),
				Position = UDim2.new(0, 4, 0.5, 4),
				TextSize = 10,
				Color = color,
				XAlign = Enum.TextXAlignment.Center,
				Parent = slot,
			})
			nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
			if removable then
				local remove = Instance.new("TextButton")
				remove.AnchorPoint = Vector2.new(1, 0)
				remove.Position = UDim2.new(1, -4, 0, 4)
				remove.Size = UDim2.fromOffset(20, 20)
				remove.BackgroundTransparency = 1
				remove.Font = Theme.FontBold
				remove.Text = "✕"
				remove.TextSize = 12
				remove.TextColor3 = Theme.Colors.Danger
				remove.Parent = slot
				remove.Activated:Connect(function()
					Remotes.GetEvent("Trading", "RemoveItem"):FireServer(entry.Uid)
				end)
			end
		else
			Components.Label({
				Text = removable and "+ Add Item" or "Empty",
				Size = UDim2.fromScale(1, 1),
				TextSize = 10,
				Bold = false,
				Color = Theme.Colors.TextFaint,
				XAlign = Enum.TextXAlignment.Center,
				Parent = slot,
			}).TextYAlignment = Enum.TextYAlignment.Center
		end
	end
end

local function rebuildTradeView()
	local Data = Controllers.DataController
	if not tradeFrame or not currentState then
		return
	end
	tradeFrame.Visible = true
	if pickerHolder then
		pickerHolder.Visible = false
	end

	local companions = Data:Get("Companions") or {}
	local myEntries = {}
	for _, uid in currentState.MyOffer do
		local record = companions[uid]
		if record then
			table.insert(myEntries, { Uid = uid, Id = record.Id, Shiny = record.Shiny })
		end
	end
	fillOfferGrid(myOfferGrid :: Frame, myEntries, true)
	fillOfferGrid(theirOfferGrid :: Frame, currentState.TheirOfferInfo or {}, false)

	if myOfferTitle then
		myOfferTitle.Text = "Your Offer" .. (currentState.MyConfirm and "  ✓ Confirmed" or "")
	end
	if theirOfferTitle then
		theirOfferTitle.Text = `{currentState.PartnerName}'s Offer` .. (currentState.TheirConfirm and "  ✓ Confirmed" or "")
	end

	-- tradable inventory (tap to add)
	local inv = inventoryScroll :: ScrollingFrame
	for _, child in inv:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local order = 0
	for uid, record in companions do
		local def = CompanionConfig.Companions[record.Id]
		if def and def.Tradable and not table.find(currentState.MyOffer, uid) then
			order += 1
			local row = Instance.new("Frame")
			row.Size = UDim2.fromOffset(150, 34)
			row.BackgroundTransparency = 1
			row.LayoutOrder = order
			row.Parent = inv
			local text, color = companionLabel(record.Id, record.Shiny)
			local addButton = Components.Button({
				Text = "+ " .. text,
				Size = UDim2.fromScale(1, 1),
				Color = Theme.Colors.Raised,
				TextSize = 10,
				Parent = row,
				OnClick = function()
					Remotes.GetEvent("Trading", "OfferItem"):FireServer(uid)
				end,
			})
			addButton.TextColor3 = color
		end
	end

	-- warning banner: confirmations were reset by an offer change
	local hasConfirm = currentState.MyConfirm or currentState.TheirConfirm
	if warningBar then
		warningBar.Visible = prevHadConfirm and not hasConfirm
	end
	prevHadConfirm = hasConfirm

	if confirmButton then
		confirmButton.Text = currentState.MyConfirm and "Unconfirm" or "Confirm Trade"
	end
end

local function clearTradeView()
	currentState = nil
	prevHadConfirm = false
	if tradeFrame then
		tradeFrame.Visible = false
	end
	if warningBar then
		warningBar.Visible = false
	end
	if pickerHolder then
		pickerHolder.Visible = true
		rebuildPicker()
	end
end

-- ---------------------------------------------------------------------------
-- Panel construction
-- ---------------------------------------------------------------------------
local function buildOfferBox(parent: Instance, xScale: number, accent: Color3): (Frame, TextLabel, Frame)
	local box = Instance.new("Frame")
	box.Position = UDim2.new(xScale, xScale > 0 and 24 or 0, 0, 0)
	box.Size = UDim2.new(0.5, -24, 1, 0)
	box.BackgroundColor3 = Theme.Colors.Panel
	box.BackgroundTransparency = 0.04
	Components.ApplyCorner(box, UDim.new(0, 16))
	Components.ColorStroke(box, accent, 0.7)
	box.Parent = parent

	local title = Components.Label({
		Text = "Offer",
		Size = UDim2.new(1, -24, 0, 20),
		Position = UDim2.fromOffset(12, 8),
		TextSize = 12,
		Color = accent,
		Parent = box,
	})

	local grid = Instance.new("Frame")
	grid.Position = UDim2.fromOffset(12, 34)
	grid.Size = UDim2.new(1, -24, 1, -46)
	grid.BackgroundTransparency = 1
	grid.Parent = box
	local layout = Instance.new("UIGridLayout")
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.CellSize = UDim2.new(0.5, -10, 0.5, -10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	return box, title, grid
end

local function buildPanel(parent: Instance): Frame
	local panel, content = Components.Panel({
		Title = "Trade",
		Subtitle = Theme.PanelSubtitles.Trade,
		Emoji = Theme.EmojiIcons.Trade,
		Accent = Theme.Colors.Blue,
		Size = UDim2.fromScale(0.62, 0.84),
		Parent = parent,
		OnClose = function()
			Remotes.GetEvent("Trading", "CancelTrade"):FireServer()
			Controllers.UIController:ClosePanel("Trade")
		end,
	})

	-- picker (shown when no active trade)
	pickerHolder = Instance.new("Frame")
	pickerHolder.Size = UDim2.fromScale(1, 1)
	pickerHolder.BackgroundTransparency = 1
	pickerHolder.Parent = content
	Components.Label({
		Text = "Pick a player to trade with:",
		Size = UDim2.new(1, 0, 0, 22),
		TextSize = 11,
		Bold = false,
		Color = Theme.Colors.TextMuted,
		Parent = pickerHolder,
	})
	local pickerListHolder = Instance.new("Frame")
	pickerListHolder.Position = UDim2.fromOffset(0, 26)
	pickerListHolder.Size = UDim2.new(1, 0, 1, -26)
	pickerListHolder.BackgroundTransparency = 1
	pickerListHolder.Parent = pickerHolder
	pickerScroll = Components.ScrollingList(pickerListHolder)

	-- active trade view
	tradeFrame = Instance.new("Frame")
	tradeFrame.Size = UDim2.fromScale(1, 1)
	tradeFrame.BackgroundTransparency = 1
	tradeFrame.Visible = false
	tradeFrame.Parent = content

	local offersHolder = Instance.new("Frame")
	offersHolder.Size = UDim2.new(1, 0, 0.52, 0)
	offersHolder.BackgroundTransparency = 1
	offersHolder.Parent = tradeFrame

	local _, myTitle, myGrid = buildOfferBox(offersHolder, 0, Theme.Colors.Accent)
	local _, theirTitle, theirGrid = buildOfferBox(offersHolder, 0.5, Theme.Colors.Gold)
	myOfferTitle, myOfferGrid = myTitle, myGrid
	theirOfferTitle, theirOfferGrid = theirTitle, theirGrid

	-- ⇄ between the boxes
	local swap = Components.Label({
		Text = "⇄",
		Size = UDim2.fromOffset(48, 48),
		Position = UDim2.new(0.5, -24, 0.26, -24),
		TextSize = 22,
		Color = Theme.Colors.TextFaint,
		XAlign = Enum.TextXAlignment.Center,
		Parent = tradeFrame,
	})
	swap.TextYAlignment = Enum.TextYAlignment.Center
	swap.ZIndex = 3

	-- inventory strip (tap to add)
	Components.Label({
		Text = "YOUR TRADABLE COMPANIONS — tap to add",
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.new(0, 0, 0.52, 8),
		TextSize = 9,
		Color = Theme.Colors.TextMuted,
		Parent = tradeFrame,
	})
	local invHolder = Instance.new("Frame")
	invHolder.Position = UDim2.new(0, 0, 0.52, 28)
	invHolder.Size = UDim2.new(1, 0, 0, 40)
	invHolder.BackgroundTransparency = 1
	invHolder.Parent = tradeFrame
	local invScroll = Instance.new("ScrollingFrame")
	invScroll.Size = UDim2.fromScale(1, 1)
	invScroll.BackgroundTransparency = 1
	invScroll.BorderSizePixel = 0
	invScroll.ScrollBarThickness = 4
	invScroll.ScrollBarImageColor3 = Theme.Colors.Accent
	invScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	invScroll.CanvasSize = UDim2.new()
	invScroll.ScrollingDirection = Enum.ScrollingDirection.X
	invScroll.Parent = invHolder
	local invLayout = Instance.new("UIListLayout")
	invLayout.FillDirection = Enum.FillDirection.Horizontal
	invLayout.Padding = UDim.new(0, 8)
	invLayout.SortOrder = Enum.SortOrder.LayoutOrder
	invLayout.Parent = invScroll
	inventoryScroll = invScroll

	-- offer-changed warning banner
	warningBar = Instance.new("Frame")
	warningBar.Size = UDim2.new(1, 0, 0, 34)
	warningBar.Position = UDim2.new(0, 0, 1, -92)
	warningBar.BackgroundColor3 = Color3.fromRGB(58, 44, 16) -- #3a2c10
	warningBar.Visible = false
	Components.ApplyCorner(warningBar, UDim.new(0, 10))
	Components.ColorStroke(warningBar, Theme.Colors.Gold, 0.72)
	warningBar.Parent = tradeFrame
	Components.Label({
		Text = "⚠ Offer changed — confirmations were reset. Review before confirming.",
		Size = UDim2.new(1, -24, 1, 0),
		Position = UDim2.fromOffset(12, 0),
		TextSize = 11,
		Bold = false,
		Color = Theme.Colors.Gold,
		Parent = warningBar,
	}).TextYAlignment = Enum.TextYAlignment.Center

	-- bottom actions: ghost Cancel + gold Confirm (design)
	local cancel = Components.Button({
		Text = "Cancel",
		Variant = "ghost",
		Size = UDim2.fromOffset(110, 40),
		Position = UDim2.new(1, -264, 1, -44),
		TextSize = 12,
		Parent = tradeFrame,
		OnClick = function()
			Remotes.GetEvent("Trading", "CancelTrade"):FireServer()
		end,
	})
	cancel.Name = "CancelButton"

	confirmButton = Components.Button({
		Text = "Confirm Trade",
		Variant = "gold",
		Size = UDim2.fromOffset(142, 40),
		Position = UDim2.new(1, -146, 1, -44),
		TextSize = 12,
		Parent = tradeFrame,
		OnClick = function()
			if currentState then
				Remotes.GetEvent("Trading", "SetConfirm"):FireServer(not currentState.MyConfirm)
			end
		end,
	})

	panel.Visible = false
	return panel
end

function TradeController:Init(controllers)
	Controllers = controllers
end

function TradeController:Start()
	if not GameConfig.Flags.TradingEnabled then
		return -- trading dormant: no rail button, no remote listeners
	end
	Controllers.UIController:RegisterPanel("Trade", buildPanel, {
		Icon = "Trade", Label = "Trade", Placement = "Rail",
		OnOpen = function()
			if currentState then
				rebuildTradeView()
			else
				clearTradeView()
			end
		end,
	})

	Remotes.GetEvent("Trading", "TradeState").OnClientEvent:Connect(function(state)
		currentState = state
		if state then
			Controllers.UIController:OpenPanel("Trade")
			rebuildTradeView()
		else
			clearTradeView()
		end
	end)

	Remotes.GetEvent("Trading", "TradeRequestReceived").OnClientEvent:Connect(function(fromUserId, fromName)
		Controllers.NotificationController:Toast("info", `{fromName} wants to trade!`, true)
		local gui = Controllers.UIController:GetScreenGui()
		local dialog, content = Components.Panel({
			Title = "Trade Request",
			Subtitle = `{fromName} wants to trade with you`,
			Emoji = "🔄",
			Accent = Theme.Colors.Blue,
			Size = UDim2.fromScale(0.3, 0.26),
			Parent = gui,
		})
		Components.Button({
			Text = "Accept",
			Size = UDim2.new(0.46, 0, 0, 40),
			Position = UDim2.new(0.02, 0, 0.35, 0),
			Color = Theme.Colors.Accent,
			Parent = content,
			OnClick = function()
				Remotes.GetEvent("Trading", "RespondRequest"):FireServer(fromUserId, true)
				dialog:Destroy()
			end,
		})
		Components.Button({
			Text = "Decline",
			Variant = "ghost",
			Size = UDim2.new(0.46, 0, 0, 40),
			Position = UDim2.new(0.52, 0, 0.35, 0),
			Parent = content,
			OnClick = function()
				Remotes.GetEvent("Trading", "RespondRequest"):FireServer(fromUserId, false)
				dialog:Destroy()
			end,
		})
		task.delay(30, function()
			if dialog.Parent then
				dialog:Destroy()
			end
		end)
	end)

	Controllers.DataController.Changed:Connect(function(key: string)
		if key == "Companions" and currentState then
			rebuildTradeView()
		end
	end)
end

return TradeController
