--!strict
-- RemoteNames: canonical registry of every remote in the game.
-- RemoteService (server) creates them under ReplicatedStorage/Remotes/<Category>/<Name>.
-- Client and server both reference names through this module -- never string literals.
--
-- Kind: "Event" = RemoteEvent, "Function" = RemoteFunction.
-- Direction is documentation: C2S (client fires), S2C (server fires), Both.

export type RemoteDef = { Name: string, Kind: string, Direction: string }

local RemoteNames: { [string]: { [string]: RemoteDef } } = {
	Mining = {
		RequestHit = { Name = "RequestHit", Kind = "Event", Direction = "C2S" }, -- (nodeGuid)
		SetProximityMining = { Name = "SetProximityMining", Kind = "Event", Direction = "C2S" }, -- (enabled)
		NodeUpdate = { Name = "NodeUpdate", Kind = "Event", Direction = "S2C" }, -- (nodeGuid, state)
		MineResult = { Name = "MineResult", Kind = "Event", Direction = "S2C" }, -- (nodeGuid, damage, energyGained, destroyed)
	},
	Economy = {
		SellAll = { Name = "SellAll", Kind = "Event", Direction = "C2S" }, -- () station inferred server-side by proximity
		SellResult = { Name = "SellResult", Kind = "Event", Direction = "S2C" }, -- (energySold, coinsGained)
	},
	Upgrades = {
		Purchase = { Name = "Purchase", Kind = "Event", Direction = "C2S" }, -- (upgradeId)
		PurchaseResult = { Name = "PurchaseResult", Kind = "Event", Direction = "S2C" }, -- (upgradeId, ok, newLevel|reason)
	},
	Companions = {
		Hatch = { Name = "Hatch", Kind = "Event", Direction = "C2S" }, -- (eggId)
		HatchResult = { Name = "HatchResult", Kind = "Event", Direction = "S2C" }, -- (eggId, results | nil, reason)
		Equip = { Name = "Equip", Kind = "Event", Direction = "C2S" }, -- (companionUid)
		Unequip = { Name = "Unequip", Kind = "Event", Direction = "C2S" }, -- (companionUid)
		Delete = { Name = "Delete", Kind = "Event", Direction = "C2S" }, -- (companionUid)
		GlobalHatchAnnounce = { Name = "GlobalHatchAnnounce", Kind = "Event", Direction = "S2C" }, -- (playerName, companionId, rarity)
	},
	Quests = {
		ClaimQuest = { Name = "ClaimQuest", Kind = "Event", Direction = "C2S" }, -- (questId)
		ClaimDaily = { Name = "ClaimDaily", Kind = "Event", Direction = "C2S" }, -- ()
		ClaimVIPChest = { Name = "ClaimVIPChest", Kind = "Event", Direction = "C2S" }, -- ()
		QuestCompleted = { Name = "QuestCompleted", Kind = "Event", Direction = "S2C" }, -- (questId)
	},
	Monetization = {
		PromptGamePass = { Name = "PromptGamePass", Kind = "Event", Direction = "C2S" }, -- (passKey)
		BuyPassWithFC = { Name = "BuyPassWithFC", Kind = "Event", Direction = "C2S" }, -- (passKey) -- pay with Forge Coins
		PromptProduct = { Name = "PromptProduct", Kind = "Event", Direction = "C2S" }, -- (productKey, giftRecipientUserId?)
		PurchaseGranted = { Name = "PurchaseGranted", Kind = "Event", Direction = "S2C" }, -- (productKey)
		PassesUpdated = { Name = "PassesUpdated", Kind = "Event", Direction = "S2C" }, -- (ownedPassKeys)
	},
	Gifts = {
		ClaimGift = { Name = "ClaimGift", Kind = "Event", Direction = "C2S" }, -- (giftId)
		InboxUpdated = { Name = "InboxUpdated", Kind = "Event", Direction = "S2C" }, -- (inbox)
	},
	Ranks = {
		SetTitle = { Name = "SetTitle", Kind = "Event", Direction = "C2S" }, -- (rankId | "" for auto)
	},
	Trading = {
		RequestTrade = { Name = "RequestTrade", Kind = "Event", Direction = "C2S" }, -- (targetUserId)
		RespondRequest = { Name = "RespondRequest", Kind = "Event", Direction = "C2S" }, -- (fromUserId, accept)
		OfferItem = { Name = "OfferItem", Kind = "Event", Direction = "C2S" }, -- (companionUid)
		RemoveItem = { Name = "RemoveItem", Kind = "Event", Direction = "C2S" }, -- (companionUid)
		SetConfirm = { Name = "SetConfirm", Kind = "Event", Direction = "C2S" }, -- (confirmed)
		CancelTrade = { Name = "CancelTrade", Kind = "Event", Direction = "C2S" }, -- ()
		TradeState = { Name = "TradeState", Kind = "Event", Direction = "S2C" }, -- (state | nil)
		TradeRequestReceived = { Name = "TradeRequestReceived", Kind = "Event", Direction = "S2C" }, -- (fromUserId, fromName)
	},
	Pickaxes = {
		Buy = { Name = "Buy", Kind = "Event", Direction = "C2S" }, -- (pickaxeId)
		Equip = { Name = "Equip", Kind = "Event", Direction = "C2S" }, -- (pickaxeId)
		Upgrade = { Name = "Upgrade", Kind = "Event", Direction = "C2S" }, -- (pickaxeId)
		Result = { Name = "Result", Kind = "Event", Direction = "S2C" }, -- (action, pickaxeId, ok, payloadOrReason)
	},
	Mail = {
		ClaimMail = { Name = "ClaimMail", Kind = "Event", Direction = "C2S" }, -- (mailId)
		MarkChangelogSeen = { Name = "MarkChangelogSeen", Kind = "Event", Direction = "C2S" }, -- (version)
	},
	Codes = {
		Redeem = { Name = "Redeem", Kind = "Event", Direction = "C2S" }, -- (codeString)
		RedeemResult = { Name = "RedeemResult", Kind = "Event", Direction = "S2C" }, -- (ok, message)
	},
	Zones = {
		UnlockZone = { Name = "UnlockZone", Kind = "Event", Direction = "C2S" }, -- (zoneId)
		TeleportToZone = { Name = "TeleportToZone", Kind = "Event", Direction = "C2S" }, -- (zoneId)
		ZoneResult = { Name = "ZoneResult", Kind = "Event", Direction = "S2C" }, -- (zoneId, ok, reason?)
		Ascend = { Name = "Ascend", Kind = "Event", Direction = "C2S" }, -- ()
		AscendResult = { Name = "AscendResult", Kind = "Event", Direction = "S2C" }, -- (ok, shardsGained|reason)
	},
	UI = {
		DataSnapshot = { Name = "DataSnapshot", Kind = "Event", Direction = "S2C" }, -- (fullSanitizedProfile)
		DataChanged = { Name = "DataChanged", Kind = "Event", Direction = "S2C" }, -- (topLevelKey, newValue)
		Notify = { Name = "Notify", Kind = "Event", Direction = "S2C" }, -- (kind, message)
		FloatingText = { Name = "FloatingText", Kind = "Event", Direction = "S2C" }, -- (worldPos, text, colorName)
		UpdateSetting = { Name = "UpdateSetting", Kind = "Event", Direction = "C2S" }, -- (settingKey, bool|number)
		GetProfileView = { Name = "GetProfileView", Kind = "Function", Direction = "C2S" }, -- (targetUserId) -> public profile
		GetLeaderboard = { Name = "GetLeaderboard", Kind = "Function", Direction = "C2S" }, -- (statName) -> entries
		TutorialUpdate = { Name = "TutorialUpdate", Kind = "Event", Direction = "S2C" }, -- (step, completed)
	},
}

return RemoteNames
