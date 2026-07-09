--!strict
-- ShopController: premium Shop modal matching the approved design --
-- tab pills (Gamepasses/Boosts/Gems/Coins/Bundles), a limited-offer banner,
-- and a 3-column product card grid with tag badges.
-- All purchases stay server-side (PromptGamePass / PromptProduct).

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MonetizationConfig = require(Shared.config.MonetizationConfig)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)

local ShopController = {}

local Controllers: any
local gridScroll: ScrollingFrame?
local activeTab = "Gamepasses"

local TABS = {
	{ Id = "Gamepasses", Label = "Gamepasses" },
	{ Id = "Boosts", Label = "Boosts" },
	{ Id = "Gems", Label = "Forge Coins" },
	{ Id = "Coins", Label = "Coins" },
	{ Id = "Bundles", Label = "Bundles" },
}

-- Optional per-item tag badges shown floating over the card top (design:
-- POPULAR gold / BEST VALUE purple). Keyed by config key.
local ITEM_TAGS: { [string]: { Text: string, Color: Color3 } } = {
	DoubleCoins = { Text = "POPULAR", Color = Theme.Colors.Gold },
	VIP = { Text = "BEST VALUE", Color = Theme.Colors.Purple },
	Gems_Medium = { Text = "POPULAR", Color = Theme.Colors.Gold },
	Gems_Large = { Text = "BEST VALUE", Color = Theme.Colors.Purple },
	Coins_Medium = { Text = "POPULAR", Color = Theme.Colors.Gold },
	Coins_Large = { Text = "BEST VALUE", Color = Theme.Colors.Purple },
}

-- ██ PASTE PREMIUM CARD ART HERE (optional) ██ keyed by item key OR by tab id
-- (tab = fallback for every card in that tab). A transparent/opaque PNG that
-- fills the card behind the content. Empty = the code accent card.
local CARD_IMAGES: { [string]: string } = {
	-- VIP = "rbxassetid://0",
	-- Gamepasses = "rbxassetid://0",
}

type ShopItem = {
	Key: string,
	Name: string,
	Desc: string,
	Emoji: string,
	Accent: Color3,
	Configured: boolean,
	Owned: boolean,
	IsPass: boolean,
	FCPrice: number?,
}

local function itemsForTab(tab: string): { ShopItem }
	local owned = Controllers.DataController.Passes
	local items: { ShopItem } = {}

	local function addProduct(key: string, def: any, emoji: string, accent: Color3)
		table.insert(items, {
			Key = key, Name = def.DisplayName, Desc = def.Description,
			Emoji = emoji, Accent = accent,
			Configured = def.ProductId ~= 0, Owned = false, IsPass = false,
		})
	end

	if tab == "Gamepasses" then
		-- per-pass accent so the grid is colorful (not a wall of gold)
		local passAccents: { [string]: Color3 } = {
			ExtraCompanionSlots = Theme.Colors.Blue,
			DoubleCoins = Theme.Colors.Success,
			DoubleEnergy = Theme.Colors.Success,
			AutoSell = Theme.Colors.Blue,
			FastHatch = Theme.Colors.Purple,
			TripleHatch = Theme.Colors.Purple,
			VIP = Theme.Colors.Gold,
		}
		for key, def in MonetizationConfig.GamePasses do
			table.insert(items, {
				Key = key, Name = def.DisplayName, Desc = def.Description,
				Emoji = "🎖️", Accent = passAccents[key] or Theme.Colors.Gold,
				Configured = def.PassId ~= 0, Owned = owned[key] == true, IsPass = true,
				FCPrice = def.FCPrice,
			})
		end
	elseif tab == "Boosts" then
		for key, def in MonetizationConfig.Products do
			if def.Grant.BoostId then
				addProduct(key, def, "⚡", Theme.Colors.Accent)
			end
		end
	elseif tab == "Gems" then
		for key, def in MonetizationConfig.Products do
			if def.Grant.Currency == "Gems" then
				addProduct(key, def, "💎", Theme.Colors.Purple)
			end
		end
	elseif tab == "Coins" then
		for key, def in MonetizationConfig.Products do
			if def.Grant.Currency == "Coins" then
				addProduct(key, def, "🪙", Theme.Colors.Gold)
			end
		end
	elseif tab == "Bundles" then
		for key, def in MonetizationConfig.Products do
			if def.Grant.Special ~= nil or def.Grant.Currency == "EventTokens" then
				addProduct(key, def, "🎁", Theme.Colors.Purple)
			end
		end
	end

	table.sort(items, function(a, b)
		return a.Name < b.Name
	end)
	return items
end

local function buyItem(item: ShopItem)
	if item.IsPass then
		Remotes.GetEvent("Monetization", "PromptGamePass"):FireServer(item.Key)
	else
		Remotes.GetEvent("Monetization", "PromptProduct"):FireServer(item.Key)
	end
end

local function buyPassWithFC(item: ShopItem)
	Remotes.GetEvent("Monetization", "BuyPassWithFC"):FireServer(item.Key)
end

-- Product card (design: centered icon chip, name, desc, full-width price
-- button, floating tag badge).
local function buildCard(parent: Instance, order: number, item: ShopItem)
	local accent = item.Accent
	-- CANDY: accent-dominant body, thick outline, accent rim (premium look)
	local card = Instance.new("Frame")
	card.Name = item.Key
	card.BackgroundColor3 = accent:Lerp(Theme.Colors.PanelDeep, 0.42)
	card.BackgroundTransparency = 0
	card.LayoutOrder = order
	card.ClipsDescendants = false
	Components.ApplyCorner(card, UDim.new(0, 16))
	Components.ColorStroke(card, accent, 0.12, 2)
	Components.Outline(card, 3)
	Theme.ApplyGradient(card, 0.16)
	card.Parent = parent

	-- pasteable premium card art (per item, else per tab). Rounds itself so we
	-- don't need to clip the card (which would cut off the top tag ribbon).
	local imgId = CARD_IMAGES[item.Key] or CARD_IMAGES[activeTab]
	if imgId and imgId ~= "" and imgId ~= "rbxassetid://0" then
		local art = Instance.new("ImageLabel")
		art.Name = "CardArt"
		art.BackgroundTransparency = 1
		art.Size = UDim2.fromScale(1, 1)
		art.ScaleType = Enum.ScaleType.Crop
		art.Image = imgId
		art.ZIndex = 0
		Components.ApplyCorner(art, UDim.new(0, 16))
		art.Parent = card
	end

	-- top tag ribbon: sits at the very top, only ~2px above the card edge so the
	-- GridList's 6px top padding keeps it from clipping on the first row.
	local tag = ITEM_TAGS[item.Key]
	if tag then
		local badge = Instance.new("TextLabel")
		badge.AnchorPoint = Vector2.new(0.5, 0)
		badge.Position = UDim2.new(0.5, 0, 0, -2)
		badge.Size = UDim2.fromOffset(0, 20)
		badge.AutomaticSize = Enum.AutomaticSize.X
		badge.BackgroundColor3 = tag.Color
		badge.Font = Theme.FontBold
		badge.Text = "  " .. tag.Text .. "  "
		badge.TextSize = 11
		badge.TextColor3 = Color3.new(1, 1, 1)
		badge.TextStrokeColor3 = Theme.Colors.Outline
		badge.TextStrokeTransparency = 0.4
		badge.ZIndex = 5
		Components.ApplyCorner(badge, UDim.new(1, 0))
		Components.Outline(badge, 2)
		badge.Parent = card
	end

	local chip = Components.IconChip({
		Emoji = item.Emoji,
		Color = accent,
		Size = 46,
		Parent = card,
	})
	chip.AnchorPoint = Vector2.new(0.5, 0)
	chip.Position = UDim2.new(0.5, 0, 0, 20)
	chip.ZIndex = 3

	-- bigger, bold, outlined title
	local name = Components.Label({
		Text = item.Name,
		Size = UDim2.new(1, -12, 0, 22),
		Position = UDim2.fromOffset(6, 72),
		TextSize = 16,
		Color = Color3.new(1, 1, 1),
		XAlign = Enum.TextXAlignment.Center,
		Parent = card,
	})
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.TextStrokeColor3 = Theme.Colors.Outline
	name.TextStrokeTransparency = 0.4
	name.ZIndex = 3

	local desc = Components.Label({
		Text = item.Desc,
		Size = UDim2.new(1, -20, 0, 30),
		Position = UDim2.fromOffset(10, 96),
		TextSize = 10,
		Bold = false,
		Color = Theme.Colors.TextPrimary,
		XAlign = Enum.TextXAlignment.Center,
		Parent = card,
	})
	desc.TextTruncate = Enum.TextTruncate.AtEnd
	desc.ZIndex = 3

	-- ownership short-circuits everything to a single OWNED button
	if item.Owned then
		local owned = Components.Button({
			Text = "OWNED",
			Size = UDim2.new(1, -20, 0, 30),
			Position = UDim2.new(0, 10, 1, -38),
			Color = Theme.Colors.Raised,
			TextSize = 12,
			Parent = card,
		})
		owned.TextColor3 = Theme.Colors.TextMuted
		owned.ZIndex = 3
		return
	end

	-- passes get TWO buy options: Robux (real gamepass) + FC (Forge Coins);
	-- everything else keeps one Robux button.
	local hasFC = item.IsPass and item.FCPrice ~= nil
	if hasFC then
		local robux = Components.Button({
			Text = item.Configured and "Robux" or "SOON",
			Size = UDim2.new(0.5, -13, 0, 30),
			Position = UDim2.new(0, 10, 1, -38),
			Color = item.Configured and Theme.Colors.Blue or Theme.Colors.Raised,
			TextSize = 12,
			Parent = card,
			OnClick = function()
				if item.Configured then
					buyItem(item)
				end
			end,
		})
		robux.ZIndex = 3
		if not item.Configured then
			robux.TextColor3 = Theme.Colors.TextMuted
		end
		local fc = Components.Button({
			Text = `{item.FCPrice} FC`,
			Size = UDim2.new(0.5, -13, 0, 30),
			Position = UDim2.new(0.5, 3, 1, -38),
			Color = Theme.Colors.Gold,
			TextSize = 12,
			Parent = card,
			OnClick = function()
				buyPassWithFC(item)
			end,
		})
		fc.ZIndex = 3
		return
	end

	-- single button (products / passes without an FC price)
	local buttonText = if item.Configured then "BUY" else "COMING SOON"
	local buy = Components.Button({
		Text = buttonText,
		Size = UDim2.new(1, -20, 0, 30),
		Position = UDim2.new(0, 10, 1, -38),
		Color = item.Configured and Theme.Colors.BuyGreen or Theme.Colors.Raised,
		TextSize = 12,
		Parent = card,
		OnClick = function()
			if item.Configured then
				buyItem(item)
			end
		end,
	})
	buy.ZIndex = 3
	if not item.Configured then
		buy.TextColor3 = Theme.Colors.TextMuted
	end
end

local function rebuildGrid()
	if not gridScroll then
		return
	end
	for _, child in gridScroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i, item in itemsForTab(activeTab) do
		buildCard(gridScroll :: Instance, i, item)
	end
end

-- Limited-offer banner (design: purple gradient, gold LIMITED OFFER kicker).
-- Content comes from the first configured Bundles product so it stays real.
local function buildOfferBanner(parent: Instance): Frame
	local banner = Instance.new("Frame")
	banner.Name = "OfferBanner"
	banner.Size = UDim2.new(1, 0, 0, 74)
	banner.BackgroundColor3 = Color3.fromRGB(58, 37, 96) -- #3a2560
	Components.ApplyCorner(banner, UDim.new(0, 16))
	Components.ColorStroke(banner, Theme.Colors.Purple, 0.65)
	banner.Parent = parent

	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 15
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(58, 37, 96)), -- #3a2560
		ColorSequenceKeypoint.new(1, Color3.fromRGB(26, 47, 87)), -- #1a2f57
	})
	gradient.Parent = banner

	Components.Label({
		Text = "LIMITED OFFER",
		Size = UDim2.new(0.7, 0, 0, 14),
		Position = UDim2.fromOffset(18, 10),
		TextSize = 9,
		Color = Theme.Colors.Gold,
		Parent = banner,
	})
	Components.Label({
		Text = "Gift Bundle — Boost a Friend!",
		Size = UDim2.new(0.72, 0, 0, 22),
		Position = UDim2.fromOffset(18, 26),
		TextSize = 16,
		Color = Color3.new(1, 1, 1),
		Parent = banner,
	})
	Components.Label({
		Text = MonetizationConfig.Products.GiftBoostPack.Description,
		Size = UDim2.new(0.72, 0, 0, 16),
		Position = UDim2.fromOffset(18, 48),
		TextSize = 11,
		Bold = false,
		Color = Color3.fromRGB(201, 184, 238), -- #c9b8ee
		Parent = banner,
	})

	local configured = MonetizationConfig.Products.GiftBoostPack.ProductId ~= 0
	Components.Button({
		Text = configured and "BUY" or "SOON",
		Variant = "gold",
		Size = UDim2.fromOffset(92, 40),
		Position = UDim2.new(1, -108, 0.5, -20),
		TextSize = 13,
		Parent = banner,
		OnClick = function()
			if configured then
				Remotes.GetEvent("Monetization", "PromptProduct"):FireServer("GiftBoostPack")
			end
		end,
	})
	return banner
end

local function buildPanel(parent: Instance): Frame
	local panel, content = Components.Panel({
		Title = "Shop",
		Subtitle = Theme.PanelSubtitles.Shop,
		Emoji = Theme.EmojiIcons.Shop,
		Accent = Theme.Colors.Gold,
		Size = UDim2.fromScale(0.7, 0.85),
		Parent = parent,
		OnClose = function()
			Controllers.UIController:ClosePanel("Shop")
		end,
	})

	local tabs = Components.TabPills({
		Tabs = TABS,
		Active = activeTab,
		Parent = content,
		OnSelect = function(id)
			activeTab = id
			rebuildGrid()
		end,
	})
	tabs.Position = UDim2.fromOffset(0, 0)

	local banner = buildOfferBanner(content)
	banner.Position = UDim2.fromOffset(0, 44)

	local gridHolder = Instance.new("Frame")
	gridHolder.Position = UDim2.fromOffset(0, 130)
	gridHolder.Size = UDim2.new(1, 0, 1, -130)
	gridHolder.BackgroundTransparency = 1
	gridHolder.Parent = content
	gridScroll = Components.GridList(gridHolder, 3, 172)

	panel.Visible = false
	return panel
end

function ShopController:Init(controllers)
	Controllers = controllers
end

function ShopController:Start()
	Controllers.UIController:RegisterPanel("Shop", buildPanel, {
		Icon = "Shop", Label = "Shop", Placement = "Rail",
		OnOpen = rebuildGrid,
	})
	Controllers.DataController.PassesChanged:Connect(rebuildGrid)

	Remotes.GetEvent("Monetization", "PurchaseGranted").OnClientEvent:Connect(function(productKey)
		local def = MonetizationConfig.Products[productKey]
		if def then
			if Controllers.SoundController then
				Controllers.SoundController:Play("Purchase")
			end
			Controllers.NotificationController:Toast("reward", `Purchased: {def.DisplayName}!`, true)
		end
	end)
end

return ShopController
