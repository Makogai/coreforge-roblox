--!strict
-- UIAssets: centralized UI art registry (icons, frames, button presets).
-- Paste rbxassetid://... from ASSET_PROMPTS.md — missing assets fall back gracefully.

export type IconSpec = { Id: string }

local function icon(): IconSpec
	return { Id = "rbxassetid://0" }
end

local Icons = {
	Coins = { Id = "rbxassetid://115251271547523" },
	Gems = { Id = "rbxassetid://120331255036449" },
	CoreShards = { Id = "rbxassetid://99953166090284" },
	Zone = icon(),
	Energy = icon(),
	Plus = icon(),

	Upgrades = { Id = "rbxassetid://115810634761141" },
	Shop = icon(),
	Companions = icon(),
	Pets = icon(), -- alias: paste same id as Companions or unique
	Quests = icon(),
	Daily = icon(),
	Zones = icon(),
	Islands = icon(), -- alias: paste same id as Zones or unique
	Trade = icon(),
	Gifts = icon(),
	Ranks = icon(),
	Leaderboards = icon(),
	Mail = icon(),
	News = icon(),
	Settings = icon(),
	Close = icon(),
	Sell = icon(),
	AutoMine = icon(),
	RedeemTicket = icon(),
	ToggleOn = icon(),
	ToggleOff = icon(),

	Audio = icon(),
	Display = icon(),
	Gameplay = icon(),
	Privacy = icon(),
	Gamepass = icon(),
	Product = icon(),
	Robux = icon(),
	TrophyGold = icon(),
	TrophySilver = icon(),
	TrophyBronze = icon(),

	Energy2x = icon(),
	Coins2x = icon(),
	LuckyHatch = icon(),

	VIPBadge = icon(),
	RankBadge = icon(),
	AvatarFrame = icon(),
}

local Frames = {
	StatCapsule = icon(),
	StatCapsuleGold = icon(),
	StatCapsulePurple = icon(),
	StatCapsuleCyan = icon(),
	UtilityButton = icon(),
	UtilityButtonHover = icon(),
	SideMenuNormal = icon(),
	SideMenuHover = icon(),
	SideMenuSelected = icon(),
	ProfileCard = icon(),
	BottomBar = icon(),
	QuestTracker = icon(),
	ProgressBar = icon(),
	ProgressFill = icon(),
	ToggleTrackOn = icon(),
	ToggleTrackOff = icon(),
	ToggleKnob = icon(),
	Badge = icon(),
	ActionButtonGold = icon(),
	ActionButtonGoldHover = icon(),
	ActionButtonCyan = icon(),
	EventBanner = icon(),
	ModalBackground = icon(),
	ModalHeader = icon(),
	ListRow = icon(),
	ProductCard = icon(),
	CodeRedeemCard = icon(),
	SectionHeader = icon(),
}

local SideButton = {
	IconPlate = icon(),
	IconPlateHover = icon(),
	IconPlateSelected = icon(),
	TextPlate = icon(),
	TextPlateHover = icon(),
	TextPlateSelected = icon(),
	Badge = icon(),
	BadgeImportant = icon(),
	Glow = icon(),
}

local UIAssets = {
	Icons = Icons,
	Frames = Frames,
	SideButton = SideButton,

	Utility = {
		Leaderboards = Icons.Leaderboards,
		Mail = Icons.Mail,
		News = Icons.News,
		Settings = Icons.Settings,
	},
	Stats = {
		Coins = Icons.Coins,
		Gems = Icons.Gems,
		Zone = Icons.Zone,
		CoreShards = Icons.CoreShards,
		Ascensions = Icons.RankBadge,
	},
	Nav = {
		Upgrades = Icons.Upgrades,
		Shop = Icons.Shop,
		Companions = Icons.Companions,
		Pets = Icons.Pets,
		Quests = Icons.Quests,
		Daily = Icons.Daily,
		Zones = Icons.Zones,
		Islands = Icons.Islands,
		Trade = Icons.Trade,
		Gifts = Icons.Gifts,
		Ranks = Icons.Ranks,
	},
	Profile = {
		AvatarFrame = Icons.AvatarFrame,
		VIPBadge = Icons.VIPBadge,
		RankBadge = Icons.RankBadge,
	},
	BoostIcons = {
		Energy2x = Icons.Energy2x,
		Coins2x = Icons.Coins2x,
		LuckyHatch = Icons.LuckyHatch,
	},
	Gameplay = {
		Energy = Icons.Energy,
		SellAll = Icons.Sell,
		AutoMineOn = Icons.AutoMine,
		AutoMineOff = Icons.AutoMine,
	},
	Misc = {
		EventBanner = Frames.EventBanner,
		Close = Icons.Close,
		Crown = Icons.VIPBadge,
		Star = Icons.RankBadge,
	},
	Upgrades = {
		HeaderIcon = Icons.Upgrades,
		MiningPowerIcon = icon(),
		BackpackIcon = icon(),
		MiningSpeedIcon = icon(),
		SellMultiplierIcon = icon(),
		LuckIcon = icon(),
		CoreOverdriveIcon = icon(),
		CloseIcon = Icons.Close,
		CardBackground = icon(),
		ButtonBackground = icon(),
	},
	Settings = {
		Audio = Icons.Audio,
		Display = Icons.Display,
		Gameplay = Icons.Gameplay,
		Privacy = Icons.Privacy,
	},
}

return UIAssets
