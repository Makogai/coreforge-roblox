--!strict
-- ZoneController: Islands modal (design: 2-column preview cards with state
-- badges CURRENT/UNLOCKED/LOCKED and tri-state action buttons) + the
-- Ascension progress card. Server validates every unlock/teleport/ascend.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ZoneConfig = require(Shared.config.ZoneConfig)
local BalanceConfig = require(Shared.config.BalanceConfig)
local NumberFormatter = require(Shared.modules.NumberFormatter)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)

local ZoneController = {}

local Controllers: any
local gridScroll: ScrollingFrame?
local ascendLabel: TextLabel?
local ascendFill: Frame?

-- zone identity colors for the preview banner tint
local ZONE_TINTS: { [string]: Color3 } = {
	StarterIsland = Theme.Colors.Accent,
	EmberIsland = Color3.fromRGB(235, 110, 70),
	FrostIsland = Theme.Colors.Blue,
	StormIsland = Theme.Colors.Gold,
	VoidIsland = Theme.Colors.Purple,
}

local function unlockRequirementText(def: any): string
	local unlock = def.Unlock
	if not unlock then
		return ""
	end
	if unlock.Coins then
		return `Requires {NumberFormatter.FormatShort(unlock.Coins)} Coins`
	elseif unlock.AscensionLevel then
		return `Requires {unlock.AscensionLevel} Ascensions`
	elseif unlock.QuestId then
		return "Requires quest completion"
	end
	return ""
end

local function buildZoneCard(parent: Instance, def: any, state: string, coins: number)
	local tint = ZONE_TINTS[def.Id] or Theme.Colors.Blue
	local isCurrent = state == "CURRENT"
	local isUnlocked = state == "UNLOCKED"

	local card = Instance.new("Frame")
	card.Name = def.Id
	card.BackgroundColor3 = Theme.Colors.Panel
	card.BackgroundTransparency = 0.04
	card.LayoutOrder = def.Order
	card.ClipsDescendants = true
	Components.ApplyCorner(card, UDim.new(0, 16))
	if isCurrent then
		Components.ColorStroke(card, Theme.Colors.Accent, 0.45)
	else
		Components.Hairline(card, 0.9)
	end
	card.Parent = parent

	-- preview banner: zone-tinted gradient, INSET + rounded so its corners
	-- never poke past the card's rounding (ClipsDescendants clips to the
	-- rectangle, not the rounded corners). Swap for real thumbnails later
	-- via UIAssets -- ASSET_PROMPTS.md has the zone splash prompts.
	local banner = Instance.new("Frame")
	banner.Position = UDim2.fromOffset(8, 8)
	banner.Size = UDim2.new(1, -16, 0, 70)
	banner.BackgroundColor3 = tint
	banner.BorderSizePixel = 0
	Components.ApplyCorner(banner, UDim.new(0, 12))
	banner.Parent = card
	local bannerGradient = Instance.new("UIGradient")
	bannerGradient.Rotation = 25
	bannerGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, tint),
		ColorSequenceKeypoint.new(1, Theme.Colors.Well),
	})
	bannerGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	bannerGradient.Parent = banner

	local badge = Instance.new("TextLabel")
	badge.Position = UDim2.fromOffset(14, 14)
	badge.Size = UDim2.fromOffset(0, 18)
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.BackgroundColor3 = if isCurrent then Theme.Colors.Accent
		elseif isUnlocked then Theme.Colors.Raised
		else Theme.Colors.Well
	badge.Font = Theme.FontBold
	badge.Text = " " .. state .. " "
	badge.TextSize = 9
	badge.TextColor3 = if isCurrent then Theme.Colors.TextOnAccent else Theme.Colors.TextSoft
	badge.ZIndex = 2
	Components.ApplyCorner(badge, UDim.new(0, 7))
	badge.Parent = card

	Components.Label({
		Text = def.DisplayName,
		Size = UDim2.new(1, -24, 0, 20),
		Position = UDim2.fromOffset(12, 86),
		TextSize = 14,
		Color = Theme.Colors.TextBright,
		Parent = card,
	})

	local subtitle = if state == "LOCKED" then unlockRequirementText(def)
		elseif isCurrent then "Your current island"
		else `Sell rate x{def.SellMultiplier} · richer cores`
	Components.Label({
		Text = subtitle,
		Size = UDim2.new(1, -24, 0, 15),
		Position = UDim2.fromOffset(12, 106),
		TextSize = 10,
		Bold = false,
		Color = Theme.Colors.TextMuted,
		Parent = card,
	})
	-- (button sits at 1,-40 -- taller cells below give it clear air)

	-- action button
	local buttonText: string
	local buttonColor: Color3
	local variant: string? = nil
	if isCurrent then
		buttonText = "Current Island"
		buttonColor = Theme.Colors.Raised
	elseif isUnlocked then
		buttonText = "Teleport"
		buttonColor = Theme.Colors.Accent
	else
		local unlock = def.Unlock
		local canAfford = unlock and unlock.Coins and coins >= unlock.Coins
		buttonText = if unlock and unlock.Coins
			then `Unlock — {NumberFormatter.FormatShort(unlock.Coins)} Coins`
			else "Locked"
		buttonColor = Theme.Colors.Gold
		variant = "gold"
		if unlock and unlock.Coins and not canAfford then
			-- keep gold per design; server rejects and toasts if short
		end
	end
	local action = Components.Button({
		Text = buttonText,
		Variant = variant,
		Color = if variant then nil else buttonColor,
		Size = UDim2.new(1, -24, 0, 30),
		Position = UDim2.new(0, 12, 1, -40),
		TextSize = 12,
		Parent = card,
		OnClick = function()
			if isCurrent then
				return
			end
			if isUnlocked then
				Remotes.GetEvent("Zones", "TeleportToZone"):FireServer(def.Id)
				Controllers.UIController:ClosePanel("Zones")
			else
				Remotes.GetEvent("Zones", "UnlockZone"):FireServer(def.Id)
			end
		end,
	})
	if isCurrent then
		action.TextColor3 = Theme.Colors.TextFaint
	end
end

local function refresh()
	local Data = Controllers.DataController
	if not gridScroll or not Data:IsLoaded() then
		return
	end
	for _, child in gridScroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local unlocked = Data:Get("UnlockedZones") or {}
	local currentZone = Data:Get("CurrentZone")
	local coins = Data:Get("Coins") or 0

	for _, def in ZoneConfig.Ordered do
		local state = if def.Id == currentZone then "CURRENT"
			elseif unlocked[def.Id] then "UNLOCKED"
			else "LOCKED"
		buildZoneCard(gridScroll :: Instance, def, state, coins)
	end

	if ascendLabel and ascendFill then
		local run = Data:Get("RunLifetimeCoins") or 0
		local goal = BalanceConfig.Ascension.UnlockLifetimeCoins
		ascendLabel.Text = `{NumberFormatter.FormatShort(run)} / {NumberFormatter.FormatShort(goal)} Coins forged this run`
		Components.SetProgress(ascendFill, run / goal, true)
	end
end

local function buildPanel(parent: Instance): Frame
	local panel, content = Components.Panel({
		Title = "Islands",
		Subtitle = Theme.PanelSubtitles.Zones,
		Emoji = Theme.EmojiIcons.Zones,
		Accent = Theme.Colors.Blue,
		Size = UDim2.fromScale(0.62, 0.86),
		Parent = parent,
		OnClose = function()
			Controllers.UIController:ClosePanel("Zones")
		end,
	})

	local gridHolder = Instance.new("Frame")
	gridHolder.Size = UDim2.new(1, 0, 1, -92)
	gridHolder.BackgroundTransparency = 1
	gridHolder.Parent = content
	gridScroll = Components.GridList(gridHolder, 2, 176)

	-- Ascension card pinned under the grid
	local ascendRow = Instance.new("Frame")
	ascendRow.Size = UDim2.new(1, 0, 0, 84)
	ascendRow.Position = UDim2.new(0, 0, 1, -86)
	ascendRow.BackgroundColor3 = Theme.Colors.Panel
	ascendRow.BackgroundTransparency = 0.04
	Components.ApplyCorner(ascendRow, UDim.new(0, 14))
	Components.ColorStroke(ascendRow, Theme.Colors.Purple, 0.6)
	ascendRow.Parent = content

	Components.Label({
		Text = "✦ ASCENSION",
		Size = UDim2.new(0.5, 0, 0, 16),
		Position = UDim2.fromOffset(12, 8),
		TextSize = 10,
		Color = Theme.Colors.Purple,
		Parent = ascendRow,
	})
	ascendLabel = Components.Label({
		Text = "",
		Size = UDim2.new(0.6, 0, 0, 14),
		Position = UDim2.fromOffset(12, 26),
		TextSize = 11,
		Bold = false,
		Color = Theme.Colors.TextSoft,
		Parent = ascendRow,
	})
	local _, fill = Components.ProgressBar({
		Size = UDim2.new(0.62, 0, 0, 14),
		Position = UDim2.fromOffset(12, 48),
		Color = Theme.Colors.Purple,
		Parent = ascendRow,
	})
	ascendFill = fill

	Components.Button({
		Text = "ASCEND ✦",
		Size = UDim2.fromOffset(150, 40),
		Position = UDim2.new(1, -162, 0.5, -20),
		Color = Theme.Colors.Purple,
		TextSize = 13,
		Parent = ascendRow,
		OnClick = function()
			Remotes.GetEvent("Zones", "Ascend"):FireServer()
		end,
	})

	panel.Visible = false
	return panel
end

function ZoneController:Init(controllers)
	Controllers = controllers
end

-- ---------------------------------------------------------------------------
-- Zone gate walls (ZonePortalGate variant, see ZONES.md):
-- the server builds one solid ForceField wall per gate. Character physics is
-- client-owned, so setting CanCollide=false LOCALLY opens the gate for THIS
-- player only once they've unlocked the target island. Server gameplay
-- (mining/selling/hatching) is zone-locked regardless -- this is pure UX.
-- ---------------------------------------------------------------------------
local gateWalls: { BasePart } = {}

local function applyWall(wall: BasePart)
	local target = wall:GetAttribute("GateTargetZone")
	local unlocked = (Controllers.DataController:Get("UnlockedZones") or {})[target] == true
	wall.LocalTransparencyModifier = unlocked and 0.5 or 0
	wall.CanCollide = not unlocked
end

local function applyAllWalls()
	for _, wall in gateWalls do
		if wall.Parent then
			applyWall(wall)
		end
	end
end

local function watchGateWalls()
	local world = workspace:WaitForChild("World", 30)
	if not world then
		return
	end
	local function tryAdd(instance: Instance)
		if instance:IsA("BasePart") and instance:GetAttribute("GateTargetZone") ~= nil then
			table.insert(gateWalls, instance)
			if Controllers.DataController:IsLoaded() then
				applyWall(instance)
			end
		end
	end
	for _, descendant in world:GetDescendants() do
		tryAdd(descendant)
	end
	world.DescendantAdded:Connect(tryAdd)
end

function ZoneController:Start()
	Controllers.UIController:RegisterPanel("Zones", buildPanel, {
		Icon = "Zones", Label = "Islands", Placement = "Rail",
		OnOpen = refresh,
	})

	task.spawn(watchGateWalls)
	Controllers.DataController.Loaded:Connect(applyAllWalls)

	Controllers.DataController.Changed:Connect(function(key: string)
		if key == "UnlockedZones" or key == "Coins" or key == "RunLifetimeCoins" or key == "CurrentZone" then
			refresh()
		end
		if key == "UnlockedZones" then
			applyAllWalls()
		end
	end)

	Remotes.GetEvent("Zones", "ZoneResult").OnClientEvent:Connect(function(_zoneId, ok, reason)
		if ok and Controllers.SoundController then
			Controllers.SoundController:Play("ZoneTravel")
		end
		if not ok and reason then
			if Controllers.SoundController then
				Controllers.SoundController:Play("Error")
			end
			Controllers.NotificationController:Toast("error", tostring(reason))
		end
		refresh()
	end)

	Remotes.GetEvent("Zones", "AscendResult").OnClientEvent:Connect(function(ok, result)
		if ok then
			if Controllers.SoundController then
				Controllers.SoundController:Play("Ascend")
			end
			Controllers.NotificationController:Toast("reward", `✨ ASCENDED! +{result} Core Shards`, true)
		else
			if Controllers.SoundController then
				Controllers.SoundController:Play("Error")
			end
			Controllers.NotificationController:Toast("error", tostring(result))
		end
	end)
end

return ZoneController
