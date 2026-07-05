--!strict
-- CompanionService: hatching, inventory, equip/unequip, deletion.
--   * Hatch: validates zone access + currency, weighted roll with luck
--     modifiers, TripleHatch pass support, global Mythic/Secret announcements.
--   * Equip: slot count from BoostService (upgrades + pass).
--   * All ownership checks server-side; UIDs are server-generated GUIDs.

local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.config.GameConfig)
local CompanionConfig = require(Shared.config.CompanionConfig)
local EggConfig = require(Shared.config.EggConfig)
local FormulaUtil = require(Shared.modules.FormulaUtil)
local BoostUtil = require(Shared.modules.BoostUtil)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)

local CompanionService = {}

local Services: any
local limiter = RateLimiter.new()
local rng = Random.new()
local hatchResultRemote: RemoteEvent
local globalAnnounceRemote: RemoteEvent

local GLOBAL_HATCH_TOPIC = "CoreForge_GlobalHatch"

-- ---------------------------------------------------------------------------
-- Hatch
-- ---------------------------------------------------------------------------
-- Weighted grade pool built once (E most common -> S rarest).
local gradePool: { { Id: string, Weight: number } } = {}
for _, gradeId in CompanionConfig.GradeOrder do
	table.insert(gradePool, { Id = gradeId, Weight = CompanionConfig.Grades[gradeId].Chance })
end

local function rollGrade(): string
	return FormulaUtil.PickWeighted(gradePool, rng).Id
end

local function rollFromEgg(eggDef, ctx): string
	local luckMult = BoostUtil.LuckWeightMultiplier(ctx)
	local pick = FormulaUtil.PickWeighted(eggDef.Pool, rng, function(entry)
		local compDef = CompanionConfig.Companions[entry.CompanionId]
		if compDef and EggConfig.LuckAffectedRarities[compDef.Rarity] then
			return luckMult
		end
		return 1
	end)
	return pick.CompanionId
end

local function addCompanion(player: Player, companionId: string): any?
	local record = {
		Id = companionId,
		Uid = HttpService:GenerateGUID(false),
		Shiny = false, -- shiny/golden evolution: future extension hook
		Locked = false,
		ObtainedAt = os.time(),
		Level = 1,
		Xp = 0,
		Grade = rollGrade(), -- E..S, multiplies base stats (CompanionConfig.Grades)
	}
	local added = false
	Services.PlayerDataService:Update(player, function(profile)
		local count = 0
		for _ in profile.Companions do
			count += 1
		end
		if count >= CompanionConfig.MaxStoredCompanions then
			return
		end
		profile.Companions[record.Uid] = record
		profile.Stats.HatchCount = (profile.Stats.HatchCount or 0) + 1
		profile.DiscoveredPets = profile.DiscoveredPets or {}
		profile.DiscoveredPets[companionId] = true -- for odds-screen silhouettes
		added = true
	end, { "Companions", "Stats", "DiscoveredPets" })
	return added and record or nil
end

-- Admin/debug grant: add a companion by id (caller must be validated).
function CompanionService:GivePet(player: Player, companionId: string): boolean
	if not CompanionConfig.Companions[companionId] then
		return false
	end
	return addCompanion(player, companionId) ~= nil
end

local function announceIfRare(player: Player, companionId: string)
	local def = CompanionConfig.Companions[companionId]
	local rarity = def and CompanionConfig.Rarities[def.Rarity]
	if not rarity or not rarity.AnnounceGlobally then
		return
	end
	-- this server
	globalAnnounceRemote:FireAllClients(player.Name, companionId, def.Rarity)
	-- every server (cross-server broadcast)
	if GameConfig.Flags.GlobalHatchAnnouncements then
		pcall(function()
			MessagingService:PublishAsync(GLOBAL_HATCH_TOPIC, {
				PlayerName = player.Name,
				CompanionId = companionId,
				Rarity = def.Rarity,
			})
		end)
	end
end

function CompanionService:Hatch(player: Player, eggId: any)
	if type(eggId) ~= "string" then
		return
	end
	if not limiter:Allow(player.UserId, "Hatch") then
		return
	end
	local eggDef = EggConfig.Eggs[eggId]
	if not eggDef then
		hatchResultRemote:FireClient(player, eggId, nil, "Unknown egg")
		return
	end
	local profile = Services.PlayerDataService:Get(player)
	local ctx = Services.BoostService:GetContext(player)
	if not profile or not ctx then
		return
	end
	-- zone requirement: player must have unlocked the egg's island
	if not profile.UnlockedZones[eggDef.ZoneId] then
		hatchResultRemote:FireClient(player, eggId, nil, "Unlock this island first!")
		return
	end

	local hatchCount = ctx.Passes.TripleHatch and EggConfig.TripleHatchCount or 1
	local totalCost = eggDef.Cost * hatchCount
	if (profile[eggDef.Currency] or 0) < totalCost then
		hatchResultRemote:FireClient(player, eggId, nil, "Not enough " .. eggDef.Currency)
		return
	end

	Services.PlayerDataService:Update(player, function(p)
		p[eggDef.Currency] -= totalCost
	end, { eggDef.Currency })

	local results = {}
	for _ = 1, hatchCount do
		local companionId = rollFromEgg(eggDef, ctx)
		local record = addCompanion(player, companionId)
		if record then
			table.insert(results, { CompanionId = companionId, Uid = record.Uid, Shiny = record.Shiny, Grade = record.Grade })
			announceIfRare(player, companionId)
			local def = CompanionConfig.Companions[companionId]
			if def then
				Services.QuestService:ReportProgress(player, "HatchRarity", 1, def.Rarity)
			end
		end
	end

	hatchResultRemote:FireClient(player, eggId, results)
	Services.QuestService:ReportProgress(player, "Hatch", #results)
	Services.TutorialService:ReportProgress(player, "Hatch", #results)
end

-- Free hatch (daily reward / quest reward). Grants ONE roll, no cost.
function CompanionService:GrantFreeHatch(player: Player, eggId: string)
	local eggDef = EggConfig.Eggs[eggId]
	local ctx = Services.BoostService:GetContext(player)
	if not eggDef or not ctx then
		return
	end
	local companionId = rollFromEgg(eggDef, ctx)
	local record = addCompanion(player, companionId)
	if record then
		hatchResultRemote:FireClient(player, eggId, { { CompanionId = companionId, Uid = record.Uid, Shiny = false, Grade = record.Grade } })
		announceIfRare(player, companionId)
		Services.QuestService:ReportProgress(player, "Hatch", 1)
	end
end

-- ---------------------------------------------------------------------------
-- Pet attribute replication
-- Replicates the equipped-pet list as a player attribute so EVERY client can
-- render everyone's pets locally (smooth, zero network traffic).
-- NOTE: must be defined ABOVE Equip/Unequip/Delete which call it -- it used
-- to sit below them, so those handlers hit a nil global and errored mid-way
-- (the "equip feels dead" bug; only the 10s refresh loop masked it).
-- ---------------------------------------------------------------------------
local function updatePetAttribute(player: Player)
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end
	local pets = {}
	for _, uid in profile.EquippedCompanions do
		local record = profile.Companions[uid]
		if record then
			table.insert(pets, {
				Id = record.Id,
				Shiny = record.Shiny,
				Level = record.Level or 1,
				Grade = record.Grade or "C",
			})
		end
	end
	local encoded = HttpService:JSONEncode(pets)
	-- compare before set: JSON key order isn't stable, and a spuriously
	-- "changed" attribute makes every client destroy+rebuild pet models
	if player:GetAttribute("EquippedPets") ~= encoded then
		player:SetAttribute("EquippedPets", encoded)
	end
end

-- ---------------------------------------------------------------------------
-- Pet XP (leveling while equipped)
-- Mining XP is accumulated IN MEMORY and flushed to the profile at most once
-- per XP_FLUSH_INTERVAL (plus on leave). Writing + replicating the whole
-- Companions table per mining hit would be pure replication spam.
-- ---------------------------------------------------------------------------
local xpPending: { [number]: { [string]: number } } = {} -- userId -> uid -> xp
local XP_FLUSH_INTERVAL = 20

-- Called by MiningService for every energy grant. In-memory only: cheap.
function CompanionService:AddEquippedXp(player: Player, energyGained: number)
	local profile = Services.PlayerDataService:Get(player)
	if not profile or #profile.EquippedCompanions == 0 then
		return
	end
	local xp = energyGained * CompanionConfig.XpPerEnergy / #profile.EquippedCompanions
	local bucket = xpPending[player.UserId]
	if not bucket then
		bucket = {}
		xpPending[player.UserId] = bucket
	end
	for _, uid in profile.EquippedCompanions do
		bucket[uid] = (bucket[uid] or 0) + xp
	end
end

local function flushXp(player: Player)
	local bucket = xpPending[player.UserId]
	if not bucket or next(bucket) == nil then
		return
	end
	xpPending[player.UserId] = nil
	local leveled = false
	Services.PlayerDataService:Update(player, function(p)
		for uid, xp in bucket do
			local record = p.Companions[uid]
			if record then
				record.Xp = (record.Xp or 0) + math.floor(xp)
				local level = record.Level or 1
				while level < CompanionConfig.MaxLevel
					and record.Xp >= CompanionConfig.XpForLevel(level) do
					record.Xp -= CompanionConfig.XpForLevel(level)
					level += 1
					leveled = true
				end
				record.Level = level
			end
		end
	end, { "Companions" })
	if leveled then
		updatePetAttribute(player) -- world billboards pick up the new level
	end
end

-- ---------------------------------------------------------------------------
-- Equip / unequip / delete
-- ---------------------------------------------------------------------------
function CompanionService:Equip(player: Player, uid: any)
	if type(uid) ~= "string" or not limiter:Allow(player.UserId, "Equip") then
		return
	end
	local profile = Services.PlayerDataService:Get(player)
	local ctx = Services.BoostService:GetContext(player)
	if not profile or not ctx then
		return
	end
	if not profile.Companions[uid] then
		return -- ownership check
	end
	if table.find(profile.EquippedCompanions, uid) then
		return
	end
	if #profile.EquippedCompanions >= BoostUtil.CompanionSlots(ctx) then
		Services.NotifyService:Notify(player, "error", "All companion slots are full!")
		return
	end
	Services.PlayerDataService:Update(player, function(p)
		table.insert(p.EquippedCompanions, uid)
	end, { "EquippedCompanions" })
	updatePetAttribute(player)
	Services.QuestService:ReportProgress(player, "EquipCompanion", 1)
end

function CompanionService:Unequip(player: Player, uid: any)
	if type(uid) ~= "string" or not limiter:Allow(player.UserId, "Equip") then
		return
	end
	Services.PlayerDataService:Update(player, function(p)
		local index = table.find(p.EquippedCompanions, uid)
		if index then
			table.remove(p.EquippedCompanions, index)
		end
	end, { "EquippedCompanions" })
	updatePetAttribute(player)
end

function CompanionService:Delete(player: Player, uid: any)
	if type(uid) ~= "string" or not limiter:Allow(player.UserId, "Equip") then
		return
	end
	Services.PlayerDataService:Update(player, function(p)
		local record = p.Companions[uid]
		if not record or record.Locked then
			return -- locked companions can't be deleted
		end
		local index = table.find(p.EquippedCompanions, uid)
		if index then
			table.remove(p.EquippedCompanions, index)
		end
		p.Companions[uid] = nil
	end, { "Companions", "EquippedCompanions" })
	updatePetAttribute(player)
end

-- Rarest-companion score for leaderboards.
function CompanionService:GetRarestScore(profile: any): number
	local best = 0
	for _, record in profile.Companions do
		local def = CompanionConfig.Companions[record.Id]
		local rarity = def and CompanionConfig.Rarities[def.Rarity]
		if rarity and rarity.Score > best then
			best = rarity.Score
		end
	end
	return best
end

function CompanionService:Init(services)
	Services = services
	hatchResultRemote = Remotes.GetEvent("Companions", "HatchResult")
	globalAnnounceRemote = Remotes.GetEvent("Companions", "GlobalHatchAnnounce")
end

function CompanionService:Start()
	Remotes.GetEvent("Companions", "Hatch").OnServerEvent:Connect(function(player, eggId)
		CompanionService:Hatch(player, eggId)
	end)
	Remotes.GetEvent("Companions", "Equip").OnServerEvent:Connect(function(player, uid)
		CompanionService:Equip(player, uid)
	end)
	Remotes.GetEvent("Companions", "Unequip").OnServerEvent:Connect(function(player, uid)
		CompanionService:Unequip(player, uid)
	end)
	Remotes.GetEvent("Companions", "Delete").OnServerEvent:Connect(function(player, uid)
		CompanionService:Delete(player, uid)
	end)

	Services.PlayerDataService.ProfileLoaded:Connect(function(player)
		updatePetAttribute(player)
	end)

	-- pet XP: periodic flush + final flush before the profile saves on leave
	-- (ProfileReleasing fires synchronously before saveProfile)
	task.spawn(function()
		while true do
			task.wait(XP_FLUSH_INTERVAL)
			for _, player in game:GetService("Players"):GetPlayers() do
				if Services.PlayerDataService:IsLoaded(player) then
					flushXp(player)
				end
			end
		end
	end)
	Services.PlayerDataService.ProfileReleasing:Connect(function(player)
		flushXp(player)
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		xpPending[player.UserId] = nil -- belt-and-braces (flush already nils it)
	end)
	-- periodic refresh catches trades and other indirect companion changes
	task.spawn(function()
		while true do
			task.wait(10)
			for _, player in game:GetService("Players"):GetPlayers() do
				if Services.PlayerDataService:IsLoaded(player) then
					updatePetAttribute(player)
				end
			end
		end
	end)

	-- Cross-server rare hatch announcements
	if GameConfig.Flags.GlobalHatchAnnouncements then
		pcall(function()
			MessagingService:SubscribeAsync(GLOBAL_HATCH_TOPIC, function(message)
				local data = message.Data
				if type(data) == "table" and data.PlayerName then
					globalAnnounceRemote:FireAllClients(data.PlayerName, data.CompanionId, data.Rarity)
				end
			end)
		end)
	end
end

return CompanionService
