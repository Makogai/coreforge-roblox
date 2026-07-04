--!strict
-- GiftService: safe gifting of WHITELISTED dev-product SKUs (boosts, gem packs,
-- event tokens, cosmetic crates). Never core progression items.
--
-- Delivery design: gifts are appended to a dedicated "GiftInbox" DataStore
-- keyed by RECIPIENT userId (via UpdateAsync -- safe without session locks,
-- because this store is never session-locked and append-only/claim-once).
-- Recipients poll their inbox on join + on an interval; claiming moves the
-- grant through MonetizationService's grant logic.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.config.GameConfig)
local MonetizationConfig = require(Shared.config.MonetizationConfig)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)

local GiftService = {}

local Services: any
local limiter = RateLimiter.new()
local inboxUpdatedRemote: RemoteEvent
local giftStore: DataStore?
local storeAvailable = false

local MAX_INBOX_SIZE = 50

local function inboxKey(userId: number): string
	return "inbox_" .. tostring(userId)
end

-- ---------------------------------------------------------------------------
-- Delivery (called by MonetizationService inside receipt processing)
-- Returns true when the gift was persisted for the recipient.
-- ---------------------------------------------------------------------------
function GiftService:DeliverGift(sender: Player, recipientUserId: number, productKey: string): boolean
	local def = MonetizationConfig.Products[productKey]
	if not def or not def.Giftable then
		return false -- whitelist check: only Giftable products, ever
	end
	if not storeAvailable then
		return false
	end

	local gift = {
		GiftId = HttpService:GenerateGUID(false),
		FromUserId = sender.UserId,
		FromName = sender.Name,
		ProductKey = productKey,
		SentAt = os.time(),
	}

	local ok = pcall(function()
		(giftStore :: DataStore):UpdateAsync(inboxKey(recipientUserId), function(inbox)
			inbox = inbox or {}
			if #inbox >= MAX_INBOX_SIZE then
				table.remove(inbox, 1) -- drop oldest unclaimed if flooded
			end
			table.insert(inbox, gift)
			return inbox
		end)
	end)
	if not ok then
		return false
	end

	Services.NotifyService:Notify(sender, "success", `Gift sent to {recipientUserId == sender.UserId and "yourself" or "your friend"}!`)

	-- If the recipient is in THIS server, refresh their inbox immediately.
	local recipient = Players:GetPlayerByUserId(recipientUserId)
	if recipient then
		task.spawn(function()
			GiftService:RefreshInbox(recipient)
			Services.NotifyService:Notify(recipient, "reward", `{sender.Name} sent you a gift! Check your Gifts inbox.`)
		end)
	end
	return true
end

-- ---------------------------------------------------------------------------
-- Inbox sync: copy DataStore inbox into the profile mirror + notify client.
-- ---------------------------------------------------------------------------
function GiftService:RefreshInbox(player: Player)
	if not storeAvailable or not Services.PlayerDataService:IsLoaded(player) then
		return
	end
	local ok, inbox = pcall(function()
		return (giftStore :: DataStore):GetAsync(inboxKey(player.UserId))
	end)
	if not ok then
		return
	end
	inbox = inbox or {}
	Services.PlayerDataService:Update(player, function(p)
		p.GiftsInbox = inbox
	end, { "GiftsInbox" })
	inboxUpdatedRemote:FireClient(player, inbox)
end

-- ---------------------------------------------------------------------------
-- Claiming: atomically remove the gift from the DataStore inbox, then grant.
-- The UpdateAsync remove-first pattern prevents double-claims across servers.
-- ---------------------------------------------------------------------------
function GiftService:ClaimGift(player: Player, giftId: any)
	if type(giftId) ~= "string" or not limiter:Allow(player.UserId, "GiftAction") then
		return
	end
	if not storeAvailable then
		Services.NotifyService:Notify(player, "error", "Gifts are unavailable right now, try again soon!")
		return
	end

	local claimed: any = nil
	local ok = pcall(function()
		(giftStore :: DataStore):UpdateAsync(inboxKey(player.UserId), function(inbox)
			inbox = inbox or {}
			for i, gift in inbox do
				if gift.GiftId == giftId then
					claimed = gift
					table.remove(inbox, i)
					break
				end
			end
			return inbox
		end)
	end)
	if not ok or not claimed then
		return
	end

	-- Grant through the same server-side grant path as purchases.
	local def = MonetizationConfig.Products[claimed.ProductKey]
	if def then
		local grant = def.Grant
		if grant.Currency and grant.Amount then
			Services.PlayerDataService:AddCurrency(player, grant.Currency, grant.Amount)
		end
		if grant.BoostId then
			Services.BoostService:GrantBoost(player, grant.BoostId)
		end
		if grant.Special == "BoostBundle" then
			for boostId in MonetizationConfig.Boosts do
				Services.BoostService:GrantBoost(player, boostId)
			end
		end
		Services.NotifyService:Notify(player, "reward", `Gift claimed: {def.DisplayName} (from {claimed.FromName})`)
	end

	GiftService:RefreshInbox(player)
end

function GiftService:Init(services)
	Services = services
	inboxUpdatedRemote = Remotes.GetEvent("Gifts", "InboxUpdated")

	local ok = pcall(function()
		giftStore = DataStoreService:GetDataStore("GiftInbox_v1")
		giftStore:GetAsync("__probe__")
	end)
	storeAvailable = ok
	if not ok and RunService:IsStudio() then
		warn("[GiftService] Studio API access unavailable -- gifting disabled this session.")
	end
end

function GiftService:Start()
	if not GameConfig.Flags.GiftingEnabled then
		return
	end

	Remotes.GetEvent("Gifts", "ClaimGift").OnServerEvent:Connect(function(player, giftId)
		GiftService:ClaimGift(player, giftId)
	end)

	Services.PlayerDataService.ProfileLoaded:Connect(function(player)
		task.spawn(function()
			GiftService:RefreshInbox(player)
		end)
	end)

	-- periodic poll so offline-sent gifts arrive mid-session
	task.spawn(function()
		while true do
			task.wait(GameConfig.Data.GiftInboxPollInterval)
			for _, player in Players:GetPlayers() do
				if Services.PlayerDataService:IsLoaded(player) then
					GiftService:RefreshInbox(player)
				end
			end
		end
	end)
end

return GiftService
