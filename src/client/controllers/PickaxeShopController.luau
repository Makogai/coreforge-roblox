--!strict
-- PickaxeShopController: the Pickaxe Smith panel -- buy / equip / upgrade
-- pickaxes. Deliberately a "Hidden"-placement panel (no menu-rail button):
-- it opens ONLY from the physical PickaxeStand's ProximityPrompt, so players
-- must walk to the stand. Server (PickaxeService) validates every action.

local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local PickaxeConfig = require(Shared.config.PickaxeConfig)
local FormulaUtil = require(Shared.modules.FormulaUtil)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)
local PickaxeCard = require(script.Parent.Parent.ui.PickaxeCard)
local PickaxePresentation = require(script.Parent.Parent.ui.PickaxePresentation)

local PickaxeShopController = {}

local Controllers: any
local pickaxeCards: { [string]: PickaxeCard.PickaxeCardRefs } = {}
local refreshColumns: (() -> ())?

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

local function refreshCards()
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
	if refreshColumns then
		refreshColumns()
	end
end

local function tryAction(pickaxeId: string, action: string)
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

local function buildPanel(parent: Instance): Frame
	local layout = Theme.UpgradeLayout
	local panel, content = Components.Panel({
		Title = "Pickaxe Smith",
		Subtitle = "Buy, equip & upgrade your pickaxes",
		Emoji = "⛏️",
		Accent = Theme.Colors.Gold,
		Size = UDim2.fromScale(0.92, 0.86),
		Parent = parent,
		OnClose = function()
			Controllers.UIController:ClosePanel("Pickaxes")
		end,
	})

	local sizeCap = panel:FindFirstChildOfClass("UISizeConstraint")
	if sizeCap then
		sizeCap.MaxSize = Vector2.new(layout.PanelWidth, layout.PanelHeight)
	end

	local scroll, refresh = Components.ResponsiveUpgradeGrid(content)
	refreshColumns = refresh

	for _, def in PickaxePresentation.Sorted() do
		local card = PickaxeCard.Create({
			PickaxeId = def.Id,
			LayoutOrder = def.Order,
			Parent = scroll,
			OnBuy = function()
				tryAction(def.Id, "Buy")
			end,
			OnEquip = function()
				tryAction(def.Id, "Equip")
			end,
			OnUpgrade = function()
				tryAction(def.Id, "Upgrade")
			end,
		})
		pickaxeCards[def.Id] = card
		card.Update(buildPickaxeCardData(def))
	end

	panel.Visible = false
	return panel
end

function PickaxeShopController:Init(controllers)
	Controllers = controllers
end

function PickaxeShopController:Start()
	-- "Hidden" placement: registered so OpenPanel("Pickaxes") works, but
	-- HUDController builds no rail/utility button for it.
	Controllers.UIController:RegisterPanel("Pickaxes", buildPanel, {
		Placement = "Hidden",
		OnOpen = refreshCards,
	})

	Controllers.DataController.Changed:Connect(function(key: string)
		if key == "Pickaxes" or key == "EquippedPickaxe" or key == "Coins" or key == "Gems" then
			refreshCards()
		end
	end)

	Remotes.GetEvent("Pickaxes", "Result").OnClientEvent:Connect(function(_action, pickaxeId, ok, payload)
		local card = pickaxeCards[pickaxeId]
		if ok then
			if card then
				card.PulseSuccess()
			end
			refreshCards()
		else
			if card then
				card.ShakeBuy()
			end
			if payload then
				Controllers.NotificationController:Toast("error", tostring(payload))
			end
		end
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local station = prompt.Parent :: Instance?
		while station and station:GetAttribute("StationType") == nil do
			station = station.Parent
		end
		if station and station:GetAttribute("StationType") == "Pickaxe" then
			Controllers.UIController:OpenPanel("Pickaxes")
		end
	end)
end

return PickaxeShopController
