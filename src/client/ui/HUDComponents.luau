--!strict
-- HUDComponents: glossy simulator HUD widgets (asset-ready).

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
local UIAssets = require(script.Parent.UIAssets)
local AssetUtil = require(script.Parent.AssetUtil)
local Components = require(script.Parent.Components)
local UIButtonStyles = require(script.Parent.UIButtonStyles)
local SideMenuButton = require(script.Parent.SideMenuButton)

local HUDComponents = {}

local SLICE = Theme.Simulator.NineSliceCenter

local function applyCorner(instance: Instance, radius: UDim?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or Theme.CornerRadius
	corner.Parent = instance
end

local function hairline(instance: Instance, transparency: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = transparency or 0.88
	stroke.Thickness = 1.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = instance
	return stroke
end

local function colorStroke(instance: Instance, color: Color3, transparency: number?, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Transparency = transparency or 0.55
	stroke.Thickness = thickness or 1.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = instance
	return stroke
end

local function popTween(target: GuiObject, fromScale: number)
	if not Theme.AnimationsEnabled then
		return
	end
	local scale = target:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = target
	scale.Scale = fromScale
	TweenService:Create(scale, Theme.TweenFast, { Scale = 1 }):Play()
end

local function frameSpecForStat(name: string): { Id: string }
	if name == "Coins" then
		return UIAssets.Frames.StatCapsuleGold
	elseif name == "Gems" then
		return UIAssets.Frames.StatCapsulePurple
	elseif name == "CoreShards" then
		return UIAssets.Frames.StatCapsuleCyan
	end
	return UIAssets.Frames.StatCapsule
end

-- ---------------------------------------------------------------------------
-- StatCapsule — horizontal pill: [icon] value Label [+]
-- ---------------------------------------------------------------------------
function HUDComponents.StatCapsule(props: {
	Name: string,
	Label: string,
	Emoji: string,
	Color: Color3,
	IconSpec: { Id: string }?,
	ShowPlus: boolean?,
	OnPlusClick: (() -> ())?,
	Parent: Instance?,
	LayoutOrder: number?,
}): (Frame, TextLabel)
	-- ONE border only (soft hairline); the colored icon carries the identity.
	-- Stacked colored strokes made the top bar read as visual noise.
	local sim = Theme.Simulator
	local capsule = Instance.new("Frame")
	capsule.Name = props.Name .. "Capsule"
	capsule.AutomaticSize = Enum.AutomaticSize.X
	capsule.Size = UDim2.fromOffset(0, sim.StatPillHeight)
	capsule.BackgroundColor3 = Theme.Colors.Panel2
	capsule.BackgroundTransparency = 0.04
	capsule.LayoutOrder = props.LayoutOrder or 0
	applyCorner(capsule, UDim.new(0, sim.StatPillRadius))
	hairline(capsule, 0.88)
	Components.Outline(capsule, 2.5) -- CARTOON: thick dark sticker border
	Theme.ApplyGradient(capsule, 0.08)
	capsule.Parent = props.Parent

	AssetUtil.ApplyNineSlice(capsule, frameSpecForStat(props.Name), Theme.Colors.Panel2, SLICE)

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, if props.ShowPlus then 8 else 10)
	pad.PaddingTop = UDim.new(0, 5)
	pad.PaddingBottom = UDim.new(0, 5)
	pad.Parent = capsule

	local row = Instance.new("Frame")
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Size = UDim2.fromOffset(0, sim.StatPillHeight - 10)
	row.BackgroundTransparency = 1
	row.Parent = capsule

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = row

	-- bare icon, no plate/border -- less chrome, bigger glyph
	local iconHolder = Instance.new("Frame")
	iconHolder.LayoutOrder = 1
	iconHolder.Size = UDim2.fromOffset(sim.StatIconSize, sim.StatIconSize)
	iconHolder.BackgroundTransparency = 1
	iconHolder.Parent = row

	AssetUtil.ApplyIcon({
		Parent = iconHolder,
		IconSpec = props.IconSpec,
		Emoji = props.Emoji,
		Size = UDim2.fromScale(0.9, 0.9),
	})

	local textGroup = Instance.new("Frame")
	textGroup.LayoutOrder = 2
	textGroup.AutomaticSize = Enum.AutomaticSize.X
	textGroup.Size = UDim2.fromOffset(0, sim.StatIconSize)
	textGroup.BackgroundTransparency = 1
	textGroup.Parent = row

	local textLayout = Instance.new("UIListLayout")
	textLayout.FillDirection = Enum.FillDirection.Horizontal
	textLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	textLayout.Padding = UDim.new(0, 4)
	textLayout.Parent = textGroup

	local value = Instance.new("TextLabel")
	value.Name = "Value"
	value.LayoutOrder = 1
	value.BackgroundTransparency = 1
	value.AutomaticSize = Enum.AutomaticSize.X
	value.Size = UDim2.fromOffset(0, sim.StatIconSize)
	value.Font = Theme.Font
	value.Text = "0"
	value.TextSize = sim.StatValueSize
	value.TextColor3 = Theme.Colors.TextBright
	value.Parent = textGroup

	local suffix = Instance.new("TextLabel")
	suffix.LayoutOrder = 2
	suffix.BackgroundTransparency = 1
	suffix.AutomaticSize = Enum.AutomaticSize.X
	suffix.Size = UDim2.fromOffset(0, sim.StatIconSize)
	suffix.Font = Theme.FontBody
	suffix.Text = props.Label
	suffix.TextSize = sim.StatLabelSize
	suffix.TextColor3 = Theme.Colors.TextMuted
	suffix.Parent = textGroup

	if props.ShowPlus then
		local plus = Instance.new("ImageButton")
		plus.Name = "PlusButton"
		plus.LayoutOrder = 3
		plus.Size = UDim2.fromOffset(sim.PlusSize, sim.PlusSize)
		plus.BackgroundColor3 = Theme.Colors.Raised
		plus.BackgroundTransparency = 0.1
		plus.AutoButtonColor = false
		plus.Parent = row
		applyCorner(plus, UDim.new(0, 7))

		local plusId = AssetUtil.ResolveId(UIAssets.Icons.Plus)
		if plusId then
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Size = UDim2.fromScale(0.55, 0.55)
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.Position = UDim2.fromScale(0.5, 0.5)
			img.Image = plusId
			img.Parent = plus
		else
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(1, 1)
			t.Font = Theme.FontBold
			t.Text = "+"
			t.TextSize = 14
			t.TextColor3 = props.Color
			t.Parent = plus
		end

		plus.Activated:Connect(function()
			popTween(plus, 0.88)
			if props.OnPlusClick then
				props.OnPlusClick()
			end
		end)
	end

	return capsule, value
end

-- ---------------------------------------------------------------------------
-- UtilityIconButton — icon-only glossy square
-- ---------------------------------------------------------------------------
function HUDComponents.UtilityIconButton(props: {
	Name: string,
	Emoji: string,
	Label: string?,
	ShowLabel: boolean?,
	Color: Color3?,
	IconSpec: { Id: string }?,
	Parent: Instance?,
	OnClick: () -> (),
}): Frame
	local sim = Theme.Simulator
	local showLabel = props.ShowLabel == true

	local container = Instance.new("Frame")
	container.Name = props.Name
	container.Size = if showLabel
		then UDim2.fromOffset(sim.UtilityIconSize + 4, sim.UtilityIconSize + 16)
		else UDim2.fromOffset(sim.UtilityIconSize, sim.UtilityIconSize)
	container.BackgroundTransparency = 1
	container.Parent = props.Parent

	local button = Instance.new("TextButton")
	button.Name = "Button"
	button.Size = UDim2.fromOffset(sim.UtilityIconSize, sim.UtilityIconSize)
	button.BackgroundColor3 = Theme.Colors.Panel
	button.BackgroundTransparency = 0.04
	button.Text = ""
	button.AutoButtonColor = false
	applyCorner(button, UDim.new(0, 12))
	hairline(button, 0.86)
	Components.Outline(button, 2.5) -- CARTOON: thick dark sticker border
	Theme.ApplyGradient(button, 0.08)
	button.Parent = container

	AssetUtil.ApplyNineSlice(button, UIAssets.Frames.UtilityButton, Theme.Colors.Panel, SLICE)

	AssetUtil.ApplyIcon({
		Parent = button,
		IconSpec = props.IconSpec,
		Emoji = props.Emoji,
		Size = UDim2.fromOffset(26, 26),
	})

	if showLabel and props.Label then
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, 0, 0, 12)
		label.Position = UDim2.fromOffset(0, sim.UtilityIconSize + 2)
		label.Font = Theme.FontBold
		label.Text = props.Label
		label.TextSize = 8
		label.TextColor3 = Theme.Colors.TextMuted
		label.Parent = container
	end

	button.MouseEnter:Connect(function()
		AssetUtil.ClearAssetBackground(button)
		AssetUtil.ApplyNineSlice(button, UIAssets.Frames.UtilityButtonHover, Theme.Lighten(Theme.Colors.Panel, 0.06), SLICE)
	end)
	button.MouseLeave:Connect(function()
		AssetUtil.ClearAssetBackground(button)
		AssetUtil.ApplyNineSlice(button, UIAssets.Frames.UtilityButton, Theme.Colors.Panel, SLICE)
	end)
	button.Activated:Connect(function()
		popTween(button, 0.9)
		props.OnClick()
	end)

	return container
end

-- ---------------------------------------------------------------------------
-- SideMenuButton — continuous shell matching utility/stat HUD chrome
-- ---------------------------------------------------------------------------
function HUDComponents.SideMenuButton(props: {
	Name: string,
	Emoji: string,
	Label: string,
	Color: Color3?,
	IconSpec: { Id: string }?,
	Parent: Instance?,
	OnClick: () -> (),
}): Frame
	local refs = SideMenuButton.Create({
		Id = props.Name,
		Label = props.Label,
		Emoji = props.Emoji,
		IconSpec = props.IconSpec,
		Color = props.Color,
		Parent = props.Parent,
		OnClick = props.OnClick,
	})
	return refs.Holder
end

function HUDComponents.SetSideMenuSelected(holder: Frame, selected: boolean, _state: string?)
	SideMenuButton.SetSelected(holder, selected)
end

function HUDComponents.LayoutStaggerNav(dock: Frame, holders: { Frame })
	SideMenuButton.LayoutStaggerNav(dock, holders)
end

function HUDComponents.NotificationBadge(parent: Instance): TextLabel
	return SideMenuButton.CreateBadge(parent)
end

-- ---------------------------------------------------------------------------
-- ProfileCard
-- ---------------------------------------------------------------------------
function HUDComponents.ProfileCard(props: { Parent: Instance? }): {
	Frame: Frame,
	Avatar: ImageLabel,
	NameLabel: TextLabel,
	RankLabel: TextLabel,
	VIPBadge: Frame,
	ProgressFill: Frame,
	ProgressText: TextLabel,
}
	local hud = Theme.HUD
	local card = Instance.new("Frame")
	card.Name = "ProfileCard"
	card.Size = UDim2.fromOffset(hud.ProfileWidth, hud.ProfileHeight)
	card.BackgroundColor3 = Theme.Colors.Panel
	card.BackgroundTransparency = 0.03
	applyCorner(card, UDim.new(0, 18))
	hairline(card, 0.84) -- avatar ring is the one accent
	Components.Outline(card, 3) -- CARTOON: thick dark sticker border
	Theme.ApplyGradient(card, 0.08)
	card.Parent = props.Parent
	AssetUtil.ApplyNineSlice(card, UIAssets.Frames.ProfileCard, Theme.Colors.Panel, SLICE)

	local avatarFrame = Instance.new("Frame")
	avatarFrame.Size = UDim2.fromOffset(62, 62)
	avatarFrame.Position = UDim2.fromOffset(12, 13)
	avatarFrame.BackgroundColor3 = Theme.Colors.Well
	avatarFrame.BackgroundTransparency = 0.12
	applyCorner(avatarFrame, UDim.new(0, 14))
	colorStroke(avatarFrame, Theme.Colors.Accent, 0.35)
	avatarFrame.Parent = card
	AssetUtil.ApplyBackground(avatarFrame, UIAssets.Profile.AvatarFrame, Theme.Colors.Well, 0.12)

	local avatar = Instance.new("ImageLabel")
	avatar.Size = UDim2.new(1, -4, 1, -4)
	avatar.Position = UDim2.fromOffset(2, 2)
	avatar.BackgroundTransparency = 1
	avatar.ScaleType = Enum.ScaleType.Crop
	applyCorner(avatar, UDim.new(0, 12))
	avatar.Parent = avatarFrame

	local vipBadge = Instance.new("Frame")
	vipBadge.Name = "VIPBadge"
	vipBadge.Size = UDim2.fromOffset(24, 24)
	vipBadge.AnchorPoint = Vector2.new(1, 0)
	vipBadge.Position = UDim2.new(1, 8, 0, -8)
	vipBadge.BackgroundColor3 = Theme.Colors.VIPGold
	vipBadge.Visible = false
	applyCorner(vipBadge, Theme.CornerRadiusPill)
	colorStroke(vipBadge, Theme.Colors.Navy, 0, 2)
	vipBadge.Parent = avatarFrame
	local vipId = AssetUtil.ResolveId(UIAssets.Icons.VIPBadge)
	if vipId then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = vipId
		img.Parent = vipBadge
	else
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Text = "👑"
		t.TextSize = 12
		t.Parent = vipBadge
	end

	local nameLabel = Components.Label({
		Text = "Player",
		Size = UDim2.new(1, -90, 0, 22),
		Position = UDim2.fromOffset(84, 14),
		TextSize = 15,
		Color = Theme.Colors.TextBright,
		Parent = card,
	})
	local rankLabel = Components.Label({
		Text = "Ascension 0",
		Size = UDim2.new(1, -90, 0, 16),
		Position = UDim2.fromOffset(84, 36),
		TextSize = 11,
		Bold = false,
		Color = Theme.Colors.Purple,
		Parent = card,
	})
	local _, fill, text = Components.ProgressBar({
		Size = UDim2.new(1, -96, 0, 14),
		Position = UDim2.fromOffset(84, 58),
		Color = Theme.Colors.Purple,
		Parent = card,
	})

	return {
		Frame = card,
		Avatar = avatar,
		NameLabel = nameLabel,
		RankLabel = rankLabel,
		VIPBadge = vipBadge,
		ProgressFill = fill,
		ProgressText = text,
	}
end

function HUDComponents.QuestTrackerPanel(props: { Parent: Instance }): { Panel: Frame, Holder: Frame }
	local panel = Instance.new("Frame")
	panel.Name = "QuestTracker"
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.Size = UDim2.new(1, 0, 0, 0)
	panel.BackgroundColor3 = Theme.Colors.Panel
	panel.BackgroundTransparency = 0.03
	applyCorner(panel, UDim.new(0, 16))
	hairline(panel, 0.86)
	Components.Outline(panel, 2.5) -- CARTOON: thick dark sticker border
	Theme.ApplyGradient(panel, 0.08)
	panel.Parent = props.Parent
	AssetUtil.ApplyNineSlice(panel, UIAssets.Frames.QuestTracker, Theme.Colors.Panel, SLICE)

	AssetUtil.ApplyIcon({
		Parent = panel,
		IconSpec = UIAssets.Icons.Quests,
		Emoji = Theme.EmojiIcons.Quests,
		Size = UDim2.fromOffset(20, 20),
		Position = UDim2.fromOffset(14, 12),
		AnchorPoint = Vector2.new(0, 0),
	})
	Components.Label({
		Text = "Quests",
		Size = UDim2.new(1, -40, 0, 20),
		Position = UDim2.fromOffset(40, 12),
		TextSize = 13,
		Color = Theme.Colors.TextBright,
		Parent = panel,
	})

	local holder = Instance.new("Frame")
	holder.Name = "QuestRows"
	holder.Position = UDim2.fromOffset(12, 40)
	holder.Size = UDim2.new(1, -24, 0, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.BackgroundTransparency = 1
	holder.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.Parent = holder

	local bottomPad = Instance.new("Frame")
	bottomPad.Size = UDim2.new(1, 0, 0, 10)
	bottomPad.BackgroundTransparency = 1
	bottomPad.LayoutOrder = 999
	bottomPad.Parent = holder

	return { Panel = panel, Holder = holder }
end

function HUDComponents.QuestTrackerRow(props: {
	Parent: Instance,
	LayoutOrder: number,
	Title: string,
	Progress: number,
	Target: number,
})
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 44)
	row.BackgroundColor3 = Theme.Colors.Well
	row.BackgroundTransparency = 0.3
	row.LayoutOrder = props.LayoutOrder
	applyCorner(row, UDim.new(0, 10))
	hairline(row, 0.92)
	row.Parent = props.Parent
	AssetUtil.ApplyNineSlice(row, UIAssets.Frames.ListRow, Theme.Colors.Well, SLICE)

	Components.Label({
		Text = props.Title,
		Size = UDim2.new(1, -8, 0, 16),
		Position = UDim2.fromOffset(8, 4),
		TextSize = 11,
		Bold = false,
		Color = Theme.Colors.TextSoft,
		Parent = row,
	})
	local _, fill, text = Components.ProgressBar({
		Size = UDim2.new(1, -16, 0, 12),
		Position = UDim2.fromOffset(8, 26),
		Color = Theme.Colors.Accent,
		Parent = row,
	})
	Components.SetProgress(fill, props.Progress / math.max(props.Target, 1))
	local NumberFormatter = require(game:GetService("ReplicatedStorage").Shared.modules.NumberFormatter)
	text.Text = `{NumberFormatter.FormatShort(props.Progress)}/{NumberFormatter.FormatShort(props.Target)}`
end

function HUDComponents.GameplayBar(props: {
	Parent: Instance,
	ProximityMiningEnabled: boolean,
	OnSellAll: () -> (),
	OnAutoMineToggle: (boolean) -> (),
}): { Bar: Frame, EnergyFill: Frame, EnergyValueLabel: TextLabel }
	local hud = Theme.HUD
	local bar = Instance.new("Frame")
	bar.Name = "BottomBar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -hud.BottomMargin)
	bar.Size = UDim2.fromOffset(hud.BottomBarWidth, hud.BottomBarHeight)
	bar.BackgroundColor3 = Theme.Colors.Panel2
	bar.BackgroundTransparency = 0.02
	bar.ClipsDescendants = false
	applyCorner(bar, UDim.new(0, 22))
	hairline(bar, 0.84)
	Components.Outline(bar, 3) -- CARTOON: thick dark sticker border
	Theme.ApplyGradient(bar, 0.08)
	bar.Parent = props.Parent
	AssetUtil.ApplyNineSlice(bar, UIAssets.Frames.BottomBar, Theme.Colors.Panel2, SLICE)

	local iconHolder = Instance.new("Frame")
	iconHolder.Size = UDim2.fromOffset(30, 30)
	iconHolder.Position = UDim2.fromOffset(16, 14)
	iconHolder.BackgroundTransparency = 1
	iconHolder.Parent = bar
	AssetUtil.ApplyIcon({
		Parent = iconHolder,
		IconSpec = UIAssets.Gameplay.Energy,
		Emoji = Theme.EmojiIcons.Energy,
		Size = UDim2.fromScale(0.72, 0.72),
	})

	local energyValueLabel = Components.Label({
		Text = "0 / 0",
		Size = UDim2.new(0, 200, 0, 18),
		Position = UDim2.fromOffset(52, 14),
		TextSize = 14,
		Color = Theme.Colors.TextBright,
		Parent = bar,
	})
	Components.Label({
		Text = "Energy",
		Size = UDim2.fromOffset(60, 14),
		Position = UDim2.fromOffset(52, 32),
		TextSize = 10,
		Bold = false,
		Color = Theme.Colors.TextMuted,
		Parent = bar,
	})

	local _, fill = Components.ProgressBar({
		Size = UDim2.fromOffset(300, 12),
		Position = UDim2.fromOffset(16, 52),
		Color = Theme.Colors.Accent,
		Parent = bar,
	})

	local divider = Instance.new("Frame")
	divider.BackgroundColor3 = Color3.new(1, 1, 1)
	divider.BackgroundTransparency = 0.9
	divider.BorderSizePixel = 0
	divider.Size = UDim2.fromOffset(2, 44)
	divider.Position = UDim2.fromOffset(330, 16)
	divider.Parent = bar

	if props.ProximityMiningEnabled then
		Components.Label({
			Text = "Auto-Mine",
			Size = UDim2.fromOffset(80, 12),
			Position = UDim2.fromOffset(346, 16),
			TextSize = 9,
			Bold = false,
			Color = Theme.Colors.TextSoft,
			Parent = bar,
		})
		Components.ToggleSwitch({
			Value = false,
			Size = UDim2.fromOffset(52, 26),
			Position = UDim2.fromOffset(358, 36),
			Parent = bar,
			OnToggle = props.OnAutoMineToggle,
		})
	end

	UIButtonStyles.Create({
		Text = "SELL ALL",
		Size = UDim2.fromOffset(118, 46),
		Position = UDim2.new(1, -134, 0.5, -23),
		Style = "GoldAction",
		TextSize = 14,
		Parent = bar,
		OnClick = props.OnSellAll,
	})

	return { Bar = bar, EnergyFill = fill, EnergyValueLabel = energyValueLabel }
end

return HUDComponents
