--!strict
-- Theme: ported 1:1 from the approved design (design.html — "CoreForge UI").
-- Language: deep-navy glassmorphism. Dark translucent cards (#101a2e) with
-- SUBTLE white hairline borders, soft colored glows, gradient accents.
-- Cyan #3ce7ff is the brand accent; gold = premium/coins, purple = gems/epic,
-- blue = info. Fredoka for headings/numbers, Gotham for body text.
--
-- CSS alpha hex (e.g. accent22, border rgba(255,255,255,0.09)) maps to
-- Color3 + Transparency pairs -- helpers below (Alpha, StrokeAlpha).

local Theme = {}

Theme.Colors = {
	-- surfaces -- CARTOON PASS: brighter, more saturated indigo instead of the
	-- old near-black "enterprise" navy, so panels read colorful/friendly while
	-- keeping enough depth for light text. (Backdrop stays dark = modal dim.)
	-- CANDY-BLUE PASS: the COLOR lives in the content (accent cards, buttons,
	-- header banner), NOT the body. The modal body is a DEEP navy so vibrant
	-- cards pop against it -- making the body itself bright read as "all blue".
	Navy = Color3.fromRGB(14, 18, 38),
	Backdrop = Color3.fromRGB(6, 8, 22), -- panel overlay dim (kept dark)
	Background = Color3.fromRGB(14, 24, 52), -- progress troughs / wells (dark for contrast)
	Panel = Color3.fromRGB(36, 74, 146), -- header banner / brighter blue base
	Panel2 = Color3.fromRGB(22, 46, 96), -- MODAL BODY: deep navy (cards pop on it)
	PanelDeep = Color3.fromRGB(15, 32, 70), -- darkest navy: gradient bottoms + card-tint target
	Well = Color3.fromRGB(18, 36, 78), -- inset areas
	Raised = Color3.fromRGB(52, 90, 158), -- neutral buttons/tracks

	-- text (muted tiers brightened so they read on the vibrant blue surfaces)
	TextPrimary = Color3.fromRGB(236, 242, 252),
	TextBright = Color3.fromRGB(245, 248, 254), -- headings
	TextSoft = Color3.fromRGB(203, 217, 242), -- brighter periwinkle
	TextMuted = Color3.fromRGB(170, 190, 224), -- reads on royal blue
	TextFaint = Color3.fromRGB(132, 154, 196),
	TextOnAccent = Color3.fromRGB(4, 32, 43), -- #04202b dark text on cyan
	TextOnGold = Color3.fromRGB(58, 36, 0), -- #3a2400 dark text on gold

	-- accents
	Accent = Color3.fromRGB(60, 231, 255), -- #3ce7ff cyan
	AccentDeep = Color3.fromRGB(43, 169, 201), -- #2ba9c9 cyan gradient bottom
	Blue = Color3.fromRGB(77, 141, 255), -- #4d8dff
	Gold = Color3.fromRGB(255, 194, 71), -- #ffc247
	GoldBright = Color3.fromRGB(255, 214, 107), -- #ffd66b gold gradient top
	GoldDeep = Color3.fromRGB(245, 166, 35), -- #f5a623 gold gradient bottom
	Purple = Color3.fromRGB(176, 131, 255), -- #b083ff
	Danger = Color3.fromRGB(224, 52, 74), -- #e0344a
	DangerBright = Color3.fromRGB(255, 107, 107), -- #ff6b6b badge gradient top
	Success = Color3.fromRGB(70, 220, 140),
	Slate = Color3.fromRGB(139, 152, 184), -- #8b98b8 muted icon color

	-- currencies (mapped onto design accents)
	Energy = Color3.fromRGB(60, 231, 255), -- energy uses accent cyan per design
	Coins = Color3.fromRGB(255, 194, 71),
	Gems = Color3.fromRGB(176, 131, 255),
	CoreShards = Color3.fromRGB(60, 231, 255),
	EventTokens = Color3.fromRGB(255, 110, 175),
	Warning = Color3.fromRGB(255, 194, 71),
	VIPGold = Color3.fromRGB(255, 205, 60),
	Locked = Color3.fromRGB(90, 98, 118),

	-- CARTOON: the signature thick "sticker" outline color (near-black navy)
	-- and the bright button greens/reds used in the mockups.
	Outline = Color3.fromRGB(9, 12, 26),
	BuyGreen = Color3.fromRGB(96, 214, 78),
	BuyGreenDeep = Color3.fromRGB(58, 168, 46),
	CloseRed = Color3.fromRGB(232, 66, 66),
	CloseRedDeep = Color3.fromRGB(178, 38, 38),
}
-- legacy aliases (older controllers reference these names)
Theme.Colors.TextSecondary = Theme.Colors.TextSoft
Theme.Colors.PanelLight = Theme.Colors.Raised

-- design rarity palette (used for companion cards / hatch odds)
Theme.RarityColors = {
	Common = Theme.Colors.Slate,
	Uncommon = Color3.fromRGB(70, 220, 140),
	Rare = Theme.Colors.Blue,
	Epic = Theme.Colors.Purple,
	Legendary = Theme.Colors.Gold,
	Mythic = Theme.Colors.Accent,
	Secret = Color3.fromRGB(255, 110, 175),
}

-- Pet grade colors (E worst -> S best; used on cards, billboards, reveals)
Theme.GradeColors = {
	E = Color3.fromRGB(139, 152, 184), -- slate
	D = Color3.fromRGB(170, 180, 200),
	C = Color3.fromRGB(70, 220, 140), -- green
	B = Color3.fromRGB(77, 141, 255), -- blue
	A = Color3.fromRGB(176, 131, 255), -- purple
	S = Color3.fromRGB(255, 214, 107), -- bright gold
}

-- Feature accents per panel (from design navDefs / panelMeta)
Theme.FeatureColors = {
	Upgrades = Theme.Colors.Accent,
	Shop = Theme.Colors.Gold,
	Companions = Theme.Colors.Purple,
	Quests = Theme.Colors.Accent,
	Daily = Theme.Colors.Gold,
	Zones = Theme.Colors.Blue,
	Trade = Theme.Colors.Blue,
	Gifts = Theme.Colors.Purple,
	Ranks = Theme.Colors.Gold,
	Leaderboards = Theme.Colors.Gold,
	Mail = Theme.Colors.Blue,
	News = Theme.Colors.Purple,
	Settings = Theme.Colors.Slate,
}

Theme.Font = Enum.Font.FredokaOne
Theme.FontBody = Enum.Font.GothamMedium
Theme.FontBold = Enum.Font.GothamBold
Theme.TextSizes = { Title = 21, Body = 14, Small = 12, Tiny = 10, Huge = 30 }

-- CARTOON PASS: rounder everything (chunkier, friendlier, less "corporate")
Theme.CornerRadius = UDim.new(0, 20)
Theme.CornerRadiusPanel = UDim.new(0, 30)
Theme.CornerRadiusSmall = UDim.new(0, 14)
Theme.CornerRadiusPill = UDim.new(1, 0)

-- Modal window chrome (shared by all panels)
Theme.Modal = {
	Padding = 28,
	HeaderHeight = 80,
	GlowStrokeTransparency = 0.78,
	OuterStrokeTransparency = 0.88,
	MinWidth = 340,
	MinHeight = 280,
	MaxWidth = 900,
	MaxHeight = 720,
	DefaultWidthScale = 0.55,
	DefaultHeightScale = 0.72,
}

-- Upgrades page layout tokens
Theme.UpgradeLayout = {
	PanelWidth = 820,
	PanelHeight = 580,
	CardHeight = 140,
	CardRadius = 16,
	CardPadding = 16,
	CardGap = 16,
	MinCardWidth = 340,
	IconSize = 48,
	IconRadius = 14,
	ProgressGap = 6, -- space below icon/title row
	FooterGap = 8, -- space between progress bar and cost/buy row
	TitleSize = 15,
	DescSize = 11,
	BadgeTextSize = 10,
	CostSize = 13,
	ButtonHeight = 34,
	ButtonWidth = 88,
	ButtonTextSize = 12,
	ProgressHeight = 8,
	ColumnsDesktop = 2,
	ColumnsMobile = 1,
	MobileBreakpoint = 520,
	GridInset = 6, -- inset so card UIStroke borders aren't clipped
}

-- Main HUD layout + sizing
Theme.HUD = {
	TopBarHeight = 54,
	StatHeight = 46,
	StatRadius = 22,
	UtilitySize = 42,
	NavCellWidth = 94,
	NavCellHeight = 54,
	NavColumns = 2,
	NavGap = 8,
	NavDockWidth = 204,
	ProfileWidth = 258,
	ProfileHeight = 88,
	QuestStackTopOffset = 128,
	RightStackWidth = 236,
	RightStackMargin = 14,
	BottomBarWidth = 620,
	BottomBarHeight = 76,
	BottomMargin = 14,
}

-- Simulator incremental UI tokens (glossy pills, stagger nav, modals)
Theme.Simulator = {
	StatPillHeight = 40,
	StatPillRadius = 20,
	StatIconSize = 30,
	StatValueSize = 16,
	StatLabelSize = 11,
	PlusSize = 22,
	UtilityIconSize = 44,
	UtilityTopOffset = 12,
	NavCellWidth = 176,
	NavCellHeight = 56,
	NavIconZoneWidth = 56, -- square: same as NavCellHeight
	NavTextHeight = 40, -- ~70% of icon square, bottom-aligned strip
	NavIconSize = 48,
	NavStaggerOffset = 28,
	NavGap = 8,
	NavDockWidth = 368,
	ModalSectionGap = 14,
	ModalRowHeight = 52,
	ModalHeaderBannerHeight = 88,
	NineSliceCenter = Rect.new(80, 20, 176, 44),
	GlowStroke = 0.55,
}

Theme.TweenFast = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
Theme.TweenMed = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
Theme.TweenPop = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- Settings-driven flags (SettingsController mutates; every component reads)
Theme.AnimationsEnabled = true
Theme.LowGraphics = false

-- Emoji glyphs shown inside icon chips until real image ids exist in UIAssets.
Theme.EmojiIcons = {
	Upgrades = "⛏️", Shop = "🛒", Companions = "🐾", Quests = "📜",
	Daily = "📅", Zones = "🏝️", Trade = "🔄", Gifts = "🎁", Ranks = "🎖️",
	Leaderboards = "🏆", Mail = "✉️", News = "📣", Settings = "⚙️",
	Coins = "🪙", Gems = "💎", Zone = "🗺️", Ascensions = "✨",
	Energy = "⚡", SellAll = "💰", VIP = "👑", Event = "🔥",
}

-- Panel subtitles (design panelMeta)
Theme.PanelSubtitles = {
	Upgrades = "Boost your mining power",
	Shop = "Gamepasses, boosts & bundles",
	Companions = "Manage & hatch your companions",
	Quests = "Complete tasks for rewards",
	Daily = "Log in every day for bonuses",
	Zones = "Explore new mining grounds",
	Trade = "Trade safely with other players",
	Gifts = "Sent & received gifts",
	Ranks = "Climb the tier ladder",
	Leaderboards = "See how you stack up",
	Mail = "Messages & attachments",
	News = "Updates & events",
	Settings = "Audio, display & gameplay",
}

function Theme.Darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

function Theme.Lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

-- UIGradient.Color is MULTIPLIED with BackgroundColor3 in Roblox — never put
-- theme surface colors in the gradient itself or you get near-black panels.
-- Use white → slightly-dim white for a subtle top-to-bottom depth pass.
local function multiplierGradient(intensity: number): ColorSequence
	local shade = math.clamp(intensity, 0, 0.45)
	local bottom = math.clamp(1 - shade, 0.55, 1)
	return ColorSequence.new(Color3.new(1, 1, 1), Color3.new(bottom, bottom, bottom))
end

-- Soft vertical gradient on glassy surfaces (multiplier over existing bg color).
function Theme.ApplyGradient(instance: Instance, intensity: number?): UIGradient?
	if Theme.LowGraphics then
		return nil
	end
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = multiplierGradient(math.abs(intensity or 0.14))
	gradient.Parent = instance
	return gradient
end

-- Panel modal background: bg = Panel2, gradient darkens bottom toward PanelDeep.
function Theme.ApplyPanelGradient(instance: Instance): UIGradient?
	if Theme.LowGraphics then
		return nil
	end
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = multiplierGradient(0.28)
	gradient.Parent = instance
	return gradient
end

return Theme
