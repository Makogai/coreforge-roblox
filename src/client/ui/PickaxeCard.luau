--!strict
-- PickaxeCard: card for the Pickaxes tab of the Upgrades modal. State machine:
--   NOT OWNED             -> gold "BUY — price"
--   OWNED (not equipped)  -> "EQUIP" + "UPGRADE — cost" + level bar
--   EQUIPPED              -> "EQUIPPED" pill + "UPGRADE — cost" / "MAX"
-- Mirrors UpgradeCard's API: Create -> { Card, Update(data), PulseSuccess, ShakeBuy }.

local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local NumberFormatter = require(Shared.modules.NumberFormatter)

local Theme = require(script.Parent.Theme)
local Components = require(script.Parent.Components)
local PickaxePresentation = require(script.Parent.PickaxePresentation)

export type PickaxeCardData = {
	Id: string,
	DisplayName: string,
	Description: string,
	PowerText: string, -- "Power ×2.20  (+0.18/lv)"
	Owned: boolean,
	Equipped: boolean,
	Level: number,
	MaxLevel: number,
	Cost: number, -- buy price OR next upgrade cost
	Currency: string,
	Affordable: boolean,
	Maxed: boolean,
}

export type PickaxeCardRefs = {
	Card: Frame,
	Update: (data: PickaxeCardData) -> (),
	PulseSuccess: () -> (),
	ShakeBuy: () -> (),
}

local PickaxeCard = {}

function PickaxeCard.Create(props: {
	PickaxeId: string,
	LayoutOrder: number,
	Parent: Instance,
	OnBuy: () -> (),
	OnEquip: () -> (),
	OnUpgrade: () -> (),
}): PickaxeCardRefs
	local visual = PickaxePresentation.Get(props.PickaxeId)
	local accent = visual.Accent

	local card = Instance.new("Frame")
	card.Name = props.PickaxeId .. "Card"
	card.Size = UDim2.new(1, -4, 0, Theme.UpgradeLayout.CardHeight - 4)
	card.Position = UDim2.fromOffset(2, 2)
	card.BackgroundColor3 = accent:Lerp(Theme.Colors.PanelDeep, 0.42) -- vibrant accent body
	card.BackgroundTransparency = 0
	card.LayoutOrder = props.LayoutOrder
	Components.ApplyCorner(card, UDim.new(0, Theme.UpgradeLayout.CardRadius + 2))
	Theme.ApplyGradient(card, 0.16)
	card.Parent = props.Parent
	local stroke = Components.ColorStroke(card, accent, 0.12, 2)
	Components.Outline(card, 3) -- dark sticker border

	local padding = Instance.new("UIPadding")
	local pad = Theme.UpgradeLayout.CardPadding
	padding.PaddingTop = UDim.new(0, pad)
	padding.PaddingBottom = UDim.new(0, pad)
	padding.PaddingLeft = UDim.new(0, pad)
	padding.PaddingRight = UDim.new(0, pad)
	padding.Parent = card

	-- icon chip
	local chip = Components.IconChip({
		Emoji = visual.Emoji,
		Color = accent,
		Size = Theme.UpgradeLayout.IconSize,
		Parent = card,
	})
	chip.Position = UDim2.fromOffset(0, 0)

	-- level badge (top-right)
	local levelBadge = Instance.new("TextLabel")
	levelBadge.Name = "LevelBadge"
	levelBadge.AnchorPoint = Vector2.new(1, 0)
	levelBadge.Position = UDim2.new(1, 0, 0, 0)
	levelBadge.Size = UDim2.fromOffset(88, 22)
	levelBadge.BackgroundColor3 = Theme.Colors.Well
	levelBadge.BackgroundTransparency = 0.2
	levelBadge.Font = Theme.FontBold
	levelBadge.Text = ""
	levelBadge.TextSize = Theme.UpgradeLayout.BadgeTextSize
	levelBadge.TextColor3 = Theme.Colors.TextSoft
	Components.ApplyCorner(levelBadge, UDim.new(0, 11))
	Components.ColorStroke(levelBadge, Theme.Colors.Slate, 0.55, 1)
	levelBadge.Parent = card

	local textLeft = Theme.UpgradeLayout.IconSize + 12
	local title = Components.Label({
		Text = "Pickaxe",
		Size = UDim2.new(1, -(textLeft + 96), 0, 20),
		Position = UDim2.fromOffset(textLeft, 0),
		TextSize = Theme.UpgradeLayout.TitleSize,
		Color = Theme.Colors.TextBright,
		Parent = card,
	})

	local powerLabel = Components.Label({
		Text = "",
		Size = UDim2.new(1, -(textLeft + 8), 0, 16),
		Position = UDim2.fromOffset(textLeft, 22),
		TextSize = Theme.UpgradeLayout.DescSize,
		Color = accent,
		Parent = card,
	})

	local description = Components.Label({
		Text = "",
		Size = UDim2.new(1, -(textLeft + 8), 0, 16),
		Position = UDim2.fromOffset(textLeft, 40),
		TextSize = Theme.UpgradeLayout.DescSize,
		Bold = false,
		Color = Theme.Colors.TextMuted,
		Parent = card,
	})
	description.TextTruncate = Enum.TextTruncate.AtEnd

	-- level progress bar
	local layout = Theme.UpgradeLayout
	local progressY = layout.IconSize + layout.ProgressGap
	local progressBack, progressFill = Components.ProgressBar({
		Size = UDim2.new(1, 0, 0, layout.ProgressHeight),
		Position = UDim2.fromOffset(0, progressY),
		Color = accent,
		Parent = card,
	})

	-- footer: cost label + two buttons (left = equip/buy, right = upgrade)
	local footerY = progressY + layout.ProgressHeight + layout.FooterGap
	local costLabel = Components.Label({
		Text = "",
		Size = UDim2.new(0.42, 0, 0, layout.ButtonHeight),
		Position = UDim2.fromOffset(0, footerY),
		TextSize = layout.CostSize,
		Color = Theme.Colors.Coins,
		Parent = card,
	})
	costLabel.TextYAlignment = Enum.TextYAlignment.Center

	local primaryButton = Components.Button({
		Text = "BUY",
		Size = UDim2.fromOffset(layout.ButtonWidth, layout.ButtonHeight),
		Position = UDim2.new(1, -(layout.ButtonWidth * 2 + 8), 0, footerY),
		Color = accent,
		TextSize = layout.ButtonTextSize,
		Parent = card,
		OnClick = function()
			local state = card:GetAttribute("PrimaryAction")
			if state == "Buy" then
				props.OnBuy()
			elseif state == "Equip" then
				props.OnEquip()
			end
		end,
	})
	primaryButton.Name = "PrimaryButton"

	local upgradeButton = Components.Button({
		Text = "UPGRADE",
		Variant = "ghost",
		Size = UDim2.fromOffset(layout.ButtonWidth, layout.ButtonHeight),
		Position = UDim2.new(1, -layout.ButtonWidth, 0, footerY),
		TextSize = layout.ButtonTextSize,
		Parent = card,
		OnClick = function()
			if card:GetAttribute("CanUpgrade") == true then
				props.OnUpgrade()
			end
		end,
	})
	upgradeButton.Name = "UpgradeButton"

	local function applyState(data: PickaxeCardData)
		title.Text = data.DisplayName
		powerLabel.Text = data.PowerText
		description.Text = data.Description
		levelBadge.Text = data.Owned and `Lv {data.Level}/{data.MaxLevel}` or "🔒"
		Components.SetProgress(progressFill, if data.MaxLevel > 0 then data.Level / data.MaxLevel else 0, true)
		progressBack.Visible = data.Owned

		if not data.Owned then
			card:SetAttribute("PrimaryAction", "Buy")
			card:SetAttribute("CanUpgrade", false)
			primaryButton.Text = "BUY"
			primaryButton.BackgroundColor3 = Theme.Colors.Gold
			primaryButton.TextColor3 = Theme.Colors.TextOnGold
			upgradeButton.Visible = false
			costLabel.Text = `{NumberFormatter.FormatShort(data.Cost)} {data.Currency}`
			costLabel.TextColor3 = data.Affordable and Theme.Colors.Coins or Theme.Colors.DangerBright
			card.BackgroundTransparency = 0.22
			stroke.Transparency = 0.75
		else
			card.BackgroundTransparency = 0.04
			stroke.Transparency = data.Equipped and 0.35 or 0.62
			upgradeButton.Visible = true
			if data.Equipped then
				card:SetAttribute("PrimaryAction", "None")
				primaryButton.Text = "EQUIPPED"
				primaryButton.BackgroundColor3 = Theme.Colors.Raised
				primaryButton.TextColor3 = Theme.Colors.TextMuted
			else
				card:SetAttribute("PrimaryAction", "Equip")
				primaryButton.Text = "EQUIP"
				primaryButton.BackgroundColor3 = accent
				primaryButton.TextColor3 = Theme.Colors.TextOnAccent
			end
			if data.Maxed then
				card:SetAttribute("CanUpgrade", false)
				upgradeButton.Text = "MAX"
				upgradeButton.TextColor3 = Theme.Colors.TextFaint
				costLabel.Text = "Fully upgraded"
				costLabel.TextColor3 = Theme.Colors.TextMuted
			else
				card:SetAttribute("CanUpgrade", true)
				upgradeButton.Text = "UPGRADE"
				upgradeButton.TextColor3 = Theme.Colors.TextSoft
				costLabel.Text = `⬆ {NumberFormatter.FormatShort(data.Cost)} {data.Currency}`
				costLabel.TextColor3 = data.Affordable and Theme.Colors.Coins or Theme.Colors.DangerBright
			end
		end
	end

	local function pulseSuccess()
		if not Theme.AnimationsEnabled then
			return
		end
		local original = stroke.Transparency
		stroke.Transparency = 0.1
		TweenService:Create(stroke, Theme.TweenMed, { Transparency = original }):Play()
	end

	local function shakeBuy()
		if not Theme.AnimationsEnabled then
			return
		end
		local origin = primaryButton.Position
		for i = 1, 4 do
			local offset = if i % 2 == 0 then 0 else (if i == 1 then -4 else 4)
			primaryButton.Position = origin + UDim2.fromOffset(offset, 0)
			task.wait(0.04)
		end
		primaryButton.Position = origin
	end

	return {
		Card = card,
		Update = applyState,
		PulseSuccess = pulseSuccess,
		ShakeBuy = shakeBuy,
	}
end

return PickaxeCard
