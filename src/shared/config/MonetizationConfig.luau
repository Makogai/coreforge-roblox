--!strict
-- MonetizationConfig: ALL game passes, developer products, boosts and the
-- optional subscription. NO real IDs here yet.
--
-- ██ SETUP REQUIRED ██
-- 1. Create each Game Pass / Developer Product in Roblox Creator Dashboard.
-- 2. Paste the real numeric IDs over the 0 placeholders below.
-- 3. IDs of 0 are treated as "not configured" and the item is hidden in shop.
--
-- Rewards are granted ONLY by MonetizationService.ProcessReceipt (server).

export type BoostDef = {
	Id: string,
	DisplayName: string,
	Duration: number, -- seconds
	Effect: string, -- "Energy2x" | "Coins2x" | "LuckyHatch"
	Icon: string,
	Giftable: boolean,
}

export type GamePassDef = {
	Id: string,
	DisplayName: string,
	Description: string,
	PassId: number, -- ██ PLACEHOLDER: real GamePass id ██
	Icon: string,
	FCPrice: number?, -- Forge Coin price (buy with Robux OR FC). nil = FC not offered.
}

export type ProductDef = {
	Id: string,
	DisplayName: string,
	Description: string,
	ProductId: number, -- ██ PLACEHOLDER: real DeveloperProduct id ██
	Icon: string,
	Giftable: boolean, -- can be bought as a gift for another player
	-- Grant: interpreted by MonetizationService.Grants[Id]
	Grant: { Currency: string?, Amount: number?, BoostId: string?, Special: string? },
}

local Boosts: { [string]: BoostDef } = {
	Boost2xEnergy = { Id = "Boost2xEnergy", DisplayName = "2x Energy (15m)", Duration = 900, Effect = "Energy2x", Icon = "rbxassetid://0", Giftable = true },
	Boost2xCoins = { Id = "Boost2xCoins", DisplayName = "2x Coins (15m)", Duration = 900, Effect = "Coins2x", Icon = "rbxassetid://0", Giftable = true },
	BoostLuckyHatch = { Id = "BoostLuckyHatch", DisplayName = "Lucky Hatch (15m)", Duration = 900, Effect = "LuckyHatch", Icon = "rbxassetid://0", Giftable = true },
}

local GamePasses: { [string]: GamePassDef } = {
	VIP = {
		Id = "VIP", DisplayName = "VIP",
		Description = "+20% Coins, VIP chat tag, daily VIP chest, exclusive aura.",
		PassId = 0, Icon = "rbxassetid://0", -- ██ INSERT GAMEPASS ID ██
	},
	AutoSell = {
		Id = "AutoSell", DisplayName = "Auto Sell",
		Description = "Automatically refines Energy when your backpack is full.",
		PassId = 0, Icon = "rbxassetid://0", -- ██ INSERT GAMEPASS ID ██
	},
	DoubleEnergy = {
		Id = "DoubleEnergy", DisplayName = "2x Energy",
		Description = "Permanently double all Energy you mine.",
		PassId = 0, Icon = "rbxassetid://0", -- ██ INSERT GAMEPASS ID ██
	},
	DoubleCoins = {
		Id = "DoubleCoins", DisplayName = "2x Coins",
		Description = "Permanently double Coins from refining.",
		PassId = 0, Icon = "rbxassetid://0", -- ██ INSERT GAMEPASS ID ██
	},
	ExtraCompanionSlots = {
		Id = "ExtraCompanionSlots", DisplayName = "+3 Companion Slots",
		Description = "Equip three extra companions.",
		PassId = 0, Icon = "rbxassetid://0", -- ██ INSERT GAMEPASS ID ██
	},
	FastHatch = {
		Id = "FastHatch", DisplayName = "Fast Hatch",
		Description = "Egg hatch animations play much faster.",
		PassId = 0, Icon = "rbxassetid://0", -- ██ INSERT GAMEPASS ID ██
	},
	TripleHatch = {
		Id = "TripleHatch", DisplayName = "Triple Hatch",
		Description = "Hatch 3 eggs at once.",
		PassId = 0, Icon = "rbxassetid://0", -- ██ INSERT GAMEPASS ID ██
	},
}

-- Forge Coin price per pass (buy with Robux OR FC). Tune freely; matches the
-- shop mockup. Set to nil to hide the FC option for a pass.
local PassFCPrices: { [string]: number } = {
	VIP = 799,
	AutoSell = 499,
	DoubleEnergy = 299,
	DoubleCoins = 299,
	ExtraCompanionSlots = 399,
	FastHatch = 349,
	TripleHatch = 449,
}
for key, def in GamePasses do
	def.FCPrice = PassFCPrices[key]
end

local Products: { [string]: ProductDef } = {
	-- Coin packs -------------------------------------------------------------
	Coins_Small = { Id = "Coins_Small", DisplayName = "5,000 Coins", Description = "A pouch of forged coins.", ProductId = 0, Icon = "rbxassetid://0", Giftable = false, Grant = { Currency = "Coins", Amount = 5_000 } },
	Coins_Medium = { Id = "Coins_Medium", DisplayName = "50,000 Coins", Description = "A chest of forged coins.", ProductId = 0, Icon = "rbxassetid://0", Giftable = false, Grant = { Currency = "Coins", Amount = 50_000 } },
	Coins_Large = { Id = "Coins_Large", DisplayName = "500,000 Coins", Description = "A vault of forged coins.", ProductId = 0, Icon = "rbxassetid://0", Giftable = false, Grant = { Currency = "Coins", Amount = 500_000 } },

	-- Forge Coin (FC) packs --------------------------------------------------
	Gems_Small = { Id = "Gems_Small", DisplayName = "100 FC", Description = "A handful of Forge Coins.", ProductId = 0, Icon = "rbxassetid://0", Giftable = true, Grant = { Currency = "Gems", Amount = 100 } },
	Gems_Medium = { Id = "Gems_Medium", DisplayName = "550 FC", Description = "A bag of Forge Coins (10% bonus).", ProductId = 0, Icon = "rbxassetid://0", Giftable = true, Grant = { Currency = "Gems", Amount = 550 } },
	Gems_Large = { Id = "Gems_Large", DisplayName = "1,200 FC", Description = "A crate of Forge Coins (20% bonus).", ProductId = 0, Icon = "rbxassetid://0", Giftable = true, Grant = { Currency = "Gems", Amount = 1_200 } },

	-- Boosts -----------------------------------------------------------------
	Product_Boost2xEnergy = { Id = "Product_Boost2xEnergy", DisplayName = "2x Energy Boost", Description = "15 minutes of double Energy.", ProductId = 0, Icon = "rbxassetid://0", Giftable = true, Grant = { BoostId = "Boost2xEnergy" } },
	Product_Boost2xCoins = { Id = "Product_Boost2xCoins", DisplayName = "2x Coins Boost", Description = "15 minutes of double Coins.", ProductId = 0, Icon = "rbxassetid://0", Giftable = true, Grant = { BoostId = "Boost2xCoins" } },
	Product_BoostLucky = { Id = "Product_BoostLucky", DisplayName = "Lucky Hatch Boost", Description = "15 minutes of boosted rare odds.", ProductId = 0, Icon = "rbxassetid://0", Giftable = true, Grant = { BoostId = "BoostLuckyHatch" } },

	-- Convenience ------------------------------------------------------------
	BackpackFill = { Id = "BackpackFill", DisplayName = "Instant Backpack Fill", Description = "Instantly fill your backpack with Energy.", ProductId = 0, Icon = "rbxassetid://0", Giftable = false, Grant = { Special = "BackpackFill" } },

	-- Event ------------------------------------------------------------------
	EventTokens_Pack = { Id = "EventTokens_Pack", DisplayName = "100 Event Tokens", Description = "Limited-time event currency.", ProductId = 0, Icon = "rbxassetid://0", Giftable = true, Grant = { Currency = "EventTokens", Amount = 100 } },

	-- Gifting ----------------------------------------------------------------
	GiftBoostPack = { Id = "GiftBoostPack", DisplayName = "Gift: Boost Bundle", Description = "Gift a friend one of each 15-minute boost!", ProductId = 0, Icon = "rbxassetid://0", Giftable = true, Grant = { Special = "BoostBundle" } },
}

-- Optional subscription. Fully inert while GameConfig.Flags.SubscriptionsEnabled = false.
local Subscription = {
	Id = "CoreClub",
	DisplayName = "Core Club",
	SubscriptionId = "", -- ██ PLACEHOLDER: real Subscription id string ██
	DailyGems = 25,
	AllGainsBonus = 0.10, -- +10% (also in BalanceConfig.CoreClubAllGainsBonus)
	ExtraDailyQuests = 1,
	MonthlyCosmetic = "CoreClubAura", -- AssetConfig key, rotates monthly by hand
}

-- VIP daily chest contents (claimed once per day by VIP pass holders):
local VIPDailyChest = { Coins = 2_500, Gems = 10 }

return {
	Boosts = Boosts,
	GamePasses = GamePasses,
	Products = Products,
	Subscription = Subscription,
	VIPDailyChest = VIPDailyChest,
}
