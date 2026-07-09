--!strict
-- UIController: panel registry + open/close/backdrop framework ONLY.
-- All HUD LAYOUT (stat capsules, nav rail, profile card, energy bar, boosts,
-- utility icons) lives in HUDController -- see that file. This split lets
-- HUDController own "what the screen looks like" while every feature
-- controller (Shop/Quests/Trade/...) only needs to register a panel here.
--
-- Feature controllers call:
--   UIController:RegisterPanel(name, buildFn, {
--     Icon = "Shop",              -- key into Theme.EmojiIcons / UIAssets
--     Label = "Shop",              -- rail/utility button caption
--     Color = Theme.Colors.Success,-- optional accent
--     Placement = "Rail" | "Utility", -- which HUD group builds its button
--     OnOpen = function() ... end, -- refresh hook, called every open
--   })
-- HUDController then reads UIController:GetPanelNames(placement) (in Order)
-- and calls UIController:CreateNavButton / :CreateUtilityButton to build the
-- actual buttons, AFTER every controller has registered (see init order).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Parent.ui.Theme)
local HUDComponents = require(script.Parent.Parent.ui.HUDComponents)
local UIAssets = require(script.Parent.Parent.ui.UIAssets)
local SideMenuButton = require(script.Parent.Parent.ui.SideMenuButton)

local UIController = {}

local Controllers: any
local player = Players.LocalPlayer

local screenGui: ScreenGui
local modalLayer: Frame
local backdrop: TextButton

-- Z-order: HUD chrome sits low; modal layer (backdrop + panels) sits above.
local HUD_ZINDEX = 5
local MODAL_LAYER_ZINDEX = 20
local PANEL_ZINDEX = 2 -- within modalLayer (backdrop = 1)

export type PanelOpts = {
	Icon: string?,
	Label: string?,
	Color: Color3?,
	Placement: string?, -- "Rail" | "Utility"
	OnOpen: (() -> ())?,
}

type PanelEntry = {
	Build: (parent: Instance) -> Frame,
	Instance: Frame?,
	OnOpen: (() -> ())?,
	Badge: TextLabel?,
	NavHolder: Frame?, -- SideNavButton holder (Rail placement only)
	Icon: string,
	Label: string,
	Color: Color3?,
	Placement: string,
	Order: number,
}

local panels: { [string]: PanelEntry } = {}
local panelOrder: { string } = {} -- registration order, preserved per placement
local openPanelName: string? = nil

-- Scrolling lists built while a panel is hidden get zero AbsoluteSize; force a
-- relayout once the panel is shown so rows/canvas pick up the real width.
local function refreshPanelLayout(panel: Frame)
	for _, desc in panel:GetDescendants() do
		if desc:IsA("ScrollingFrame") then
			local mode = desc.AutomaticCanvasSize
			desc.AutomaticCanvasSize = Enum.AutomaticSize.None
			desc.AutomaticCanvasSize = mode
		end
	end
end

local function updateModalLayerVisibility()
	local anyVisible = backdrop.Visible
	if not anyVisible then
		for _, entry in panels do
			local inst = entry.Instance
			if inst and inst.Visible then
				anyVisible = true
				break
			end
		end
	end
	modalLayer.Visible = anyVisible
end

-- ---------------------------------------------------------------------------
-- Panel registry (no button creation here -- HUDController builds buttons)
-- ---------------------------------------------------------------------------
function UIController:RegisterPanel(name: string, buildFn: (parent: Instance) -> Frame, opts: PanelOpts?)
	table.insert(panelOrder, name)
	panels[name] = {
		Build = buildFn,
		Instance = nil,
		OnOpen = opts and opts.OnOpen,
		Badge = nil,
		NavHolder = nil,
		Icon = (opts and opts.Icon) or name,
		Label = (opts and opts.Label) or name,
		Color = opts and opts.Color,
		Placement = (opts and opts.Placement) or "Rail",
		Order = #panelOrder,
	}
end

-- Names registered under a given placement, in registration order.
function UIController:GetPanelNames(placement: string): { string }
	local names = {}
	for _, name in panelOrder do
		if panels[name].Placement == placement then
			table.insert(names, name)
		end
	end
	return names
end

-- Build the big icon+label nav button for a Rail-placement panel.
function UIController:CreateNavButton(name: string, parent: Instance): Frame
	local entry = panels[name]
	local holder = HUDComponents.SideMenuButton({
		Name = name,
		Emoji = Theme.EmojiIcons[entry.Icon] or "❓",
		Label = entry.Label,
		Color = entry.Color or Theme.FeatureColors[name],
		IconSpec = (UIAssets.Nav :: any)[entry.Icon] or (UIAssets.Icons :: any)[entry.Icon],
		Parent = parent,
		OnClick = function()
			UIController:TogglePanel(name)
		end,
	})
	entry.NavHolder = holder
	entry.Badge = HUDComponents.NotificationBadge(holder)
	return holder
end

-- Build the compact icon-only utility button (tooltip + badge).
function UIController:CreateUtilityButton(name: string, parent: Instance): Frame
	local entry = panels[name]
	local container = HUDComponents.UtilityIconButton({
		Name = name,
		Emoji = Theme.EmojiIcons[entry.Icon] or "❓",
		Label = entry.Label,
		ShowLabel = false,
		Color = entry.Color or Theme.FeatureColors[name],
		IconSpec = (UIAssets.Utility :: any)[name] or (UIAssets.Icons :: any)[entry.Icon],
		Parent = parent,
		OnClick = function()
			UIController:TogglePanel(name)
		end,
	})
	local inner = container:FindFirstChild("Button") :: TextButton
	entry.Badge = HUDComponents.NotificationBadge(inner)
	if Controllers and Controllers.TooltipController then
		Controllers.TooltipController:Attach(inner, function()
			return entry.Label
		end)
	end
	return container
end

-- Red notification badge on a rail/utility button (0/nil hides; important = "!")
function UIController:SetBadge(name: string, count: number?, important: boolean?)
	local entry = panels[name]
	if entry and entry.Badge then
		SideMenuButton.SetBadge(entry.Badge, count, important)
	end
end

function UIController:OpenPanel(name: string)
	local entry = panels[name]
	if not entry then
		return
	end
	UIController:CloseAll()
	if not entry.Instance then
		local ok, result = pcall(entry.Build, modalLayer)
		if not ok then
			warn(`[UIController] Failed to build panel "{name}": {result}`)
			if Controllers.NotificationController then
				Controllers.NotificationController:Toast("error", `Couldn't open {entry.Label} — see Output (F9)`, true)
			end
			return
		end
		if typeof(result) ~= "Instance" or not (result :: Instance):IsA("Frame") then
			warn(`[UIController] Panel "{name}" build did not return a Frame`)
			return
		end
		local panel = result :: Frame
		panel.ZIndex = PANEL_ZINDEX
		entry.Instance = panel
	end
	local panel = entry.Instance :: Frame
	modalLayer.Visible = true
	backdrop.Visible = true
	panel.Visible = true
	refreshPanelLayout(panel)
	task.defer(function()
		if panel.Visible then
			refreshPanelLayout(panel)
		end
	end)
	if entry.NavHolder then
		SideMenuButton.SetSelected(entry.NavHolder, true)
	end
	if Controllers.SoundController then
		Controllers.SoundController:Play("UIOpen")
	end
	if Theme.AnimationsEnabled then
		local scale = panel:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		scale.Parent = panel
		scale.Scale = 0.85
		TweenService:Create(scale, Theme.TweenPop, { Scale = 1 }):Play()
	end
	openPanelName = name
	if entry.OnOpen then
		local onOpen = entry.OnOpen :: () -> ()
		local ok, err = pcall(function(): boolean
			onOpen()
			return true
		end)
		if not ok then
			warn(`[UIController] OnOpen failed for "{name}": {err}`)
		end
	end
end

function UIController:ClosePanel(name: string)
	local entry = panels[name]
	local wasOpen = entry and entry.Instance and entry.Instance.Visible
	if entry and entry.Instance then
		entry.Instance.Visible = false
	end
	if entry and entry.NavHolder then
		SideMenuButton.SetSelected(entry.NavHolder, false)
	end
	if openPanelName == name then
		openPanelName = nil
		backdrop.Visible = false
		updateModalLayerVisibility()
	end
	if wasOpen and Controllers.SoundController then
		Controllers.SoundController:Play("UIClose")
	end
end

function UIController:TogglePanel(name: string)
	if openPanelName == name then
		UIController:ClosePanel(name)
	else
		UIController:OpenPanel(name)
	end
end

function UIController:CloseAll()
	for name in panels do
		UIController:ClosePanel(name)
	end
end

function UIController:GetScreenGui(): ScreenGui
	return screenGui
end

function UIController:GetPanelLayer(): Instance
	return modalLayer
end

function UIController:GetHudZIndex(): number
	return HUD_ZINDEX
end

-- ---------------------------------------------------------------------------
-- Minimal scaffold: screen gui + modal backdrop. HUDController adds chrome.
-- Panels parent directly to screenGui when first opened (no invisible overlay).
-- ---------------------------------------------------------------------------
local function buildScaffold()
	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "CoreForgeUI"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.DisplayOrder = 5 -- above ordinary HUD elements, below the loading screen (1000)
	screenGui.Parent = player:WaitForChild("PlayerGui")

	modalLayer = Instance.new("Frame")
	modalLayer.Name = "ModalLayer"
	modalLayer.Size = UDim2.fromScale(1, 1)
	modalLayer.BackgroundTransparency = 1
	modalLayer.ZIndex = MODAL_LAYER_ZINDEX
	modalLayer.Visible = false
	modalLayer.Parent = screenGui

	backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Theme.Colors.Backdrop
	backdrop.BackgroundTransparency = 0.45
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.ZIndex = 1
	backdrop.Visible = false
	backdrop.Parent = modalLayer
	backdrop.Activated:Connect(function()
		UIController:CloseAll()
	end)
end

-- Client-side multiplier context for DISPLAY predictions (server recomputes
-- for real -- this is only used to render numbers that look right instantly).
local BoostUtil = require(game:GetService("ReplicatedStorage").Shared.modules.BoostUtil)
function UIController:BuildClientContext(): BoostUtil.MultiplierContext?
	local Data = Controllers.DataController
	if not Data:IsLoaded() then
		return nil
	end
	return {
		Upgrades = Data:Get("Upgrades") or {},
		AscensionUpgrades = Data:Get("AscensionUpgrades") or {},
		Companions = Data:Get("Companions") or {},
		EquippedCompanions = Data:Get("EquippedCompanions") or {},
		Pickaxes = Data:Get("Pickaxes") or {},
		EquippedPickaxe = Data:Get("EquippedPickaxe"),
		Boosts = Data:Get("Boosts") or {},
		Passes = Data.Passes,
		HasCoreClub = false,
		FriendsInServer = 0,
		Now = os.time(),
	}
end

function UIController:Init(controllers)
	Controllers = controllers
	buildScaffold()
end

function UIController:Start() end

return UIController
