--!strict
-- HUDController: premium asset-ready main HUD layout.

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.config.GameConfig)
local ZoneConfig = require(Shared.config.ZoneConfig)
local BalanceConfig = require(Shared.config.BalanceConfig)
local MonetizationConfig = require(Shared.config.MonetizationConfig)
local QuestConfig = require(Shared.config.QuestConfig)
local EventConfig = require(Shared.config.EventConfig)
local NumberFormatter = require(Shared.modules.NumberFormatter)
local BoostUtil = require(Shared.modules.BoostUtil)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)
local HUDComponents = require(script.Parent.Parent.ui.HUDComponents)
local UIAssets = require(script.Parent.Parent.ui.UIAssets)
local AssetUtil = require(script.Parent.Parent.ui.AssetUtil)

local HUDController = {}

local Controllers: any
local player = Players.LocalPlayer

local statValues: { [string]: TextLabel } = {}
local zoneCapsuleValue: TextLabel
local profileRefs: any
local energyFill: Frame
local energyValueLabel: TextLabel
local eventPanel: Frame
local eventTitleLabel: TextLabel
local eventCountdownLabel: TextLabel
local questTrackerPanel: Frame
local questTrackerHolder: Frame
local boostsPanel: Frame
local boostRows: { [string]: { Row: Frame, Label: TextLabel } } = {}

local EFFECT_DESCRIPTIONS: { [string]: string } = {
	Energy2x = "+100% Energy gained while mining.",
	Coins2x = "+100% Coins gained when refining Energy.",
	LuckyHatch = "Boosted odds for Rare+ companions from eggs.",
}

local function openShop()
	Controllers.UIController:OpenPanel("Shop")
end

-- ===========================================================================
-- Top bar: centered stat pills (3-zone layout reserves utility width)
-- Utility cluster sits lower — below stat band, clear of Roblox top chrome
-- ===========================================================================
local function buildTopBar(gui: ScreenGui)
	local inset = GuiService:GetGuiInset()
	local hud = Theme.HUD
	local sim = Theme.Simulator
	local hudZ = Controllers.UIController:GetHudZIndex()
	local topY = inset.Y

	local topBand = Instance.new("Frame")
	topBand.Name = "TopBand"
	topBand.Size = UDim2.new(1, 0, 0, hud.TopBarHeight)
	topBand.Position = UDim2.fromOffset(0, topY)
	topBand.BackgroundTransparency = 1
	topBand.ZIndex = hudZ
	topBand.Parent = gui

	local utilityNames = Controllers.UIController:GetPanelNames("Utility")
	local utilityCount = #utilityNames
	local utilityReserve = utilityCount * (sim.UtilityIconSize + 8) + hud.RightStackMargin

	local leftSpacer = Instance.new("Frame")
	leftSpacer.Name = "LeftSpacer"
	leftSpacer.Size = UDim2.new(0.5, -utilityReserve, 1, 0)
	leftSpacer.BackgroundTransparency = 1
	leftSpacer.Parent = topBand

	local rightReserve = Instance.new("Frame")
	rightReserve.Name = "UtilityReserve"
	rightReserve.AnchorPoint = Vector2.new(1, 0)
	rightReserve.Position = UDim2.new(1, 0, 0, 0)
	rightReserve.Size = UDim2.fromOffset(utilityReserve, hud.TopBarHeight)
	rightReserve.BackgroundTransparency = 1
	rightReserve.Parent = topBand

	local statBar = Instance.new("Frame")
	statBar.Name = "StatBar"
	statBar.AnchorPoint = Vector2.new(0.5, 0.5)
	statBar.Position = UDim2.new(0.5, 0, 0.5, 0)
	statBar.Size = UDim2.fromOffset(0, sim.StatPillHeight)
	statBar.AutomaticSize = Enum.AutomaticSize.X
	statBar.BackgroundTransparency = 1
	statBar.Parent = topBand

	local statLayout = Instance.new("UIListLayout")
	statLayout.FillDirection = Enum.FillDirection.Horizontal
	statLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	statLayout.Padding = UDim.new(0, 10)
	statLayout.Parent = statBar

	-- Icon-only utilities — positioned below stat band
	local utilityBar = Instance.new("Frame")
	utilityBar.Name = "UtilityCluster"
	utilityBar.AnchorPoint = Vector2.new(1, 0)
	utilityBar.Position = UDim2.new(1, -hud.RightStackMargin, 0, topY + 12)
	utilityBar.Size = UDim2.fromOffset(utilityCount * (sim.UtilityIconSize + 8), sim.UtilityIconSize)
	utilityBar.BackgroundTransparency = 1
	utilityBar.ZIndex = hudZ
	utilityBar.Parent = gui

	local utilityLayout = Instance.new("UIListLayout")
	utilityLayout.FillDirection = Enum.FillDirection.Horizontal
	utilityLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	utilityLayout.Padding = UDim.new(0, 8)
	utilityLayout.Parent = utilityBar

	for i, name in utilityNames do
		local container = Controllers.UIController:CreateUtilityButton(name, utilityBar)
		container.LayoutOrder = i
	end

	local specs = {
		{ Key = "Coins", Label = "Coins", Color = Theme.Colors.Gold, Plus = true },
		{ Key = "CoreShards", Label = "Shards", Color = Theme.Colors.Accent, Plus = false },
		{ Key = "Gems", Label = "FC", Color = Theme.Colors.Purple, Plus = true }, -- Forge Coin
		{ Key = "Zone", Label = "Island", Color = Theme.Colors.Blue, Plus = false },
	}
	for i, spec in specs do
		local iconKey = if spec.Key == "Zone" then "Zone" else spec.Key
		local iconSpec = (UIAssets.Stats :: any)[iconKey] or (UIAssets.Icons :: any)[iconKey]
		local _, value = HUDComponents.StatCapsule({
			Name = spec.Key,
			Label = spec.Label,
			Emoji = Theme.EmojiIcons[spec.Key] or Theme.EmojiIcons.Coins,
			Color = spec.Color,
			IconSpec = iconSpec,
			ShowPlus = spec.Plus,
			OnPlusClick = if spec.Plus then openShop else nil,
			Parent = statBar,
			LayoutOrder = i,
		})
		if spec.Key == "Zone" then
			zoneCapsuleValue = value
		else
			statValues[spec.Key] = value
		end
	end
end

-- ===========================================================================
-- Left nav (2-column grid) + profile card
-- ===========================================================================
local function buildDockAndProfile(gui: ScreenGui)
	local hud = Theme.HUD
	local hudZ = Controllers.UIController:GetHudZIndex()

	local profile = HUDComponents.ProfileCard({ Parent = gui })
	profile.Frame.ZIndex = hudZ
	profile.Frame.AnchorPoint = Vector2.new(0, 1)
	profile.Frame.Position = UDim2.new(0, hud.RightStackMargin, 1, -hud.BottomMargin)
	profileRefs = profile

	task.spawn(function()
		local ok, content = pcall(function()
			return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
		if ok then
			profile.Avatar.Image = content
		end
	end)
	profile.NameLabel.Text = player.DisplayName

	local dock = Instance.new("Frame")
	dock.Name = "NavDock"
	dock.AnchorPoint = Vector2.new(0, 0.5)
	dock.Position = UDim2.new(0, hud.RightStackMargin, 0.5, -24)
	dock.Size = UDim2.fromOffset(Theme.Simulator.NavDockWidth, 0)
	dock.BackgroundTransparency = 1
	dock.ZIndex = hudZ
	dock.Parent = gui

	local navHolders: { Frame } = {}
	for _, name in Controllers.UIController:GetPanelNames("Rail") do
		local holder = Controllers.UIController:CreateNavButton(name, dock)
		table.insert(navHolders, holder)
	end
	HUDComponents.LayoutStaggerNav(dock, navHolders)
end

local function refreshProfile()
	local Data = Controllers.DataController
	profileRefs.RankLabel.Text = `Ascension {Data:Get("AscensionCount") or 0}`
	profileRefs.VIPBadge.Visible = Data.Passes.VIP == true

	local run = Data:Get("RunLifetimeCoins") or 0
	local goal = BalanceConfig.Ascension.UnlockLifetimeCoins
	Components.SetProgress(profileRefs.ProgressFill, run / goal, true)
	if run >= goal then
		profileRefs.ProgressText.Text = "Ready to Ascend ✦"
	else
		profileRefs.ProgressText.Text = `{NumberFormatter.FormatShort(run)} / {NumberFormatter.FormatShort(goal)}`
	end
end

-- ===========================================================================
-- Right stack: event / quest tracker / boosts
-- ===========================================================================
local function buildRightStack(gui: ScreenGui)
	local inset = GuiService:GetGuiInset()
	local hud = Theme.HUD
	local hudZ = Controllers.UIController:GetHudZIndex()

	local stack = Instance.new("Frame")
	stack.Name = "RightStack"
	stack.AnchorPoint = Vector2.new(1, 0)
	stack.Position = UDim2.new(1, -hud.RightStackMargin, 0, inset.Y + hud.QuestStackTopOffset)
	stack.Size = UDim2.fromOffset(hud.RightStackWidth, 0)
	stack.AutomaticSize = Enum.AutomaticSize.Y
	stack.BackgroundTransparency = 1
	stack.ZIndex = hudZ
	stack.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 12)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = stack

	-- Event panel
	eventPanel = Instance.new("Frame")
	eventPanel.Name = "EventPanel"
	eventPanel.LayoutOrder = 1
	eventPanel.Size = UDim2.new(1, 0, 0, 76)
	eventPanel.BackgroundColor3 = Theme.Colors.Panel
	eventPanel.BackgroundTransparency = 0.04
	eventPanel.Visible = false
	Components.ApplyCorner(eventPanel, UDim.new(0, 16))
	Components.ColorStroke(eventPanel, Theme.Colors.Gold, 0.55)
	Theme.ApplyGradient(eventPanel, 0.12)
	AssetUtil.ApplyBackground(eventPanel, UIAssets.Frames.EventBanner, Theme.Colors.Panel, 0.04)
	eventPanel.Parent = stack

	Components.Label({
		Text = "🔥 LIVE EVENT",
		Size = UDim2.new(1, -24, 0, 16),
		Position = UDim2.fromOffset(14, 10),
		TextSize = 10,
		Color = Theme.Colors.Gold,
		Parent = eventPanel,
	})
	eventTitleLabel = Components.Label({
		Text = "",
		Size = UDim2.new(1, -24, 0, 20),
		Position = UDim2.fromOffset(14, 28),
		TextSize = 13,
		Color = Theme.Colors.TextBright,
		Parent = eventPanel,
	})
	eventCountdownLabel = Components.Label({
		Text = "",
		Size = UDim2.new(1, -24, 0, 14),
		Position = UDim2.fromOffset(14, 50),
		TextSize = 10,
		Bold = false,
		Color = Theme.Colors.TextMuted,
		Parent = eventPanel,
	})

	-- Quest tracker (lower on screen — clears Roblox top-right chrome)
	local questUI = HUDComponents.QuestTrackerPanel({ Parent = stack })
	questTrackerPanel = questUI.Panel
	questTrackerPanel.LayoutOrder = 2
	questTrackerHolder = questUI.Holder

	-- Boosts
	boostsPanel = Instance.new("Frame")
	boostsPanel.Name = "BoostsPanel"
	boostsPanel.LayoutOrder = 3
	boostsPanel.AutomaticSize = Enum.AutomaticSize.Y
	boostsPanel.Size = UDim2.new(1, 0, 0, 0)
	boostsPanel.BackgroundTransparency = 1
	boostsPanel.Parent = stack
	local boostsLayout = Instance.new("UIListLayout")
	boostsLayout.Padding = UDim.new(0, 8)
	boostsLayout.Parent = boostsPanel
end

local function refreshEventPanel()
	local activeId = EventConfig.ActiveEventId
	local def = activeId and EventConfig.Events[activeId]
	if not GameConfig.Flags.EventsEnabled or not def then
		eventPanel.Visible = false
		return
	end
	eventPanel.Visible = true
	eventTitleLabel.Text = def.DisplayName
	local remaining = def.EndUnix - os.time()
	eventCountdownLabel.Text = remaining > 0 and `Ends in {NumberFormatter.FormatDuration(remaining)}` or "Ended"
end

local function refreshQuestTracker()
	local Data = Controllers.DataController
	if not Data:IsLoaded() then
		return
	end
	local settings = Data:Get("Settings") or {}
	questTrackerPanel.Visible = settings.ShowQuestTracker ~= false
	if not questTrackerPanel.Visible then
		return
	end

	for _, child in questTrackerHolder:GetChildren() do
		if child:IsA("Frame") and child.Name ~= "BottomPad" then
			child:Destroy()
		end
	end

	local quests = Data:Get("Quests") or { Active = {}, Daily = {} }
	local shown = 0
	local function addRow(questId: string, entry: any)
		if shown >= 3 or entry.Completed then
			return
		end
		local def = QuestConfig.Quests[questId]
		if not def then
			return
		end
		shown += 1
		HUDComponents.QuestTrackerRow({
			Parent = questTrackerHolder,
			LayoutOrder = shown,
			Title = def.DisplayName,
			Progress = entry.Progress,
			Target = def.Target,
		})
	end
	for questId, entry in quests.Active do
		addRow(questId, entry)
	end
	for questId, entry in quests.Daily do
		addRow(questId, entry)
	end
	if shown == 0 then
		local row = Instance.new("Frame")
		row.Name = "EmptyState"
		row.Size = UDim2.new(1, 0, 0, 28)
		row.BackgroundTransparency = 1
		row.LayoutOrder = 1
		row.Parent = questTrackerHolder
		Components.Label({
			Text = "All caught up ✓",
			Size = UDim2.fromScale(1, 1),
			TextSize = 11,
			Bold = false,
			Color = Theme.Colors.Accent,
			XAlign = Enum.TextXAlignment.Center,
			Parent = row,
		})
	end
end

local function refreshBoosts()
	local Data = Controllers.DataController
	local boosts = Data:Get("Boosts") or {}
	local now = os.time()
	for boostId, def in MonetizationConfig.Boosts do
		local expiry = boosts[boostId]
		local remaining = expiry and (expiry - now) or 0
		if remaining > 0 then
			local entry = boostRows[boostId]
			if not entry then
				local row = Components.Row(boostsPanel, 36)
				row.Size = UDim2.new(1, 0, 0, 36)
				row.BackgroundTransparency = 0.04
				AssetUtil.ApplyIcon({
					Parent = row,
					IconSpec = (UIAssets.BoostIcons :: any)[def.Effect] or UIAssets.Icons.Energy2x,
					Emoji = "⚡",
					Size = UDim2.fromOffset(22, 22),
					Position = UDim2.fromOffset(10, 7),
					AnchorPoint = Vector2.new(0, 0),
				})
				local label = Components.Label({
					Text = "",
					Size = UDim2.new(1, -40, 1, 0),
					Position = UDim2.fromOffset(36, 0),
					TextSize = 11,
					Bold = false,
					Color = Theme.Colors.TextSoft,
					Parent = row,
				})
				label.TextYAlignment = Enum.TextYAlignment.Center
				Controllers.TooltipController:Attach(row, function()
					return EFFECT_DESCRIPTIONS[def.Effect] or def.DisplayName
				end)
				entry = { Row = row, Label = label }
				boostRows[boostId] = entry
			end
			entry.Row.Visible = true
			local shortName = def.DisplayName:gsub("%s*%(.-%)", "")
			entry.Label.Text = `{shortName} — {NumberFormatter.FormatDuration(remaining)}`
		elseif boostRows[boostId] then
			boostRows[boostId].Row.Visible = false
		end
	end
end

-- ===========================================================================
-- Bottom gameplay bar
-- ===========================================================================
local function buildBottomBar(gui: ScreenGui)
	local hudZ = Controllers.UIController:GetHudZIndex()
	local refs = HUDComponents.GameplayBar({
		Parent = gui,
		ProximityMiningEnabled = GameConfig.Flags.ProximityMiningEnabled,
		OnSellAll = function()
			Remotes.GetEvent("Economy", "SellAll"):FireServer()
		end,
		OnAutoMineToggle = function(newValue)
			Remotes.GetEvent("Mining", "SetProximityMining"):FireServer(newValue)
		end,
	})
	refs.Bar.ZIndex = hudZ
	energyFill = refs.EnergyFill
	energyValueLabel = refs.EnergyValueLabel
end

local function refreshEnergy()
	local Data = Controllers.DataController
	local ctx = Controllers.UIController:BuildClientContext()
	local capacity = ctx and BoostUtil.BackpackCapacity(ctx) or 50
	local energy = Data:Get("Energy") or 0
	Components.SetProgress(energyFill, energy / math.max(capacity, 1), true)
	energyValueLabel.Text = `{NumberFormatter.FormatShort(energy)} / {NumberFormatter.FormatShort(capacity)}`
end

local function refreshStats()
	local Data = Controllers.DataController
	for key, label in statValues do
		label.Text = NumberFormatter.FormatShort(Data:Get(key) or 0)
	end
	local zoneDef = ZoneConfig.Zones[Data:Get("CurrentZone") or ZoneConfig.DefaultZone]
	zoneCapsuleValue.Text = zoneDef and zoneDef.DisplayName or "???"
end

function HUDController:Init(controllers)
	Controllers = controllers
end

function HUDController:Start()
	local gui = Controllers.UIController:GetScreenGui()

	buildTopBar(gui)
	buildDockAndProfile(gui)
	buildRightStack(gui)
	buildBottomBar(gui)

	local Data = Controllers.DataController
	Data.Loaded:Connect(function()
		refreshStats()
		refreshEnergy()
		refreshProfile()
		refreshQuestTracker()
		refreshBoosts()
	end)
	Data.Changed:Connect(function(key: string)
		if key == "Coins" or key == "Gems" or key == "CoreShards" or key == "CurrentZone" then
			refreshStats()
		end
		if key == "Energy" or key == "Upgrades" or key == "AscensionUpgrades" then
			refreshEnergy()
		end
		if key == "AscensionCount" or key == "RunLifetimeCoins" then
			refreshProfile()
		end
		if key == "Quests" then
			refreshQuestTracker()
		end
		if key == "Boosts" then
			refreshBoosts()
		end
		if key == "Settings" then
			refreshQuestTracker()
		end
	end)
	Data.PassesChanged:Connect(refreshProfile)

	refreshEventPanel()
	task.spawn(function()
		while true do
			task.wait(1)
			refreshBoosts()
			refreshEventPanel()
		end
	end)
end

return HUDController
