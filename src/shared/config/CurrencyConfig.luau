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
	-- FC = Forge Coin: the premium, Robux-buyable currency. The internal id stays
	-- "Gems" (so no data migration + all reward tables keep working); only the
	-- player-facing name/short/icon change to Forge Coin / FC.
	Gems = {
		Id = "Gems",
		DisplayName = "Forge Coin",
		ShortName = "FC",
		Color = Color3.fromRGB(120, 160, 255),
		Icon = "rbxassetid://0", -- PLACEHOLDER: Forge Coin icon
		Tradable = false,
		Giftable = true, -- via FC-pack gift dev products only
		Description = "Forge Coins (FC) — the premium currency. Buy game passes, special eggs and boosts with Robux or FC.",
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
