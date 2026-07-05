--!strict
-- MonetizationService: game passes, developer products, optional subscription.
--   * NO hardcoded IDs -- everything resolves through MonetizationConfig.
--   * ProcessReceipt is IDEMPOTENT: a receipt id ledger inside the profile
--     prevents double-grants across retries/rejoins.
--   * Products with id 0 are "not configured" -- purchase prompts are refused
--     and shop UI hides them.
--   * Gift purchases: client pre-registers a recipient before prompting;
--     the receipt routes the grant to GiftService instead of the buyer.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.config.GameConfig)
local MonetizationConfig = require(Shared.config.MonetizationConfig)
local BoostUtil = require(Shared.modules.BoostUtil)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)

local MonetizationService = {}

local Services: any
local limiter = RateLimiter.new()
local purchaseGrantedRemote: RemoteEvent
local passesUpdatedRemote: RemoteEvent

-- Session caches ------------------------------------------------------------
local passCache: { [number]: { [string]: boolean } } = {} -- userId -> passKey -> owned
local pendingGiftRecipient: { [number]: { UserId: number, ProductKey: string, SetAt: number } } = {}

-- productId -> productKey reverse lookup (built at Init)
local productIdToKey: { [number]: string } = {}

-- ---------------------------------------------------------------------------
-- Game passes
-- ---------------------------------------------------------------------------
local function checkPass(userId: number, passId: number): boolean
	if passId == 0 then
		return false
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(userId, passId)
	end)
	return ok and owns == true
end

local function refreshPasses(player: Player)
	local owned = {}
	local profile = Services.PlayerDataService:Get(player)
	local fcPasses = (profile and profile.FCPasses) or {}
	for key, def in MonetizationConfig.GamePasses do
		-- owned if the real Roblox gamepass is held OR it was bought with FC
		owned[key] = checkPass(player.UserId, def.PassId) or fcPasses[key] == true
	end
	passCache[player.UserId] = owned
	passesUpdatedRemote:FireClient(player, owned)
end

-- Buy a pass with Forge Coins (FC). Grants an equivalent profile flag that
-- GetOwnedPasses honors -- Robux gamepass OR FC both unlock the pass.
local function buyPassWithFC(player: Player, passKey: any)
	if type(passKey) ~= "string" or not limiter:Allow(player.UserId, "Generic") then
		return
	end
	local def = MonetizationConfig.GamePasses[passKey]
	if not def or not def.FCPrice then
		Services.NotifyService:Notify(player, "error", "That pass can't be bought with FC.")
		return
	end
	if MonetizationService:GetOwnedPasses(player)[passKey] then
		Services.NotifyService:Notify(player, "info", "You already own that pass.")
		return
	end
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end
	local price = def.FCPrice
	if (profile.Gems or 0) < price then
		Services.NotifyService:Notify(player, "error", `Not enough FC (need {price}).`)
		return
	end
	Services.PlayerDataService:Update(player, function(p)
		p.Gems = math.max(0, (p.Gems or 0) - price)
		p.FCPasses = p.FCPasses or {}
		p.FCPasses[passKey] = true
	end, { "Gems", "FCPasses" })
	refreshPasses(player)
	Services.NotifyService:Notify(player, "reward", `Unlocked {def.DisplayName} with FC!`)
end

-- Admin/debug grant: give a pass flag directly (caller must be validated).
function MonetizationService:GrantPassFlag(player: Player, passKey: string): boolean
	if not MonetizationConfig.GamePasses[passKey] then
		return false
	end
	Services.PlayerDataService:Update(player, function(p)
		p.FCPasses = p.FCPasses or {}
		p.FCPasses[passKey] = true
	end, { "FCPasses" })
	refreshPasses(player)
	return true
end

function MonetizationService:GetOwnedPasses(player: Player): { [string]: boolean }
	return passCache[player.UserId] or {}
end

function MonetizationService:HasCoreClub(player: Player): boolean
	if not GameConfig.Flags.SubscriptionsEnabled then
		return false
	end
	-- ██ SETUP REQUIRED: real subscription check ██
	-- Use MarketplaceService:GetUserSubscriptionStatusAsync(player, subscriptionId)
	-- once MonetizationConfig.Subscription.SubscriptionId is a real id.
	return false
end

-- ---------------------------------------------------------------------------
-- Product grants (server-side effects per product key)
-- ---------------------------------------------------------------------------
local function grantProduct(player: Player, productKey: string): boolean
	local def = MonetizationConfig.Products[productKey]
	if not def then
		return false
	end
	local grant = def.Grant

	if grant.Currency and grant.Amount then
		Services.PlayerDataService:AddCurrency(player, grant.Currency, grant.Amount)
	end
	if grant.BoostId then
		Services.BoostService:GrantBoost(player, grant.BoostId)
	end
	if grant.Special == "BackpackFill" then
		local ctx = Services.BoostService:GetContext(player)
		if ctx then
			local capacity = BoostUtil.BackpackCapacity(ctx)
			Services.PlayerDataService:Update(player, function(p)
				p.Energy = capacity
			end, { "Energy" })
		end
	elseif grant.Special == "BoostBundle" then
		for boostId in MonetizationConfig.Boosts do
			Services.BoostService:GrantBoost(player, boostId)
		end
	end

	purchaseGrantedRemote:FireClient(player, productKey)
	Services.NotifyService:Notify(player, "reward", `Purchase received: {def.DisplayName}!`)
	return true
end

-- ---------------------------------------------------------------------------
-- Receipt processing (IDEMPOTENT)
-- ---------------------------------------------------------------------------
local function processReceipt(receiptInfo): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- retry when they rejoin
	end
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local receiptId = tostring(receiptInfo.PurchaseId)

	-- Idempotency: already granted?
	if table.find(profile.ProcessedReceipts, receiptId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local productKey = productIdToKey[receiptInfo.ProductId]
	if not productKey then
		warn(`[MonetizationService] Receipt for unknown ProductId {receiptInfo.ProductId}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Gift routing: if the buyer registered a recipient for this product key,
	-- deliver to the recipient's gift inbox instead of granting to the buyer.
	local granted = false
	local pending = pendingGiftRecipient[player.UserId]
	local def = MonetizationConfig.Products[productKey]
	if pending and pending.ProductKey == productKey and def.Giftable and GameConfig.Flags.GiftingEnabled then
		pendingGiftRecipient[player.UserId] = nil
		granted = Services.GiftService:DeliverGift(player, pending.UserId, productKey)
		if not granted then
			-- recipient invalid -> fall back to self-grant so the buyer isn't robbed
			granted = grantProduct(player, productKey)
		end
	else
		granted = grantProduct(player, productKey)
	end

	if not granted then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Record receipt in the ring buffer, THEN grant decision.
	Services.PlayerDataService:Update(player, function(p)
		table.insert(p.ProcessedReceipts, receiptId)
		while #p.ProcessedReceipts > GameConfig.Data.MaxProcessedReceipts do
			table.remove(p.ProcessedReceipts, 1)
		end
	end)
	Services.PlayerDataService:ForceSave(player) -- persist the ledger before confirming

	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- ---------------------------------------------------------------------------
-- Client prompts (server initiates the Roblox purchase UI)
-- ---------------------------------------------------------------------------
local function promptGamePass(player: Player, passKey: any)
	if type(passKey) ~= "string" or not limiter:Allow(player.UserId, "Generic") then
		return
	end
	local def = MonetizationConfig.GamePasses[passKey]
	if not def or def.PassId == 0 then
		Services.NotifyService:Notify(player, "error", "This item isn't available yet!")
		return
	end
	MarketplaceService:PromptGamePassPurchase(player, def.PassId)
end

local function promptProduct(player: Player, productKey: any, giftRecipientUserId: any)
	if type(productKey) ~= "string" or not limiter:Allow(player.UserId, "Generic") then
		return
	end
	local def = MonetizationConfig.Products[productKey]
	if not def or def.ProductId == 0 then
		Services.NotifyService:Notify(player, "error", "This item isn't available yet!")
		return
	end

	if giftRecipientUserId ~= nil then
		if not GameConfig.Flags.GiftingEnabled or not def.Giftable then
			Services.NotifyService:Notify(player, "error", "This item can't be gifted!")
			return
		end
		if type(giftRecipientUserId) ~= "number" or giftRecipientUserId == player.UserId then
			return
		end
		pendingGiftRecipient[player.UserId] = {
			UserId = giftRecipientUserId,
			ProductKey = productKey,
			SetAt = os.time(),
		}
	else
		pendingGiftRecipient[player.UserId] = nil
	end

	MarketplaceService:PromptProductPurchase(player, def.ProductId)
end

function MonetizationService:Init(services)
	Services = services
	purchaseGrantedRemote = Remotes.GetEvent("Monetization", "PurchaseGranted")
	passesUpdatedRemote = Remotes.GetEvent("Monetization", "PassesUpdated")

	for key, def in MonetizationConfig.Products do
		if def.ProductId ~= 0 then
			productIdToKey[def.ProductId] = key
		end
	end
end

function MonetizationService:Start()
	MarketplaceService.ProcessReceipt = processReceipt

	Remotes.GetEvent("Monetization", "PromptGamePass").OnServerEvent:Connect(promptGamePass)
	Remotes.GetEvent("Monetization", "BuyPassWithFC").OnServerEvent:Connect(buyPassWithFC)
	Remotes.GetEvent("Monetization", "PromptProduct").OnServerEvent:Connect(promptProduct)

	Services.PlayerDataService.ProfileLoaded:Connect(function(player)
		task.spawn(refreshPasses, player)
	end)

	-- refresh pass cache after an in-game pass purchase
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, _passId, purchased)
		if purchased then
			task.spawn(refreshPasses, player)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		passCache[player.UserId] = nil
		pendingGiftRecipient[player.UserId] = nil
	end)

	-- stale gift intents expire after 5 minutes
	task.spawn(function()
		while true do
			task.wait(60)
			local now = os.time()
			for userId, pending in pendingGiftRecipient do
				if now - pending.SetAt > 300 then
					pendingGiftRecipient[userId] = nil
				end
			end
		end
	end)
end

return MonetizationService
