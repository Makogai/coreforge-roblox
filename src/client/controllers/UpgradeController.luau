--!strict
-- UpgradeController: premium Upgrades modal (card grid) + Upgrade NPC prompt.
-- Pickaxes are NOT here anymore -- they live at a physical Pickaxe Smith stand
-- (see PickaxeShopController) so players must walk to it.

local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local UpgradeConfig = require(Shared.config.UpgradeConfig)
local FormulaUtil = require(Shared.modules.FormulaUtil)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)
local UpgradeCard = require(script.Parent.Parent.ui.UpgradeCard)
local UpgradePresentation = require(script.Parent.Parent.ui.UpgradePresentation)
local UIAssets = require(script.Parent.Parent.ui.UIAssets)

local UpgradeController = {}

local Controllers: any
local cards: { [string]: UpgradeCard.UpgradeCardRefs } = {}
local refreshGridColumns: (() -> ())?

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

	local scroll, refreshColumns = Components.ResponsiveUpgradeGrid(content)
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
		OnOpen = refreshCards,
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
	end)

	Controllers.DataController.Loaded:Connect(refreshCards)

	Remotes.GetEvent("Upgrades", "PurchaseResult").OnClientEvent:Connect(function(upgradeId, ok, result)
		local card = cards[upgradeId]
		if ok then
			if Controllers.SoundController then
				Controllers.SoundController:Play("Purchase")
			end
			if card then
				card.PulseSuccess()
			end
			refreshCards()
		else
			if Controllers.SoundController then
				Controllers.SoundController:Play("Error")
			end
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
