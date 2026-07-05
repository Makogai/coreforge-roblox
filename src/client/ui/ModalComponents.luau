--!strict
-- ModalComponents: glossy simulator modal shell + reusable panel rows/cards.

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
local UIAssets = require(script.Parent.UIAssets)
local AssetUtil = require(script.Parent.AssetUtil)
local Components = require(script.Parent.Components)
local UIButtonStyles = require(script.Parent.UIButtonStyles)

local ModalComponents = {}

local SLICE = Theme.Simulator.NineSliceCenter

local function applyCorner(instance: Instance, radius: UDim?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or Theme.CornerRadius
	corner.Parent = instance
end

local function hairline(instance: Instance, transparency: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = transparency or 0.86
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

-- ---------------------------------------------------------------------------
-- ModalWindow — simulator modal shell (9-slice body + banner header)
-- ---------------------------------------------------------------------------
function ModalComponents.ModalWindow(props: {
	Title: string,
	Subtitle: string?,
	Emoji: string?,
	Accent: Color3?,
	Size: UDim2?,
	Parent: Instance?,
	OnClose: (() -> ())?,
	HeaderIconSpec: { Id: string }?,
}): (Frame, Frame)
	local accent = props.Accent or Theme.Colors.Accent
	local modal = Theme.Modal
	local sim = Theme.Simulator

	local panel = Instance.new("Frame")
	panel.Name = props.Title .. "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = props.Size or UDim2.fromScale(modal.DefaultWidthScale, modal.DefaultHeightScale)
	panel.BackgroundColor3 = Theme.Colors.Panel2
	panel.BackgroundTransparency = 0.02
	applyCorner(panel, Theme.CornerRadiusPanel)
	panel.ClipsDescendants = true
	panel.Parent = props.Parent

	AssetUtil.ApplyNineSlice(panel, UIAssets.Frames.ModalBackground, Theme.Colors.Panel2, SLICE)
	hairline(panel, modal.OuterStrokeTransparency)
	colorStroke(panel, accent, modal.GlowStrokeTransparency, 2)
	Theme.ApplyPanelGradient(panel)

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(modal.MinWidth, modal.MinHeight)
	sizeConstraint.MaxSize = Vector2.new(modal.MaxWidth, modal.MaxHeight)
	sizeConstraint.Parent = panel

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, sim.ModalHeaderBannerHeight)
	header.BackgroundTransparency = 1
	header.ZIndex = 5
	header.Parent = panel

	local banner = Instance.new("Frame")
	banner.Size = UDim2.new(1, -modal.Padding * 2, 0, sim.ModalHeaderBannerHeight - 12)
	banner.Position = UDim2.fromOffset(modal.Padding, 6)
	banner.BackgroundColor3 = Theme.Colors.Panel
	banner.BackgroundTransparency = 0.1
	applyCorner(banner, UDim.new(0, 16))
	banner.ZIndex = 1
	banner.Parent = header
	AssetUtil.ApplyNineSlice(banner, UIAssets.Frames.ModalHeader, Theme.Colors.Panel, SLICE)
	colorStroke(banner, accent, 0.5)

	local iconSpec = props.HeaderIconSpec
	AssetUtil.ApplyIcon({
		Parent = banner,
		IconSpec = iconSpec,
		Emoji = props.Emoji or "📦",
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.fromOffset(14, 18),
		AnchorPoint = Vector2.new(0, 0.5),
	})

	local titleLabel = Components.Label({
		Text = props.Title,
		Size = UDim2.new(1, -120, 0, 32),
		Position = UDim2.fromOffset(62, if props.Subtitle then 10 else 20),
		TextSize = Theme.TextSizes.Title + 6, -- big chunky headline
		Color = Color3.new(1, 1, 1),
		Parent = banner,
	})
	titleLabel.TextStrokeColor3 = Theme.Colors.Outline
	titleLabel.TextStrokeTransparency = 0.25
	if props.Subtitle then
		Components.Label({
			Text = props.Subtitle,
			Size = UDim2.new(1, -120, 0, 18),
			Position = UDim2.fromOffset(62, 44),
			TextSize = 12,
			Bold = false,
			Color = Theme.Colors.TextMuted,
			Parent = banner,
		})
	end

	local closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseButton"
	closeButton.AnchorPoint = Vector2.new(1, 0.5)
	closeButton.Position = UDim2.new(1, -12, 0.5, 0)
	closeButton.Size = UDim2.fromOffset(36, 36)
	closeButton.BackgroundColor3 = Theme.Colors.CloseRed
	closeButton.Font = Theme.FontBold
	closeButton.Text = "X"
	closeButton.TextSize = 20
	closeButton.TextColor3 = Color3.new(1, 1, 1)
	closeButton.TextStrokeColor3 = Theme.Colors.Outline
	closeButton.TextStrokeTransparency = 0.4
	closeButton.AutoButtonColor = false
	closeButton.ZIndex = 6
	applyCorner(closeButton, UDim.new(0, 11))
	Theme.ApplyGradient(closeButton, 0.22)
	Components.Outline(closeButton, 3) -- CANDY: red glossy close (mockup)
	closeButton.Parent = banner
	if props.OnClose then
		closeButton.Activated:Connect(props.OnClose)
	end

	local contentTop = sim.ModalHeaderBannerHeight + 4
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Position = UDim2.new(0, modal.Padding, 0, contentTop)
	content.Size = UDim2.new(1, -modal.Padding * 2, 1, -(contentTop + modal.Padding))
	content.BackgroundTransparency = 1
	content.ClipsDescendants = false
	content.Parent = panel

	return panel, content
end

function ModalComponents.ScrollingList(parent: Instance): (ScrollingFrame, UIListLayout)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Scroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = Theme.Colors.Accent
	scroll.ScrollBarImageTransparency = 0.5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.Parent = parent

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = scroll

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, Theme.Simulator.ModalSectionGap)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	return scroll, layout
end

-- ---------------------------------------------------------------------------
-- SectionHeader
-- ---------------------------------------------------------------------------
function ModalComponents.SectionHeader(props: {
	Text: string,
	IconSpec: { Id: string }?,
	Emoji: string?,
	Accent: Color3?,
	LayoutOrder: number?,
	Parent: Instance,
}): Frame
	local row = Instance.new("Frame")
	row.Name = props.Text .. "Section"
	row.Size = UDim2.new(1, 0, 0, 28)
	row.BackgroundTransparency = 1
	row.LayoutOrder = props.LayoutOrder or 0
	row.Parent = props.Parent

	AssetUtil.ApplyIcon({
		Parent = row,
		IconSpec = props.IconSpec,
		Emoji = props.Emoji or "•",
		Size = UDim2.fromOffset(18, 18),
		Position = UDim2.fromOffset(0, 5),
		AnchorPoint = Vector2.new(0, 0),
	})

	Components.Label({
		Text = props.Text,
		Size = UDim2.new(1, -24, 1, 0),
		Position = UDim2.fromOffset(24, 0),
		TextSize = 11,
		Color = props.Accent or Theme.Colors.TextMuted,
		Parent = row,
	}).TextYAlignment = Enum.TextYAlignment.Center

	return row
end

-- ---------------------------------------------------------------------------
-- SettingRow — icon + label + premium toggle
-- ---------------------------------------------------------------------------
function ModalComponents.SettingRow(props: {
	Label: string,
	Value: boolean?,
	LayoutOrder: number?,
	Parent: Instance,
	OnToggle: (boolean) -> (),
}): (Frame, (boolean) -> ())
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, Theme.Simulator.ModalRowHeight)
	row.BackgroundColor3 = Theme.Colors.Panel
	row.BackgroundTransparency = 0.05
	row.LayoutOrder = props.LayoutOrder or 0
	applyCorner(row, UDim.new(0, 14))
	hairline(row, 0.9)
	Theme.ApplyGradient(row, 0.08)
	row.Parent = props.Parent
	AssetUtil.ApplyNineSlice(row, UIAssets.Frames.ListRow, Theme.Colors.Panel, SLICE)

	Components.Label({
		Text = props.Label,
		Size = UDim2.new(0.72, 0, 1, 0),
		Position = UDim2.fromOffset(14, 0),
		TextSize = Theme.TextSizes.Small,
		Parent = row,
	}).TextYAlignment = Enum.TextYAlignment.Center

	local _, setFn = ModalComponents.PremiumToggle({
		Value = props.Value ~= false,
		Size = UDim2.fromOffset(54, 28),
		Position = UDim2.new(1, -66, 0.5, -14),
		Parent = row,
		OnToggle = props.OnToggle,
	})

	return row, setFn
end

function ModalComponents.PremiumToggle(props: {
	Value: boolean,
	Size: UDim2?,
	Position: UDim2?,
	Parent: Instance?,
	OnToggle: (boolean) -> (),
}): (TextButton, (boolean) -> ())
	local track = Instance.new("TextButton")
	track.Size = props.Size or UDim2.fromOffset(54, 28)
	track.Position = props.Position or UDim2.new()
	track.Text = ""
	track.AutoButtonColor = false
	track.BackgroundColor3 = Theme.Colors.Raised
	applyCorner(track, Theme.CornerRadiusPill)
	track.Parent = props.Parent

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(22, 22)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	applyCorner(knob, Theme.CornerRadiusPill)
	knob.Parent = track

	local value = props.Value
	local function paint(v: boolean, animate: boolean)
		local goalPos = v and UDim2.new(1, -24, 0.5, -11) or UDim2.new(0, 2, 0.5, -11)
		local goalColor = v and Theme.Colors.Accent or Theme.Colors.Raised
		AssetUtil.ClearAssetBackground(track)
		if v then
			AssetUtil.ApplyNineSlice(track, UIAssets.Frames.ToggleTrackOn, Theme.Colors.Accent, SLICE)
		else
			AssetUtil.ApplyNineSlice(track, UIAssets.Frames.ToggleTrackOff, Theme.Colors.Raised, SLICE)
		end
		if animate and Theme.AnimationsEnabled then
			TweenService:Create(knob, Theme.TweenFast, { Position = goalPos }):Play()
		else
			knob.Position = goalPos
			track.BackgroundColor3 = goalColor
		end
	end
	paint(value, false)

	track.Activated:Connect(function()
		value = not value
		paint(value, true)
		props.OnToggle(value)
	end)

	return track, function(v: boolean)
		value = v
		paint(v, true)
	end
end

-- ---------------------------------------------------------------------------
-- CodeRedeemCard
-- ---------------------------------------------------------------------------
function ModalComponents.CodeRedeemCard(props: {
	LayoutOrder: number?,
	Parent: Instance,
	OnRedeem: (code: string) -> (),
}): TextBox
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 96)
	card.BackgroundColor3 = Theme.Colors.Panel
	card.BackgroundTransparency = 0.05
	card.LayoutOrder = props.LayoutOrder or 0
	applyCorner(card, UDim.new(0, 16))
	colorStroke(card, Theme.Colors.Gold, 0.55)
	Theme.ApplyGradient(card, 0.1)
	card.Parent = props.Parent
	AssetUtil.ApplyNineSlice(card, UIAssets.Frames.CodeRedeemCard, Theme.Colors.Panel, SLICE)

	Components.Label({
		Text = "Redeem Code",
		Size = UDim2.new(1, -24, 0, 22),
		Position = UDim2.fromOffset(14, 8),
		TextSize = Theme.TextSizes.Body,
		Color = Theme.Colors.Gold,
		Parent = card,
	})

	local input = Components.TextInput({
		Placeholder = "Enter code...",
		Size = UDim2.new(1, -140, 0, 38),
		Position = UDim2.fromOffset(14, 44),
		Parent = card,
	})

	UIButtonStyles.Create({
		Text = "REDEEM",
		Size = UDim2.fromOffset(110, 38),
		Position = UDim2.new(1, -124, 0, 44),
		Style = "CyanAction",
		TextSize = Theme.TextSizes.Small,
		Parent = card,
		OnClick = function()
			if #input.Text > 0 then
				props.OnRedeem(input.Text)
				input.Text = ""
			end
		end,
	})

	return input
end

-- ---------------------------------------------------------------------------
-- ListItemRow — shop/mail/news/quest generic row
-- ---------------------------------------------------------------------------
function ModalComponents.ListItemRow(props: {
	Title: string,
	Subtitle: string?,
	LayoutOrder: number?,
	Accent: Color3?,
	Emoji: string?,
	IconSpec: { Id: string }?,
	ButtonText: string?,
	ButtonColor: Color3?,
	ButtonEnabled: boolean?,
	Parent: Instance,
	OnAction: (() -> ())?,
}): Frame
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 72)
	row.BackgroundColor3 = Theme.Colors.Panel
	row.BackgroundTransparency = 0.04
	row.LayoutOrder = props.LayoutOrder or 0
	applyCorner(row, UDim.new(0, 14))
	local accent = props.Accent or Theme.Colors.Accent
	colorStroke(row, accent, 0.65)
	Theme.ApplyGradient(row, 0.08)
	row.Parent = props.Parent
	AssetUtil.ApplyNineSlice(row, UIAssets.Frames.ListRow, Theme.Colors.Panel, SLICE)

	local iconHolder = Instance.new("Frame")
	iconHolder.Size = UDim2.fromOffset(40, 40)
	iconHolder.Position = UDim2.fromOffset(12, 16)
	iconHolder.BackgroundColor3 = Theme.Colors.Well
	iconHolder.BackgroundTransparency = 0.2
	applyCorner(iconHolder, UDim.new(0, 10))
	colorStroke(iconHolder, accent, 0.45)
	iconHolder.Parent = row

	AssetUtil.ApplyIcon({
		Parent = iconHolder,
		IconSpec = props.IconSpec,
		Emoji = props.Emoji or "📦",
		Size = UDim2.fromScale(0.65, 0.65),
	})

	Components.Label({
		Text = props.Title,
		Size = UDim2.new(1, -180, 0, 22),
		Position = UDim2.fromOffset(60, 14),
		TextSize = Theme.TextSizes.Body,
		Color = Theme.Colors.TextBright,
		Parent = row,
	})
	if props.Subtitle then
		local sub = Components.Label({
			Text = props.Subtitle,
			Size = UDim2.new(1, -180, 0, 28),
			Position = UDim2.fromOffset(60, 34),
			TextSize = Theme.TextSizes.Small,
			Bold = false,
			Color = Theme.Colors.TextMuted,
			Parent = row,
		})
		sub.Name = "Subtitle"
	end

	if props.ButtonText and props.OnAction then
		UIButtonStyles.Create({
			Text = props.ButtonText,
			Size = UDim2.fromOffset(110, 36),
			Position = UDim2.new(1, -122, 0.5, -18),
			Style = if props.ButtonColor == Theme.Colors.Gold then "GoldAction" else "CyanAction",
			TextSize = Theme.TextSizes.Small,
			Parent = row,
			OnClick = if props.ButtonEnabled ~= false then props.OnAction else nil,
		})
	end

	return row
end

-- ---------------------------------------------------------------------------
-- ProductCard — shop tile
-- ---------------------------------------------------------------------------
function ModalComponents.ProductCard(props: {
	Title: string,
	Subtitle: string?,
	LayoutOrder: number?,
	Accent: Color3?,
	ButtonText: string,
	ButtonEnabled: boolean?,
	Parent: Instance,
	OnBuy: () -> (),
}): Frame
	-- CANDY: the card body IS the category accent (the color the mockup shows),
	-- darkened toward navy for depth. No ApplyNineSlice fallback -- it reset the
	-- body to plain Panel blue, which is exactly why every card read as blue.
	local accent = props.Accent or Theme.Colors.Gold
	local enabled = props.ButtonEnabled ~= false
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, -4, 0, 100)
	card.BackgroundColor3 = accent:Lerp(Theme.Colors.PanelDeep, 0.42) -- vibrant accent body
	card.BackgroundTransparency = 0
	card.LayoutOrder = props.LayoutOrder or 0
	applyCorner(card, UDim.new(0, 16))
	colorStroke(card, accent, 0.12, 2) -- bright accent rim
	Components.Outline(card, 3) -- dark sticker border
	Theme.ApplyGradient(card, 0.18) -- gloss toward bottom
	card.Parent = props.Parent

	Components.Label({
		Text = props.Title,
		Size = UDim2.new(1, -140, 0, 22),
		Position = UDim2.fromOffset(14, 12),
		TextSize = Theme.TextSizes.Body,
		Color = Theme.Colors.TextBright,
		Parent = card,
	})
	if props.Subtitle then
		local sub = Components.Label({
			Text = props.Subtitle,
			Size = UDim2.new(1, -140, 0, 40),
			Position = UDim2.fromOffset(14, 34),
			TextSize = Theme.TextSizes.Small,
			Bold = false,
			Color = Theme.Colors.TextPrimary,
			Parent = card,
		})
		sub.TextTransparency = 0.1
	end

	-- enabled = green BUY; disabled ("Coming Soon") = the card's own accent
	Components.Button({
		Text = props.ButtonText,
		Size = UDim2.fromOffset(120, 40),
		Position = UDim2.new(1, -134, 0.5, -20),
		Color = enabled and Theme.Colors.BuyGreen or Theme.Darken(accent, 0.12),
		TextSize = Theme.TextSizes.Small,
		Parent = card,
		OnClick = if enabled then props.OnBuy else nil,
	})

	return card
end

function ModalComponents.SectionLabel(props: {
	Text: string,
	LayoutOrder: number?,
	Parent: Instance,
}): Frame
	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 26)
	header.BackgroundTransparency = 1
	header.LayoutOrder = props.LayoutOrder or 0
	header.Parent = props.Parent
	Components.Label({
		Text = props.Text,
		Size = UDim2.fromScale(1, 1),
		TextSize = Theme.TextSizes.Small,
		Color = Theme.Colors.TextMuted,
		XAlign = Enum.TextXAlignment.Center,
		Parent = header,
	})
	return header
end

function ModalComponents.TabBar(props: {
	Tabs: { { Id: string, Label: string } },
	SelectedId: string,
	LayoutOrder: number?,
	Parent: Instance,
	OnSelect: (id: string) -> (),
}): Frame
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, 0, 0, 36)
	bar.BackgroundTransparency = 1
	bar.LayoutOrder = props.LayoutOrder or 0
	bar.Parent = props.Parent

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 6)
	layout.Parent = bar

	for _, tab in props.Tabs do
		local selected = tab.Id == props.SelectedId
		UIButtonStyles.Create({
			Text = tab.Label,
			Size = UDim2.new(1 / #props.Tabs, -6, 1, 0),
			Style = if selected then "CyanAction" else "Ghost",
			TextSize = Theme.TextSizes.Small,
			Parent = bar,
			OnClick = function()
				props.OnSelect(tab.Id)
			end,
		})
	end

	return bar
end

function ModalComponents.EmptyState(props: {
	Text: string,
	LayoutOrder: number?,
	Parent: Instance,
}): Frame
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 36)
	row.BackgroundTransparency = 1
	row.LayoutOrder = props.LayoutOrder or 0
	row.Parent = props.Parent
	Components.Label({
		Text = props.Text,
		Size = UDim2.fromScale(1, 1),
		TextSize = Theme.TextSizes.Small,
		Bold = false,
		Color = Theme.Colors.Accent,
		XAlign = Enum.TextXAlignment.Center,
		Parent = row,
	})
	return row
end

return ModalComponents
