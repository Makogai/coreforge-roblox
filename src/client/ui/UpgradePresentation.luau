--!strict
-- Client-side visual mapping for upgrade cards (accent, emoji, icon keys).
-- Gameplay numbers still come from UpgradeConfig + player data.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local UpgradeConfig = require(Shared.config.UpgradeConfig)

local Theme = require(script.Parent.Theme)
local UIAssets = require(script.Parent.UIAssets)

export type UpgradeVisual = {
	Accent: Color3,
	Emoji: string,
	IconKey: string,
	RequiredAscension: number?,
}

local VISUALS: { [string]: UpgradeVisual } = {
	MiningPower = {
		Accent = Theme.Colors.Accent,
		Emoji = "⛏️",
		IconKey = "MiningPowerIcon",
	},
	BackpackCapacity = {
		Accent = Theme.Colors.Gold,
		Emoji = "🎒",
		IconKey = "BackpackIcon",
	},
	SellMultiplier = {
		Accent = Theme.Colors.Purple,
		Emoji = "💎",
		IconKey = "SellMultiplierIcon",
	},
	WalkSpeed = {
		Accent = Theme.Colors.Accent,
		Emoji = "⚡",
		IconKey = "MiningSpeedIcon",
	},
	ForgeSpeed = {
		Accent = Theme.Colors.Accent,
		Emoji = "🔥",
		IconKey = "MiningSpeedIcon",
	},
	AutoForge = {
		Accent = Theme.Colors.Gold,
		Emoji = "⚙️",
		IconKey = "BackpackIcon",
	},
	CompanionSlots = {
		Accent = Theme.Colors.Blue,
		Emoji = "🐾",
		IconKey = "LuckIcon",
	},
	ShardMiningMult = {
		Accent = Theme.Colors.Accent,
		Emoji = "✦",
		IconKey = "CoreOverdriveIcon",
	},
	ShardCoinMult = {
		Accent = Theme.Colors.Gold,
		Emoji = "✦",
		IconKey = "CoreOverdriveIcon",
	},
	ShardLuck = {
		Accent = Theme.Colors.Blue,
		Emoji = "🍀",
		IconKey = "LuckIcon",
	},
	ShardBackpack = {
		Accent = Theme.Colors.Purple,
		Emoji = "✦",
		IconKey = "BackpackIcon",
	},
	ShardForgeSpeed = {
		Accent = Theme.Colors.Accent,
		Emoji = "✦",
		IconKey = "MiningSpeedIcon",
	},
}

local DEFAULT: UpgradeVisual = {
	Accent = Theme.Colors.Accent,
	Emoji = "⬆",
	IconKey = "MiningPowerIcon",
}

local UpgradePresentation = {}

function UpgradePresentation.Get(defId: string): UpgradeVisual
	return VISUALS[defId] or DEFAULT
end

function UpgradePresentation.GetIconId(visual: UpgradeVisual): string?
	local spec = (UIAssets.Upgrades :: any)[visual.IconKey]
	if spec and spec.Id and spec.Id ~= "rbxassetid://0" and spec.Id ~= "" then
		return spec.Id
	end
	return nil
end

function UpgradePresentation.CurrencyAccent(currency: string): Color3
	if currency == "Coins" then
		return Theme.Colors.Coins
	elseif currency == "Gems" then
		return Theme.Colors.Gems
	elseif currency == "CoreShards" then
		return Theme.Colors.CoreShards
	end
	return Theme.Colors.Accent
end

function UpgradePresentation.CurrencyLabel(currency: string): string
	if currency == "CoreShards" then
		return "Shards"
	elseif currency == "Gems" then
		return "FC" -- Forge Coin (internal id stays "Gems")
	end
	return currency
end

function UpgradePresentation.IsLocked(defId: string, ascensionCount: number): boolean
	local visual = UpgradePresentation.Get(defId)
	if visual.RequiredAscension and ascensionCount < visual.RequiredAscension then
		return true
	end
	return false
end

function UpgradePresentation.LockReason(defId: string): string?
	local visual = UpgradePresentation.Get(defId)
	if visual.RequiredAscension then
		return `Unlocks at Ascension {visual.RequiredAscension}`
	end
	return nil
end

function UpgradePresentation.Sorted(): { any }
	local list = {}
	for _, def in UpgradeConfig do
		table.insert(list, def)
	end
	table.sort(list, function(a, b)
		return a.Order < b.Order
	end)
	return list
end

return UpgradePresentation
