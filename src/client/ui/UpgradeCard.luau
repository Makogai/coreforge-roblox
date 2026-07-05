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

	-- CARTOON: accent-DOMINANT card body, thick dark outline + bright accent rim.
	-- Start from the accent and darken toward navy (not from navy toward accent)
	-- so cyan/gold/purple cards genuinely read as those colors and pop on the
	-- deep-navy modal body.
	local baseTint = accent:Lerp(Theme.Colors.PanelDeep, 0.42)
	local card = Instance.new("Frame")
	card.Name = props.UpgradeId .. "Card"
	card.Size = UDim2.new(1, -4, 0, CARD_HEIGHT - 4)
	card.Position = UDim2.fromOffset(2, 2)
	card.BackgroundColor3 = baseTint
	card.LayoutOrder = props.LayoutOrder
	applyCorner(card, Theme.UpgradeLayout.CardRadius + 2)
	card.Parent = props.Parent

	local stroke = colorStroke(card, accent, 0.1, 2) -- bright accent rim
	Components.Outline(card, 3) -- dark sticker border
	Theme.ApplyGradient(card, 0.16) -- gentle darken toward bottom (less mud)

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, Theme.UpgradeLayout.CardPadding)
	padding.PaddingBottom = UDim.new(0, Theme.UpgradeLayout.CardPadding)
	padding.PaddingLeft = UDim.new(0, Theme.UpgradeLayout.CardPadding)
	padding.PaddingRight = UDim.new(0, Theme.UpgradeLayout.CardPadding)
	padding.Parent = card

	-- icon chip (glossy accent chip -- mockup uses a hexagon; a hex frame
	-- sprite in UIAssets would make this exact, otherwise it's a rounded chip)
	local chip = Components.IconChip({
		Emoji = visual.Emoji,
		Color = accent,
		Size = Theme.UpgradeLayout.IconSize,
		IconId = UpgradePresentation.GetIconId(visual),
		Parent = card,
	})
	chip.ZIndex = 4

	-- level badge (accent-tinted pill, dark outline, white text) --------------
	local levelBadge = Instance.new("TextLabel")
	levelBadge.Name = "LevelBadge"
	levelBadge.AnchorPoint = Vector2.new(1, 0)
	levelBadge.Position = UDim2.new(1, 0, 0, 0)
	levelBadge.Size = UDim2.fromOffset(90, 24)
	levelBadge.BackgroundColor3 = Theme.Darken(accent, 0.35)
	levelBadge.Font = Theme.FontBold
	levelBadge.Text = "Lv 0/0"
	levelBadge.TextSize = Theme.UpgradeLayout.BadgeTextSize
	levelBadge.TextColor3 = Color3.new(1, 1, 1)
	levelBadge.TextStrokeColor3 = Theme.Colors.Outline
	levelBadge.TextStrokeTransparency = 0.5
	applyCorner(levelBadge, 12)
	levelBadge.Parent = card
	Components.Outline(levelBadge, 2)

	-- title + description -----------------------------------------------------
	local textLeft = Theme.UpgradeLayout.IconSize + 12
	local title = Components.Label({
		Text = "Upgrade",
		Size = UDim2.new(1, -(textLeft + 96), 0, 22),
		Position = UDim2.fromOffset(textLeft, 0),
		TextSize = Theme.UpgradeLayout.TitleSize + 3,
		Color = Color3.new(1, 1, 1),
		Parent = card,
	})
	title.TextStrokeColor3 = Theme.Colors.Outline
	title.TextStrokeTransparency = 0.5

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

	-- hover: brighten the accent rim (card keeps its accent tint)
	local function setHover(active: boolean)
		if not Theme.AnimationsEnabled then
			return
		end
		TweenService:Create(stroke, Theme.TweenFast, { Transparency = if active then 0 else 0.1 }):Play()
		TweenService:Create(card, Theme.TweenFast, {
			BackgroundColor3 = if active then Theme.Lighten(baseTint, 0.06) else baseTint,
		}):Play()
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
			card.BackgroundTransparency = 0.4
			stroke.Color = Theme.Colors.Slate
			stroke.Transparency = 0.6
		elseif data.Maxed then
			buyButton.Text = "MAX"
			buyButton.BackgroundColor3 = Theme.Colors.Raised
			buyButton.TextColor3 = Theme.Colors.TextMuted
			card.BackgroundTransparency = 0
			stroke.Color = cardAccent
			stroke.Transparency = 0.15
		else
			-- affordable = green BUY (mockup); otherwise the card's accent
			buyButton.Text = "BUY"
			buyButton.BackgroundColor3 = data.Affordable and Theme.Colors.BuyGreen or cardAccent
			buyButton.TextColor3 = Color3.new(1, 1, 1)
			card.BackgroundTransparency = 0
			stroke.Color = cardAccent
			stroke.Transparency = 0.15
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
