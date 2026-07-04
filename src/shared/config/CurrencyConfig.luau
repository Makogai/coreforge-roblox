--!strict
-- CurrencyConfig: definitions for every currency in the game.
-- Icon ids are placeholders -- replace via AssetConfig-style swap when real art exists.

export type CurrencyDef = {
	Id: string,
	DisplayName: string,
	ShortName: string,
	Color: Color3,
	Icon: string, -- rbxassetid:// placeholder
	Tradable: boolean, -- hard rule enforced by TradeService
	Giftable: boolean, -- only via whitelisted gift SKUs (GiftService)
	Description: string,
}

local CurrencyConfig: { [string]: CurrencyDef } = {
	Energy = {
		Id = "Energy",
		DisplayName = "Energy",
		ShortName = "EN",
		Color = Color3.fromRGB(90, 220, 130),
		Icon = "rbxassetid://0", -- PLACEHOLDER: energy bolt icon
		Tradable = false,
		Giftable = false,
		Description = "Raw energy mined from core nodes. Refine it at a Forge!",
	},
	Coins = {
		Id = "Coins",
		DisplayName = "Coins",
		ShortName = "C",
		Color = Color3.fromRGB(255, 200, 60),
		Icon = "rbxassetid://0", -- PLACEHOLDER: coin icon
		Tradable = false,
		Giftable = false,
		Description = "Forged currency. Buy upgrades and unlock islands.",
	},
	Gems = {
		Id = "Gems",
		DisplayName = "Gems",
		ShortName = "G",
		Color = Color3.fromRGB(120, 160, 255),
		Icon = "rbxassetid://0", -- PLACEHOLDER: gem icon
		Tradable = false,
		Giftable = true, -- via gem-pack gift dev products only
		Description = "Premium currency for special eggs, boosts and cosmetics.",
	},
	CoreShards = {
		Id = "CoreShards",
		DisplayName = "Core Shards",
		ShortName = "CS",
		Color = Color3.fromRGB(200, 100, 255),
		Icon = "rbxassetid://0", -- PLACEHOLDER: shard icon
		Tradable = false,
		Giftable = false,
		Description = "Earned through Ascension. Buy permanent upgrades.",
	},
	EventTokens = {
		Id = "EventTokens",
		DisplayName = "Event Tokens",
		ShortName = "ET",
		Color = Color3.fromRGB(255, 120, 180),
		Icon = "rbxassetid://0", -- PLACEHOLDER: token icon
		Tradable = false,
		Giftable = true, -- via event token pack gift products only
		Description = "Limited-time event currency. Spend it before the event ends!",
	},
}

return CurrencyConfig
