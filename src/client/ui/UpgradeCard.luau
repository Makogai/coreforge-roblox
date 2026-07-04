--!strict
-- Premium upgrade card for the Upgrades modal (2-col grid, hover glow, buy flow).

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
local Components = require(script.Parent.Components)
local UpgradePresentation = require(script.Parent.UpgradePresentation)

export type UpgradeCardData = {
	Id: string,
	DisplayName: string,
	Description: string,
	Level: number,
	MaxLevel: number,
	Cost: number,
	Currency: string,
	Locked: boolean,
	LockReason: string?,
	Affordable: boolean,
	Maxed: boolean,
}

export type UpgradeCardRefs = {
	Card: Frame,
	Update: (data: UpgradeCardData) -> (),
	PulseSuccess: () -> (),
	ShakeBuy: () -> (),
}

local CARD_HEIGHT = Theme.UpgradeLayout.CardHeight

local function applyCorner(instance: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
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

local function formatCost(data: UpgradeCardData): string
	if data.Locked then
		return data.LockReason or "Locked"
	end
	if data.Maxed then
		return "MAX"
	end
	local NumberFormatter = require(game:GetService("ReplicatedStorage").Shared.modules.NumberFormatter)
	local label = UpgradePresentation.CurrencyLabel(data.Currency)
	return `{NumberFormatter.FormatShort(data.Cost)} {label}`
end

local UpgradeCard = {}

function UpgradeCard.Create(props: {
	UpgradeId: string,
	LayoutOrder: number,
	Parent: Instance,
	OnBuy: () -> (),
}): UpgradeCardRefs
	local visual = UpgradePresentation.Get(props.UpgradeId)
	local accent = visual.Accent

	local card = Instance.new("Frame")
	card.Name = props.UpgradeId .. "Card"
	card.Size = UDim2.new(1, -4, 0, CARD_HEIGHT - 4)
	card.Position = UDim2.fromOffset(2, 2)
	card.BackgroundColor3 = Theme.Colors.Panel
	card.BackgroundTransparency = 0.04
	card.LayoutOrder = props.LayoutOrder
	applyCorner(card, Theme.UpgradeLayout.CardRadius)
	card.Parent = props.Parent

	local stroke = colorStroke(card, accent, 0.62)
	Theme.ApplyGradient(card, 0.1)

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, Theme.UpgradeLayout.CardPadding)
	padding.PaddingBottom = UDim.new(0, Theme.UpgradeLayout.CardPadding)
	padding.PaddingLeft = UDim.new(0, Theme.UpgradeLayout.CardPadding)
	padding.PaddingRight = UDim.new(0, Theme.UpgradeLayout.CardPadding)
	padding.Parent = card

	-- icon box ----------------------------------------------------------------
	local iconBox = Instance.new("Frame")
	iconBox.Name = "IconBox"
	iconBox.Size = UDim2.fromOffset(Theme.UpgradeLayout.IconSize, Theme.UpgradeLayout.IconSize)
	iconBox.BackgroundColor3 = Theme.Colors.Well
	iconBox.BackgroundTransparency = 0.15
	applyCorner(iconBox, Theme.UpgradeLayout.IconRadius)
	iconBox.Parent = card
	colorStroke(iconBox, accent, 0.45)

	local iconId = UpgradePresentation.GetIconId(visual)
	if iconId then
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(0.62, 0.62)
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.Image = iconId
		image.Parent = iconBox
	else
		local glyph = Instance.new("TextLabel")
		glyph.BackgroundTransparency = 1
		glyph.Size = UDim2.fromScale(1, 1)
		glyph.Font = Enum.Font.GothamBold
		glyph.Text = visual.Emoji
		glyph.TextSize = math.floor(Theme.UpgradeLayout.IconSize * 0.46)
		glyph.Parent = iconBox
	end

	-- level badge -------------------------------------------------------------
	local levelBadge = Instance.new("TextLabel")
	levelBadge.Name = "LevelBadge"
	levelBadge.AnchorPoint = Vector2.new(1, 0)
	levelBadge.Position = UDim2.new(1, 0, 0, 0)
	levelBadge.Size = UDim2.fromOffset(88, 22)
	levelBadge.BackgroundColor3 = Theme.Colors.Well
	levelBadge.BackgroundTransparency = 0.2
	levelBadge.Font = Theme.FontBold
	levelBadge.Text = "Lv 0/0"
	levelBadge.TextSize = Theme.UpgradeLayout.BadgeTextSize
	levelBadge.TextColor3 = Theme.Colors.TextSoft
	applyCorner(levelBadge, 11) -- pill (badge is 22px tall); local applyCorner takes a NUMBER
	levelBadge.Parent = card
	colorStroke(levelBadge, Theme.Colors.Slate, 0.55, 1)

	-- title + description -----------------------------------------------------
	local textLeft = Theme.UpgradeLayout.IconSize + 12
	local title = Components.Label({
		Text = "Upgrade",
		Size = UDim2.new(1, -(textLeft + 96), 0, 20),
		Position = UDim2.fromOffset(textLeft, 0),
		TextSize = Theme.UpgradeLayout.TitleSize,
		Color = Theme.Colors.TextBright,
		Parent = card,
	})

	local description = Components.Label({
		Text = "",
		Size = UDim2.new(1, -(textLeft + 8), 0, 32),
		Position = UDim2.fromOffset(textLeft, 22),
		TextSize = Theme.UpgradeLayout.DescSize,
		Bold = false,
		Color = Theme.Colors.TextMuted,
		Parent = card,
	})
	description.TextTruncate = Enum.TextTruncate.AtEnd

	-- progress ----------------------------------------------------------------
	local layout = Theme.UpgradeLayout
	local progressY = layout.IconSize + layout.ProgressGap
	local _, progressFill = Components.ProgressBar({
		Size = UDim2.new(1, 0, 0, layout.ProgressHeight),
		Position = UDim2.fromOffset(0, progressY),
		Color = accent,
		Parent = card,
	})

	-- footer: cost + buy (directly under progress bar)
	local footerY = progressY + layout.ProgressHeight + layout.FooterGap

	local costLabel = Components.Label({
		Text = "...",
		Size = UDim2.new(0.55, 0, 0, Theme.UpgradeLayout.ButtonHeight),
		Position = UDim2.fromOffset(0, footerY),
		TextSize = Theme.UpgradeLayout.CostSize,
		Color = Theme.Colors.Coins,
		Parent = card,
	})
	costLabel.TextYAlignment = Enum.TextYAlignment.Center

	local buyButton = Components.Button({
		Text = "BUY",
		Size = UDim2.fromOffset(Theme.UpgradeLayout.ButtonWidth, Theme.UpgradeLayout.ButtonHeight),
		Position = UDim2.new(1, -Theme.UpgradeLayout.ButtonWidth, 0, footerY),
		Color = accent,
		TextSize = Theme.UpgradeLayout.ButtonTextSize,
		Parent = card,
		OnClick = props.OnBuy,
	})
	buyButton.Name = "BuyButton"
	buyButton.ZIndex = 3
	levelBadge.ZIndex = 3
	costLabel.ZIndex = 3

	-- hover glow (transparent hit layer; buy button sits above)
	local function setHover(active: boolean)
		if not Theme.AnimationsEnabled then
			return
		end
		local targetTransparency = if active then 0.35 else 0.62
		local targetBg = if active then Theme.Lighten(Theme.Colors.Panel, 0.04) else Theme.Colors.Panel
		TweenService:Create(stroke, Theme.TweenFast, { Transparency = targetTransparency }):Play()
		TweenService:Create(card, Theme.TweenFast, { BackgroundColor3 = targetBg }):Play()
	end

	local hit = Instance.new("TextButton")
	hit.Name = "HoverHit"
	hit.Size = UDim2.fromScale(1, 1)
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.ZIndex = 1
	hit.Parent = card
	hit.MouseEnter:Connect(function()
		setHover(true)
	end)
	hit.MouseLeave:Connect(function()
		setHover(false)
	end)

	local function applyState(data: UpgradeCardData)
		local cardAccent = if data.Locked then Theme.Colors.Slate else accent
		title.Text = data.DisplayName
		description.Text = if data.Locked and data.LockReason then data.LockReason else data.Description
		levelBadge.Text = `Lv {data.Level}/{data.MaxLevel}`

		local fraction = if data.MaxLevel > 0 then data.Level / data.MaxLevel else 0
		Components.SetProgress(progressFill, fraction, true)
		progressFill.BackgroundColor3 = cardAccent

		costLabel.Text = formatCost(data)
		if data.Locked then
			costLabel.TextColor3 = Theme.Colors.TextFaint
		elseif data.Maxed then
			costLabel.TextColor3 = Theme.Colors.TextMuted
		else
			costLabel.TextColor3 = UpgradePresentation.CurrencyAccent(data.Currency)
		end

		if data.Locked then
			buyButton.Text = "LOCKED"
			buyButton.BackgroundColor3 = Theme.Colors.Raised
			buyButton.TextColor3 = Theme.Colors.TextFaint
			buyButton.AutoButtonColor = false
			card.BackgroundTransparency = 0.35
			stroke.Color = Theme.Colors.Slate
			stroke.Transparency = 0.72
		elseif data.Maxed then
			buyButton.Text = "MAX"
			buyButton.BackgroundColor3 = Theme.Colors.Raised
			buyButton.TextColor3 = Theme.Colors.TextMuted
			card.BackgroundTransparency = 0.04
			stroke.Color = cardAccent
		else
			buyButton.Text = "BUY"
			buyButton.BackgroundColor3 = cardAccent
			buyButton.TextColor3 = if cardAccent == Theme.Colors.Gold
				then Theme.Colors.TextOnGold
				else Theme.Colors.TextOnAccent
			card.BackgroundTransparency = 0.04
			stroke.Color = cardAccent
			if not data.Affordable then
				costLabel.TextColor3 = Theme.Colors.DangerBright
			end
		end
	end

	local function pulseSuccess()
		if not Theme.AnimationsEnabled then
			return
		end
		local original = stroke.Transparency
		stroke.Transparency = 0.15
		TweenService:Create(stroke, Theme.TweenMed, { Transparency = original }):Play()
	end

	local function shakeBuy()
		if not Theme.AnimationsEnabled then
			return
		end
		local origin = buyButton.Position
		for i = 1, 4 do
			local offset = if i % 2 == 0 then 0 else (if i == 1 then -4 else 4)
			buyButton.Position = origin + UDim2.fromOffset(offset, 0)
			task.wait(0.04)
		end
		buyButton.Position = origin
	end

	return {
		Card = card,
		Update = applyState,
		PulseSuccess = pulseSuccess,
		ShakeBuy = shakeBuy,
	}
end

return UpgradeCard
