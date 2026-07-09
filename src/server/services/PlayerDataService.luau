--!strict
-- PlayerDataService: server-owned player profiles.
--
-- Clean DataStore abstraction with the ProfileStore guarantees we need:
--   * Session locking (with dead-lock steal after GameConfig.Data.SessionLockTimeout)
--   * Autosave every GameConfig.Data.AutoSaveInterval seconds
--   * Save on leave + BindToClose flush
--   * Versioned template + migrations
--   * Reconcile old profiles against the template
--   * Safe Update() mutator that marks profiles dirty and replicates to client
--
-- NOTE: If you prefer the community ProfileStore module, this service is the
-- only file you need to swap internals in -- the public API (Get/Update/etc.)
-- is deliberately ProfileStore-shaped.
--
-- Client NEVER writes data. Replication is one-way:
--   join  -> UI/DataSnapshot (full sanitized profile)
--   change-> UI/DataChanged (top-level key, new value)

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.config.GameConfig)
local ZoneConfig = require(Shared.config.ZoneConfig)
local QuestConfig = require(Shared.config.QuestConfig)
local PickaxeConfig = require(Shared.config.PickaxeConfig)
local TableUtil = require(Shared.modules.TableUtil)
local Signal = require(Shared.modules.Signal)
local Remotes = require(Shared.modules.Remotes)

local STORE_NAME = "PlayerData_v1"
local LOCK_STORE_NAME = "PlayerDataLocks_v1"

-- ===========================================================================
-- Profile template (Version = GameConfig.DataVersion)
-- ===========================================================================
local function makeTemplate()
	return {
		Version = GameConfig.DataVersion,

		Coins = 0,
		Gems = 0,
		Energy = 0,
		CoreShards = 0,
		EventTokens = 0,

		LifetimeEnergy = 0,
		LifetimeCoins = 0,
		RunLifetimeCoins = 0,
		AscensionCount = 0,

		CurrentZone = ZoneConfig.DefaultZone,
		UnlockedZones = { [ZoneConfig.DefaultZone] = true },

		Upgrades = {},
		AscensionUpgrades = {},

		-- gear: pickaxes survive Ascension (permanent account progress)
		Pickaxes = { [PickaxeConfig.StarterPickaxe] = { Level = 0 } },
		EquippedPickaxe = PickaxeConfig.StarterPickaxe,

		Companions = {},
		EquippedCompanions = {},
		DiscoveredPets = {}, -- CompanionIds ever hatched (odds screen silhouettes)
		FCPasses = {}, -- passes bought with Forge Coins (honored w/ real gamepasses)
		EquippedTitle = "", -- chosen rank title to show ("" = auto = highest earned)

		Quests = {
			Active = {
				[QuestConfig.FirstMainQuestId] = {
					Id = QuestConfig.FirstMainQuestId,
					Progress = 0,
					Claimed = false,
					Completed = false,
				},
			},
			Completed = {},
			DailyDate = "",
			Daily = {},
		},
		Achievements = {},

		DailyRewards = { Streak = 0, LastClaimUnix = 0 },
		VIPChestLastClaimUnix = 0,

		Boosts = {},

		GiftsInbox = {},
		TradeHistory = {},

		ClaimedMail = {}, -- mailId -> true
		RedeemedCodes = {}, -- CODE -> true
		LastSeenChangelog = "",

		Settings = {
			Music = true, SFX = true, MusicVolume = 1, SFXVolume = 1, TradesEnabled = true,
			UIAnimations = true, FloatingNumbers = true, ShowOtherPets = true,
			LowGraphics = false, Notifications = true, ShowQuestTracker = true,
		},
		TutorialState = { Step = 1, Progress = 0, Completed = false },
		Stats = {},
		ProcessedReceipts = {},
	}
end

-- ===========================================================================
-- Migrations: run in order from profile.Version+1 .. GameConfig.DataVersion.
-- Add an entry whenever you bump GameConfig.DataVersion.
-- ===========================================================================
local Migrations: { [number]: (profile: any) -> () } = {
	-- v2: companion records gained Level/Xp/Grade. These are SUB-TABLE fields
	-- on existing records, which Reconcile can't reach (it only fills missing
	-- template keys). Idempotent via `or` defaults. Do NOT touch keys that v1
	-- profiles aren't guaranteed to have (Pickaxes etc. come from Reconcile,
	-- which runs AFTER migrations).
	[2] = function(profile)
		if type(profile.Companions) == "table" then
			for _, record in profile.Companions do
				record.Level = record.Level or 1
				record.Xp = record.Xp or 0
				record.Grade = record.Grade or "C"
			end
		end
	end,
}

-- ===========================================================================
-- Service
-- ===========================================================================
local PlayerDataService = {
	ProfileLoaded = Signal.new() :: any, -- (player, profile)
	ProfileReleasing = Signal.new() :: any, -- (player, profile)
	-- Session flags other services may set (not saved):
	SessionFlags = {} :: { [number]: { [string]: any } },
}

local profiles: { [number]: any } = {} -- userId -> profile data
local dirty: { [number]: boolean } = {}
local tradeLocks: { [number]: boolean } = {} -- block saves mid-trade-commit? (informational)
local store = nil :: DataStore?
local lockStore = nil :: DataStore?
local serverId = HttpService:GenerateGUID(false)

local dataChangedRemote: RemoteEvent
local dataSnapshotRemote: RemoteEvent

local isStudioWithoutAPI = false

local function safeCall<T...>(fn: () -> T...): (boolean, T...)
	return pcall(fn)
end

-- ---------------------------------------------------------------------------
-- Session locking via a lock DataStore entry: { ServerId, Timestamp }.
-- A lock is stealable when its timestamp is older than SessionLockTimeout.
-- ---------------------------------------------------------------------------
local function acquireLock(userId: number): boolean
	if isStudioWithoutAPI then
		return true
	end
	local key = tostring(userId)
	local acquired = false
	local ok, err = pcall(function()
		(lockStore :: DataStore):UpdateAsync(key, function(current)
			local now = os.time()
			if current == nil
				or current.ServerId == serverId
				or (now - (current.Timestamp or 0)) > GameConfig.Data.SessionLockTimeout
			then
				acquired = true
				return { ServerId = serverId, Timestamp = now }
			end
			return nil -- keep existing lock; not acquired
		end)
	end)
	if not ok then
		warn(`[PlayerDataService] Lock acquire failed for {userId}: {err}`)
	end
	return acquired
end

local function refreshLock(userId: number)
	if isStudioWithoutAPI then
		return
	end
	pcall(function()
		(lockStore :: DataStore):UpdateAsync(tostring(userId), function(current)
			if current and current.ServerId == serverId then
				return { ServerId = serverId, Timestamp = os.time() }
			end
			return nil
		end)
	end)
end

local function releaseLock(userId: number)
	if isStudioWithoutAPI then
		return
	end
	pcall(function()
		(lockStore :: DataStore):UpdateAsync(tostring(userId), function(current)
			if current and current.ServerId == serverId then
				return { ServerId = "", Timestamp = 0 } -- released
			end
			return nil
		end)
	end)
end

-- ---------------------------------------------------------------------------
-- Load / save
-- ---------------------------------------------------------------------------
local function migrate(profile: any)
	local from = profile.Version or 1
	for v = from + 1, GameConfig.DataVersion do
		local migration = Migrations[v]
		if migration then
			migration(profile)
		end
		profile.Version = v
	end
end

local function loadProfile(userId: number): any?
	if isStudioWithoutAPI then
		return makeTemplate()
	end
	local ok, result = safeCall(function()
		return (store :: DataStore):GetAsync(tostring(userId))
	end)
	if not ok then
		warn(`[PlayerDataService] Load FAILED for {userId}: {result}`)
		return nil -- do NOT hand out a fresh template on load failure (data-loss risk)
	end
	local profile = result or makeTemplate()
	migrate(profile)
	TableUtil.Reconcile(profile, makeTemplate())
	return profile
end

local function saveProfile(userId: number): boolean
	local profile = profiles[userId]
	if not profile or isStudioWithoutAPI then
		return true
	end
	local ok, err = safeCall(function()
		(store :: DataStore):UpdateAsync(tostring(userId), function()
			return profile -- server memory is the source of truth while locked
		end)
	end)
	if not ok then
		warn(`[PlayerDataService] Save FAILED for {userId}: {err}`)
		return false
	end
	dirty[userId] = false
	return true
end

-- ---------------------------------------------------------------------------
-- Replication (sanitized: strip fields the client shouldn't see)
-- ---------------------------------------------------------------------------
local HIDDEN_KEYS = { ProcessedReceipts = true }

local function sanitizedSnapshot(profile: any): any
	local snapshot = {}
	for k, v in profile do
		if not HIDDEN_KEYS[k] then
			snapshot[k] = v
		end
	end
	return snapshot
end

local function replicateKey(player: Player, key: string)
	local profile = profiles[player.UserId]
	if profile and not HIDDEN_KEYS[key] then
		dataChangedRemote:FireClient(player, key, profile[key])
	end
end

-- ---------------------------------------------------------------------------
-- Public API
-- ---------------------------------------------------------------------------

-- Get a player's live profile table (nil if not loaded). Treat as read-only
-- outside of Update().
function PlayerDataService:Get(player: Player): any?
	return profiles[player.UserId]
end

function PlayerDataService:IsLoaded(player: Player): boolean
	return profiles[player.UserId] ~= nil
end

-- The ONLY sanctioned way to mutate a profile. `mutator` receives the live
-- profile; `changedKeys` lists top-level keys to replicate to the client.
function PlayerDataService:Update(player: Player, mutator: (profile: any) -> (), changedKeys: { string }?)
	local profile = profiles[player.UserId]
	if not profile then
		warn(`[PlayerDataService] Update on unloaded profile: {player.Name}`)
		return
	end
	mutator(profile)
	dirty[player.UserId] = true
	if changedKeys then
		for _, key in changedKeys do
			replicateKey(player, key)
		end
	end
end

-- Convenience: add to a numeric currency field with clamping. NEVER pass
-- client-provided amounts into this.
function PlayerDataService:AddCurrency(player: Player, currency: string, amount: number)
	self:Update(player, function(profile)
		profile[currency] = math.max(0, (profile[currency] or 0) + amount)
		if currency == "Coins" and amount > 0 then
			profile.LifetimeCoins += amount
			profile.RunLifetimeCoins += amount
		elseif currency == "Energy" and amount > 0 then
			profile.LifetimeEnergy += amount
		end
	end, { currency, "LifetimeCoins", "RunLifetimeCoins", "LifetimeEnergy" })
end

function PlayerDataService:GetSessionFlags(player: Player): { [string]: any }
	local flags = self.SessionFlags[player.UserId]
	if not flags then
		flags = {}
		self.SessionFlags[player.UserId] = flags
	end
	return flags
end

-- Force-save now (used by TradeService around trade commits).
function PlayerDataService:ForceSave(player: Player): boolean
	return saveProfile(player.UserId)
end

function PlayerDataService:SetTradeLock(player: Player, locked: boolean)
	tradeLocks[player.UserId] = locked or nil
end

-- ---------------------------------------------------------------------------
-- Lifecycle
-- ---------------------------------------------------------------------------
local function onPlayerAdded(player: Player)
	local userId = player.UserId

	-- Session lock: retry briefly (previous server may still be flushing).
	local locked = false
	for _ = 1, 5 do
		if acquireLock(userId) then
			locked = true
			break
		end
		task.wait(3)
		if player.Parent == nil then
			return
		end
	end
	if not locked then
		player:Kick("Your data is still saving from another server. Please rejoin in a minute!")
		return
	end

	local profile = loadProfile(userId)
	if not profile then
		releaseLock(userId)
		player:Kick("Data failed to load. Please rejoin! (Nothing was lost.)")
		return
	end
	if player.Parent == nil then
		releaseLock(userId)
		return
	end

	profiles[userId] = profile
	dirty[userId] = false

	-- leaderstats (social visibility in the player list)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local coins = Instance.new("NumberValue")
	coins.Name = "Coins"
	coins.Value = profile.Coins
	coins.Parent = leaderstats
	local ascensions = Instance.new("NumberValue")
	ascensions.Name = "Ascensions"
	ascensions.Value = profile.AscensionCount
	ascensions.Parent = leaderstats
	leaderstats.Parent = player

	-- keep leaderstats in sync (cheap poll; values are server-owned)
	task.spawn(function()
		while player.Parent and profiles[userId] do
			coins.Value = profiles[userId].Coins
			ascensions.Value = profiles[userId].AscensionCount
			task.wait(2)
		end
	end)

	dataSnapshotRemote:FireClient(player, sanitizedSnapshot(profile))
	PlayerDataService.ProfileLoaded:Fire(player, profile)
end

local function onPlayerRemoving(player: Player)
	local userId = player.UserId
	local profile = profiles[userId]
	if profile then
		PlayerDataService.ProfileReleasing:Fire(player, profile)
		saveProfile(userId)
		profiles[userId] = nil
		dirty[userId] = nil
		tradeLocks[userId] = nil
		PlayerDataService.SessionFlags[userId] = nil
		releaseLock(userId)
	end
end

function PlayerDataService:Init()
	local isStudio = RunService:IsStudio()
	local ok = pcall(function()
		store = DataStoreService:GetDataStore(STORE_NAME)
		lockStore = DataStoreService:GetDataStore(LOCK_STORE_NAME)
		-- probe API access (fails in Studio without "Studio Access to API Services")
		store:GetAsync("__probe__")
	end)
	if not ok then
		if isStudio then
			warn("[PlayerDataService] Studio API access unavailable -- using in-memory profiles (nothing saves).")
			isStudioWithoutAPI = true
		else
			warn("[PlayerDataService] DataStore unavailable in live game! Profiles will not persist this session.")
			isStudioWithoutAPI = true -- degrade gracefully rather than erroring every join
		end
	end

	dataChangedRemote = Remotes.GetEvent("UI", "DataChanged")
	dataSnapshotRemote = Remotes.GetEvent("UI", "DataSnapshot")
end

function PlayerDataService:Start()
	Players.PlayerAdded:Connect(function(player)
		task.spawn(onPlayerAdded, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	-- Autosave + lock refresh loop
	task.spawn(function()
		while true do
			task.wait(GameConfig.Data.AutoSaveInterval)
			for userId in profiles do
				refreshLock(userId)
				if dirty[userId] then
					saveProfile(userId)
				end
			end
		end
	end)

	-- Settings updates: the ONLY client-writable data, whitelisted to known
	-- Settings updates: the ONLY client-writable data, whitelisted to known keys.
	local BOOLEAN_SETTINGS = {
		Music = true, SFX = true, TradesEnabled = true,
		UIAnimations = true, FloatingNumbers = true, ShowOtherPets = true,
		LowGraphics = true, Notifications = true, ShowQuestTracker = true,
	}
	local NUMBER_SETTINGS = {
		MusicVolume = true, SFXVolume = true,
	}
	Remotes.GetEvent("UI", "UpdateSetting").OnServerEvent:Connect(function(player, key, value)
		if type(key) ~= "string" then
			return
		end
		if BOOLEAN_SETTINGS[key] then
			if type(value) ~= "boolean" then
				return
			end
		elseif NUMBER_SETTINGS[key] then
			if type(value) ~= "number" then
				return
			end
			value = math.clamp(value, 0, 1)
		else
			return
		end
		PlayerDataService:Update(player, function(profile)
			profile.Settings[key] = value
		end, { "Settings" })
	end)

	-- Flush everything on shutdown
	game:BindToClose(function()
		if isStudioWithoutAPI then
			return
		end
		for userId in profiles do
			saveProfile(userId)
			releaseLock(userId)
		end
	end)
end

return PlayerDataService
