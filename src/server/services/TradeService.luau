--!strict
-- TradeService: safe two-player companion trading.
--
-- Safety model:
--   * COMPANIONS ONLY (Tradable flag). No currencies, no boosts, ever.
--   * Two-phase: both players Confirm; ANY offer change resets both confirms.
--   * Ownership re-validated at commit time, not just offer time.
--   * Items are "trade-locked" while offered (can't equip/delete/double-offer).
--   * Atomic commit: both mutations happen in one server frame between two
--     session-locked profiles, then both profiles force-save.
--   * Trade cooldown + rate limits + config kill switch.
--   * History log written to both profiles.

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.config.GameConfig)
local CompanionConfig = require(Shared.config.CompanionConfig)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)

local TradeService = {}

type TradeSession = {
	TradeId: string,
	PlayerA: Player,
	PlayerB: Player,
	OfferA: { string }, -- companion uids
	OfferB: { string },
	ConfirmA: boolean,
	ConfirmB: boolean,
	Committing: boolean,
}

local Services: any
local limiter = RateLimiter.new()
local tradeStateRemote: RemoteEvent
local tradeRequestRemote: RemoteEvent

local sessions: { [number]: TradeSession } = {} -- userId -> session (both parties point at same table)
local pendingRequests: { [number]: { From: number, At: number } } = {} -- targetUserId -> request
local lastTradeAt: { [number]: number } = {}

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
local function sideOf(session: TradeSession, player: Player): string?
	if session.PlayerA == player then
		return "A"
	elseif session.PlayerB == player then
		return "B"
	end
	return nil
end

local function serialize(session: TradeSession, forPlayer: Player)
	local isA = session.PlayerA == forPlayer
	local them = isA and session.PlayerB or session.PlayerA
	return {
		TradeId = session.TradeId,
		PartnerName = them.Name,
		PartnerUserId = them.UserId,
		MyOffer = isA and session.OfferA or session.OfferB,
		TheirOffer = isA and session.OfferB or session.OfferA,
		-- expose partner's companion configs so the client can render them
		TheirOfferInfo = (function()
			local info = {}
			local profile = Services.PlayerDataService:Get(them)
			local source = isA and session.OfferB or session.OfferA
			if profile then
				for _, uid in source do
					local record = profile.Companions[uid]
					if record then
						table.insert(info, { Uid = uid, Id = record.Id, Shiny = record.Shiny })
					end
				end
			end
			return info
		end)(),
		MyConfirm = isA and session.ConfirmA or session.ConfirmB,
		TheirConfirm = isA and session.ConfirmB or session.ConfirmA,
	}
end

local function broadcast(session: TradeSession)
	tradeStateRemote:FireClient(session.PlayerA, serialize(session, session.PlayerA))
	tradeStateRemote:FireClient(session.PlayerB, serialize(session, session.PlayerB))
end

local function endSession(session: TradeSession, reason: string?)
	sessions[session.PlayerA.UserId] = nil
	sessions[session.PlayerB.UserId] = nil
	Services.PlayerDataService:SetTradeLock(session.PlayerA, false)
	Services.PlayerDataService:SetTradeLock(session.PlayerB, false)
	tradeStateRemote:FireClient(session.PlayerA, nil)
	tradeStateRemote:FireClient(session.PlayerB, nil)
	if reason then
		Services.NotifyService:Notify(session.PlayerA, "info", reason)
		Services.NotifyService:Notify(session.PlayerB, "info", reason)
	end
end

local function resetConfirms(session: TradeSession)
	session.ConfirmA = false
	session.ConfirmB = false
end

-- Is this uid a valid, tradable, owned, not-already-offered companion?
local function validateOfferItem(player: Player, session: TradeSession, uid: string): boolean
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return false
	end
	local record = profile.Companions[uid]
	if not record then
		return false -- ownership
	end
	local def = CompanionConfig.Companions[record.Id]
	if not def or not def.Tradable then
		return false -- tradability whitelist
	end
	local myOffer = sideOf(session, player) == "A" and session.OfferA or session.OfferB
	if table.find(myOffer, uid) then
		return false -- no duplicates
	end
	return true
end

-- ---------------------------------------------------------------------------
-- Commit (the critical section)
-- ---------------------------------------------------------------------------
local function commit(session: TradeSession)
	if session.Committing then
		return
	end
	session.Committing = true

	local a, b = session.PlayerA, session.PlayerB
	local profileA = Services.PlayerDataService:Get(a)
	local profileB = Services.PlayerDataService:Get(b)
	if not profileA or not profileB then
		endSession(session, "Trade failed: data unavailable.")
		return
	end

	-- FINAL ownership re-validation (anti-dupe: items may have been consumed
	-- between offer and confirm via another path).
	for _, uid in session.OfferA do
		if not profileA.Companions[uid] then
			endSession(session, "Trade cancelled: an item was no longer available.")
			return
		end
	end
	for _, uid in session.OfferB do
		if not profileB.Companions[uid] then
			endSession(session, "Trade cancelled: an item was no longer available.")
			return
		end
	end

	local now = os.time()
	local tradeId = session.TradeId

	local function moveItems(fromProfile: any, toProfile: any, uids: { string }): { string }
		local movedConfigIds = {}
		for _, uid in uids do
			local record = fromProfile.Companions[uid]
			fromProfile.Companions[uid] = nil
			local idx = table.find(fromProfile.EquippedCompanions, uid)
			if idx then
				table.remove(fromProfile.EquippedCompanions, idx)
			end
			-- fresh uid on transfer -- old uid references die with the trade,
			-- which kills any stale-reference dupe vector
			local newRecord = {
				Id = record.Id,
				Uid = HttpService:GenerateGUID(false),
				Shiny = record.Shiny,
				Locked = false,
				ObtainedAt = record.ObtainedAt,
			}
			toProfile.Companions[newRecord.Uid] = newRecord
			table.insert(movedConfigIds, record.Id)
		end
		return movedConfigIds
	end

	-- Single atomic mutation across both profiles (same server frame; both
	-- profiles are session-locked to THIS server).
	local gaveA: { string }, gaveB: { string }
	Services.PlayerDataService:Update(a, function(pa)
		Services.PlayerDataService:Update(b, function(pb)
			gaveA = moveItems(pa, pb, session.OfferA)
			gaveB = moveItems(pb, pa, session.OfferB)

			local historyA = {
				TradeId = tradeId, PartnerUserId = b.UserId, PartnerName = b.Name,
				Gave = gaveA, Got = gaveB, CompletedAt = now,
			}
			local historyB = {
				TradeId = tradeId, PartnerUserId = a.UserId, PartnerName = a.Name,
				Gave = gaveB, Got = gaveA, CompletedAt = now,
			}
			table.insert(pa.TradeHistory, historyA)
			table.insert(pb.TradeHistory, historyB)
			while #pa.TradeHistory > GameConfig.Trade.MaxHistoryEntries do
				table.remove(pa.TradeHistory, 1)
			end
			while #pb.TradeHistory > GameConfig.Trade.MaxHistoryEntries do
				table.remove(pb.TradeHistory, 1)
			end
		end, { "Companions", "EquippedCompanions", "TradeHistory" })
	end, { "Companions", "EquippedCompanions", "TradeHistory" })

	-- Persist both sides immediately: a crash after this point can't dupe.
	Services.PlayerDataService:ForceSave(a)
	Services.PlayerDataService:ForceSave(b)

	lastTradeAt[a.UserId] = now
	lastTradeAt[b.UserId] = now

	endSession(session, nil)
	Services.NotifyService:Notify(a, "success", "Trade completed!")
	Services.NotifyService:Notify(b, "success", "Trade completed!")
end

-- ---------------------------------------------------------------------------
-- Remote handlers
-- ---------------------------------------------------------------------------
local function canTrade(player: Player): (boolean, string?)
	if not GameConfig.Flags.TradingEnabled then
		return false, "Trading is currently disabled."
	end
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return false, "Data not loaded."
	end
	if not profile.Settings.TradesEnabled then
		return false, "You have trading disabled in Settings."
	end
	if sessions[player.UserId] then
		return false, "Already in a trade."
	end
	local last = lastTradeAt[player.UserId]
	if last and os.time() - last < GameConfig.Trade.CooldownSeconds then
		return false, "Trade cooldown active -- wait a moment."
	end
	return true, nil
end

local function requestTrade(player: Player, targetUserId: any)
	if type(targetUserId) ~= "number" or not limiter:Allow(player.UserId, "TradeAction") then
		return
	end
	local ok, reason = canTrade(player)
	if not ok then
		Services.NotifyService:Notify(player, "error", reason :: string)
		return
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target or target == player then
		return
	end
	local targetOk = select(1, canTrade(target))
	if not targetOk then
		Services.NotifyService:Notify(player, "error", "That player can't trade right now.")
		return
	end
	pendingRequests[targetUserId] = { From = player.UserId, At = os.time() }
	tradeRequestRemote:FireClient(target, player.UserId, player.Name)
	Services.NotifyService:Notify(player, "info", `Trade request sent to {target.Name}.`)
end

local function respondRequest(player: Player, fromUserId: any, accept: any)
	if type(fromUserId) ~= "number" or not limiter:Allow(player.UserId, "TradeAction") then
		return
	end
	local request = pendingRequests[player.UserId]
	if not request or request.From ~= fromUserId then
		return
	end
	if os.time() - request.At > GameConfig.Trade.RequestTimeout then
		pendingRequests[player.UserId] = nil
		return
	end
	pendingRequests[player.UserId] = nil
	if accept ~= true then
		return
	end

	local other = Players:GetPlayerByUserId(fromUserId)
	if not other then
		return
	end
	local okA = select(1, canTrade(player))
	local okB = select(1, canTrade(other))
	if not okA or not okB then
		return
	end

	local session: TradeSession = {
		TradeId = HttpService:GenerateGUID(false),
		PlayerA = other,
		PlayerB = player,
		OfferA = {},
		OfferB = {},
		ConfirmA = false,
		ConfirmB = false,
		Committing = false,
	}
	sessions[player.UserId] = session
	sessions[other.UserId] = session
	Services.PlayerDataService:SetTradeLock(player, true)
	Services.PlayerDataService:SetTradeLock(other, true)
	broadcast(session)
end

local function offerItem(player: Player, uid: any)
	if type(uid) ~= "string" or not limiter:Allow(player.UserId, "TradeAction") then
		return
	end
	local session = sessions[player.UserId]
	if not session or session.Committing then
		return
	end
	local myOffer = sideOf(session, player) == "A" and session.OfferA or session.OfferB
	if #myOffer >= GameConfig.Trade.MaxItemsPerSide then
		return
	end
	if not validateOfferItem(player, session, uid) then
		return
	end
	table.insert(myOffer, uid)
	resetConfirms(session) -- ANY change resets both confirmations
	broadcast(session)
end

local function removeItem(player: Player, uid: any)
	if type(uid) ~= "string" or not limiter:Allow(player.UserId, "TradeAction") then
		return
	end
	local session = sessions[player.UserId]
	if not session or session.Committing then
		return
	end
	local myOffer = sideOf(session, player) == "A" and session.OfferA or session.OfferB
	local index = table.find(myOffer, uid)
	if index then
		table.remove(myOffer, index)
		resetConfirms(session)
		broadcast(session)
	end
end

local function setConfirm(player: Player, confirmed: any)
	if not limiter:Allow(player.UserId, "TradeAction") then
		return
	end
	local session = sessions[player.UserId]
	if not session or session.Committing then
		return
	end
	local side = sideOf(session, player)
	if side == "A" then
		session.ConfirmA = confirmed == true
	else
		session.ConfirmB = confirmed == true
	end
	broadcast(session)
	if session.ConfirmA and session.ConfirmB then
		commit(session)
	end
end

local function cancelTrade(player: Player)
	local session = sessions[player.UserId]
	if session and not session.Committing then
		endSession(session, "Trade cancelled.")
	end
end

function TradeService:Init(services)
	Services = services
	tradeStateRemote = Remotes.GetEvent("Trading", "TradeState")
	tradeRequestRemote = Remotes.GetEvent("Trading", "TradeRequestReceived")
end

function TradeService:Start()
	if not GameConfig.Flags.TradingEnabled then
		return -- trading dormant: no handlers connected, remotes stay inert
	end
	Remotes.GetEvent("Trading", "RequestTrade").OnServerEvent:Connect(requestTrade)
	Remotes.GetEvent("Trading", "RespondRequest").OnServerEvent:Connect(respondRequest)
	Remotes.GetEvent("Trading", "OfferItem").OnServerEvent:Connect(offerItem)
	Remotes.GetEvent("Trading", "RemoveItem").OnServerEvent:Connect(removeItem)
	Remotes.GetEvent("Trading", "SetConfirm").OnServerEvent:Connect(setConfirm)
	Remotes.GetEvent("Trading", "CancelTrade").OnServerEvent:Connect(function(player)
		cancelTrade(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		cancelTrade(player)
		pendingRequests[player.UserId] = nil
		lastTradeAt[player.UserId] = nil
	end)
end

return TradeService
