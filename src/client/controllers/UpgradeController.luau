--!strict
-- UpgradeController: premium Upgrades modal (card grid) + Upgrade NPC prompt.

local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local UpgradeConfig = require(Shared.config.UpgradeConfig)
local FormulaUtil = require(Shared.modules.FormulaUtil)
local Remotes = require(Shared.modules.Remotes)

local PickaxeConfig = require(Shared.config.PickaxeConfig)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)
local UpgradeCard = require(script.Parent.Parent.ui.UpgradeCard)
local UpgradePresentation = require(script.Parent.Parent.ui.UpgradePresentation)
local PickaxeCard = require(script.Parent.Parent.ui.PickaxeCard)
local PickaxePresentation = require(script.Parent.Parent.ui.PickaxePresentation)
local UIAssets = require(script.Parent.Parent.ui.UIAssets)

local UpgradeController = {}

local Controllers: any
local cards: { [string]: UpgradeCard.UpgradeCardRefs } = {}
local pickaxeCards: { [string]: PickaxeCard.PickaxeCardRefs } = {}
local refreshGridColumns: (() -> ())?
local refreshPickaxeColumns: (() -> ())?
local activeTab = "Upgrades"

local function buildCardData(def: typeof(UpgradeConfig.MiningPower)): UpgradeCard.UpgradeCardData
	local Data = Controllers.DataController
	local ascension = Data:Get("AscensionCount") or 0
	local coinLevels = Data:Get("Upgrades") or {}
	local shardLevels = Data:Get("AscensionUpgrades") or {}
	local levels = def.ResetsOnAscension and coinLevels or shardLevels
	local level = levels[def.Id] or 0
	local locked = UpgradePresentation.IsLocked(def.Id, ascension)
	local maxed = level >= def.MaxLevel
	local cost = if maxed then 0 else FormulaUtil.UpgradeCost(def.BaseCost, def.Growth, level)
	local balance = Data:Get(def.Currency) or 0
	local affordable = not locked and not maxed and balance >= cost

	return {
		Id = def.Id,
		DisplayName = def.DisplayName,
		Description = def.Description,
		Level = level,
		MaxLevel = def.MaxLevel,
		Cost = cost,
		Currency = def.Currency,
		Locked = locked,
		LockReason = UpgradePresentation.LockReason(def.Id),
		Affordable = affordable,
		Maxed = maxed,
	}
end

local function refreshCards()
	local Data = Controllers.DataController
	if not Data:IsLoaded() then
		return
	end
	for id, card in cards do
		local def = UpgradeConfig[id]
		if def then
			card.Update(buildCardData(def))
		end
	end
	if refreshGridColumns then
		refreshGridColumns()
	end
end

-- ===========================================================================
-- Pickaxes tab
-- ===========================================================================
local function buildPickaxeCardData(def: PickaxeConfig.PickaxeDef): PickaxeCard.PickaxeCardData
	local Data = Controllers.DataController
	local owned = (Data:Get("Pickaxes") or {})[def.Id]
	local equipped = Data:Get("EquippedPickaxe") == def.Id
	local level = (owned and owned.Level) or 0
	local maxed = level >= def.UpgradeMaxLevel

	local cost: number
	local currency: string
	if not owned then
		cost = def.Price and def.Price.Amount or 0
		currency = def.Price and def.Price.Currency or "Coins"
	elseif maxed then
		cost = 0
		currency = def.UpgradeCurrency
	else
		cost = FormulaUtil.UpgradeCost(def.UpgradeBaseCost, def.UpgradeGrowth, level)
		currency = def.UpgradeCurrency
	end
	local balance = Data:Get(currency) or 0

	return {
		Id = def.Id,
		DisplayName = def.DisplayName,
		Description = def.Description,
		PowerText = string.format("Power ×%.2f  (+%.2f/lv)", PickaxeConfig.Power(def, level), def.PowerPerLevel),
		Owned = owned ~= nil,
		Equipped = equipped,
		Level = level,
		MaxLevel = def.UpgradeMaxLevel,
		Cost = cost,
		Currency = currency,
		Affordable = balance >= cost,
		Maxed = maxed,
	}
end

local function refreshPickaxeCards()
	local Data = Controllers.DataController
	if not Data:IsLoaded() then
		return
	end
	for id, card in pickaxeCards do
		local def = PickaxeConfig.Pickaxes[id]
		if def then
			card.Update(buildPickaxeCardData(def))
		end
	end
	if refreshPickaxeColumns then
		refreshPickaxeColumns()
	end
end

local function tryPickaxeAction(pickaxeId: string, action: string)
	local def = PickaxeConfig.Pickaxes[pickaxeId]
	local card = pickaxeCards[pickaxeId]
	if not def or not card then
		return
	end
	local data = buildPickaxeCardData(def)
	if action == "Buy" then
		if data.Owned then
			return
		end
		if not data.Affordable then
			card.ShakeBuy()
			Controllers.NotificationController:Toast("error", "Not enough " .. data.Currency)
			return
		end
	elseif action == "Upgrade" then
		if not data.Owned or data.Maxed then
			return
		end
		if not data.Affordable then
			card.ShakeBuy()
			Controllers.NotificationController:Toast("error", "Not enough " .. data.Currency)
			return
		end
	elseif action == "Equip" then
		if not data.Owned or data.Equipped then
			return
		end
	end
	Remotes.GetEvent("Pickaxes", action):FireServer(pickaxeId)
end

local function tryPurchase(upgradeId: string)
	local def = UpgradeConfig[upgradeId]
	local card = cards[upgradeId]
	if not def or not card then
		return
	end
	local data = buildCardData(def)
	if data.Locked or data.Maxed then
		return
	end
	if not data.Affordable then
		card.ShakeBuy()
		Controllers.NotificationController:Toast("error", "Not enough currency")
		return
	end
	Remotes.GetEvent("Upgrades", "Purchase"):FireServer(upgradeId)
end

local function buildPanel(parent: Instance): Frame
	local layout = Theme.UpgradeLayout
	local panel, content = Components.Panel({
		Title = "Upgrades",
		Subtitle = Theme.PanelSubtitles.Upgrades,
		Emoji = Theme.EmojiIcons.Upgrades,
		Accent = Theme.Colors.Accent,
		Size = UDim2.fromScale(0.92, 0.86),
		HeaderIconId = Components.ResolveIconId((UIAssets.Upgrades :: any).HeaderIcon),
		Parent = parent,
		OnClose = function()
			Controllers.UIController:ClosePanel("Upgrades")
		end,
	})

	local sizeCap = panel:FindFirstChildOfClass("UISizeConstraint")
	if sizeCap then
		sizeCap.MaxSize = Vector2.new(layout.PanelWidth, layout.PanelHeight)
	end

	-- tabs: coin/shard upgrades | pickaxe gear
	local upgradesHolder = Instance.new("Frame")
	local pickaxesHolder = Instance.new("Frame")

	local tabs = Components.TabPills({
		Tabs = {
			{ Id = "Upgrades", Label = "Upgrades" },
			{ Id = "Pickaxes", Label = "Pickaxes" },
		},
		Active = activeTab,
		Parent = content,
		OnSelect = function(id)
			activeTab = id
			upgradesHolder.Visible = id == "Upgrades"
			pickaxesHolder.Visible = id == "Pickaxes"
			if id == "Upgrades" then
				refreshCards()
			else
				refreshPickaxeCards()
			end
		end,
	})
	tabs.Size = UDim2.new(1, 0, 0, 34)

	upgradesHolder.Name = "UpgradesHolder"
	upgradesHolder.Position = UDim2.fromOffset(0, 42)
	upgradesHolder.Size = UDim2.new(1, 0, 1, -42)
	upgradesHolder.BackgroundTransparency = 1
	upgradesHolder.Parent = content

	local scroll, refreshColumns = Components.ResponsiveUpgradeGrid(upgradesHolder)
	refreshGridColumns = refreshColumns

	for _, def in UpgradePresentation.Sorted() do
		local card = UpgradeCard.Create({
			UpgradeId = def.Id,
			LayoutOrder = def.Order,
			Parent = scroll,
			OnBuy = function()
				tryPurchase(def.Id)
			end,
		})
		cards[def.Id] = card
		card.Update(buildCardData(def))
	end

	pickaxesHolder.Name = "PickaxesHolder"
	pickaxesHolder.Position = UDim2.fromOffset(0, 42)
	pickaxesHolder.Size = UDim2.new(1, 0, 1, -42)
	pickaxesHolder.BackgroundTransparency = 1
	pickaxesHolder.Visible = false
	pickaxesHolder.Parent = content

	local pickaxeScroll, refreshPickCols = Components.ResponsiveUpgradeGrid(pickaxesHolder)
	refreshPickaxeColumns = refreshPickCols

	for _, def in PickaxePresentation.Sorted() do
		local card = PickaxeCard.Create({
			PickaxeId = def.Id,
			LayoutOrder = def.Order,
			Parent = pickaxeScroll,
			OnBuy = function()
				tryPickaxeAction(def.Id, "Buy")
			end,
			OnEquip = function()
				tryPickaxeAction(def.Id, "Equip")
			end,
			OnUpgrade = function()
				tryPickaxeAction(def.Id, "Upgrade")
			end,
		})
		pickaxeCards[def.Id] = card
		card.Update(buildPickaxeCardData(def))
	end

	panel.Visible = false
	return panel
end

function UpgradeController:Init(controllers)
	Controllers = controllers
end

function UpgradeController:Start()
	Controllers.UIController:RegisterPanel("Upgrades", buildPanel, {
		Icon = "Upgrades",
		Label = "Upgrades",
		Placement = "Rail",
		OnOpen = function()
			if activeTab == "Pickaxes" then
				refreshPickaxeCards()
			else
				refreshCards()
			end
		end,
	})

	Controllers.DataController.Changed:Connect(function(key: string)
		if key == "Upgrades"
			or key == "AscensionUpgrades"
			or key == "Coins"
			or key == "CoreShards"
			or key == "AscensionCount"
		then
			refreshCards()
		end
		if key == "Pickaxes" or key == "EquippedPickaxe" or key == "Coins" or key == "Gems" then
			refreshPickaxeCards()
		end
	end)

	Controllers.DataController.Loaded:Connect(refreshCards)

	Remotes.GetEvent("Pickaxes", "Result").OnClientEvent:Connect(function(action, pickaxeId, ok, payload)
		local card = pickaxeCards[pickaxeId]
		if ok then
			if card then
				card.PulseSuccess()
			end
			refreshPickaxeCards()
		else
			if card then
				card.ShakeBuy()
			end
			if payload then
				Controllers.NotificationController:Toast("error", tostring(payload))
			end
		end
	end)

	Remotes.GetEvent("Upgrades", "PurchaseResult").OnClientEvent:Connect(function(upgradeId, ok, result)
		local card = cards[upgradeId]
		if ok then
			if card then
				card.PulseSuccess()
			end
			refreshCards()
		else
			if card then
				card.ShakeBuy()
			end
			Controllers.NotificationController:Toast("error", tostring(result))
		end
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local station = prompt.Parent :: Instance?
		while station and station:GetAttribute("StationType") == nil do
			station = station.Parent
		end
		if station and station:GetAttribute("StationType") == "Upgrade" then
			Controllers.UIController:OpenPanel("Upgrades")
		end
	end)
end

return UpgradeController
