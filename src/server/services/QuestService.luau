--!strict
-- QuestService: main quest chain, rotating dailies, repeatables AND achievements
-- (achievements are just Kind = "Achievement" quests with badge hooks).
--
-- Progress flows one way: gameplay services call ReportProgress with typed
-- objective events. The client only ever CLAIMS completed quests.

local BadgeService = game:GetService("BadgeService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local QuestConfig = require(Shared.config.QuestConfig)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)
local TimeUtil = require(Shared.modules.TimeUtil)

local QuestService = {}

local Services: any
local limiter = RateLimiter.new()
local questCompletedRemote: RemoteEvent
local dailyRng = Random.new()

-- ---------------------------------------------------------------------------
-- Reward granting (shared by quests, dailies, achievements, tutorial)
-- ---------------------------------------------------------------------------
function QuestService:GrantReward(player: Player, reward: any)
	if reward.Coins then
		Services.PlayerDataService:AddCurrency(player, "Coins", reward.Coins)
	end
	if reward.Gems then
		Services.PlayerDataService:AddCurrency(player, "Gems", reward.Gems)
	end
	if reward.CoreShards then
		Services.PlayerDataService:AddCurrency(player, "CoreShards", reward.CoreShards)
	end
	if reward.EventTokens then
		Services.PlayerDataService:AddCurrency(player, "EventTokens", reward.EventTokens)
	end
	if reward.BoostId then
		Services.BoostService:GrantBoost(player, reward.BoostId)
	end
	if reward.EggId then
		Services.CompanionService:GrantFreeHatch(player, reward.EggId)
	end
end

-- ---------------------------------------------------------------------------
-- Daily quest rolling
-- ---------------------------------------------------------------------------
local function dailyPool(): { string }
	local pool = {}
	for id, def in QuestConfig.Quests do
		if def.Kind == "Daily" then
			table.insert(pool, id)
		end
	end
	table.sort(pool) -- deterministic order before shuffle
	return pool
end

local function rollDailies(player: Player)
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end
	local todayKey = TimeUtil.UTCDateKey(TimeUtil.Now())
	if profile.Quests.DailyDate == todayKey then
		return
	end

	local count = QuestConfig.DailyQuestCount
	if Services.MonetizationService:HasCoreClub(player) then
		count += QuestConfig.CoreClubExtraDailyQuest
	end

	local pool = dailyPool()
	-- Fisher-Yates shuffle
	for i = #pool, 2, -1 do
		local j = dailyRng:NextInteger(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end

	Services.PlayerDataService:Update(player, function(p)
		p.Quests.DailyDate = todayKey
		p.Quests.Daily = {}
		for i = 1, math.min(count, #pool) do
			p.Quests.Daily[pool[i]] = { Id = pool[i], Progress = 0, Claimed = false, Completed = false }
		end
	end, { "Quests" })
end

-- ---------------------------------------------------------------------------
-- Progress reporting (called by gameplay services -- NEVER from remotes)
-- ---------------------------------------------------------------------------
local function bumpQuest(player: Player, questTable: { [string]: any }, def: any, amount: number, param: string?): boolean
	local entry = questTable[def.Id]
	if not entry or entry.Completed then
		return false
	end
	if def.Param and def.Param ~= param then
		return false
	end
	entry.Progress = math.min(entry.Progress + amount, def.Target)
	if entry.Progress >= def.Target then
		entry.Completed = true
		return true
	end
	return false
end

function QuestService:ReportProgress(player: Player, objectiveType: string, amount: number, param: string?)
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end
	local anyCompleted = false

	-- Active main/repeatable quests
	for questId, entry in profile.Quests.Active do
		local def = QuestConfig.Quests[questId]
		if def and def.ObjectiveType == objectiveType then
			if bumpQuest(player, profile.Quests.Active, def, amount, param) then
				anyCompleted = true
				questCompletedRemote:FireClient(player, questId)
			end
		end
	end

	-- Dailies
	for questId, entry in profile.Quests.Daily do
		local def = QuestConfig.Quests[questId]
		if def and def.ObjectiveType == objectiveType then
			if bumpQuest(player, profile.Quests.Daily, def, amount, param) then
				anyCompleted = true
				questCompletedRemote:FireClient(player, questId)
			end
		end
	end

	-- Achievements: auto-grant when threshold crossed (tracked off Stats and
	-- lifetime fields rather than per-quest progress rows).
	QuestService:_checkAchievements(player, objectiveType, param)

	-- mark dirty + replicate
	Services.PlayerDataService:Update(player, function() end, { "Quests" })
	if anyCompleted then
		Services.NotifyService:Notify(player, "success", "Quest complete! Claim your reward.")
	end
end

function QuestService:_checkAchievements(player: Player, objectiveType: string, param: string?)
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end
	for id, def in QuestConfig.Quests do
		if def.Kind ~= "Achievement" or profile.Achievements[id] then
			continue
		end
		if def.ObjectiveType ~= objectiveType then
			continue
		end
		if def.Param and def.Param ~= param then
			continue
		end

		-- threshold source per objective type
		local value: number
		if objectiveType == "MineEnergy" then
			value = profile.LifetimeEnergy
		elseif objectiveType == "EarnCoins" then
			value = profile.LifetimeCoins
		elseif objectiveType == "Hatch" or objectiveType == "HatchRarity" then
			value = def.Param and 1 or (profile.Stats.HatchCount or 0) -- rarity achievements fire on event
		elseif objectiveType == "Ascend" then
			value = profile.AscensionCount
		else
			value = profile.Stats[objectiveType] or 0
		end

		if value >= def.Target then
			Services.PlayerDataService:Update(player, function(p)
				p.Achievements[id] = true
			end, { "Achievements" })
			QuestService:GrantReward(player, def.Reward)
			Services.NotifyService:Notify(player, "reward", `Achievement unlocked: {def.DisplayName}!`)
			-- Badge hook -- awards only when a real BadgeId is configured
			if def.BadgeId and def.BadgeId > 0 then
				pcall(function()
					BadgeService:AwardBadge(player.UserId, def.BadgeId :: number)
				end)
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Claiming (client-initiated, server-validated)
-- ---------------------------------------------------------------------------
function QuestService:ClaimQuest(player: Player, questId: any)
	if type(questId) ~= "string" or not limiter:Allow(player.UserId, "QuestClaim") then
		return
	end
	local profile = Services.PlayerDataService:Get(player)
	local def = QuestConfig.Quests[questId]
	if not profile or not def then
		return
	end

	local sourceTable = profile.Quests.Active[questId] and profile.Quests.Active
		or (profile.Quests.Daily[questId] and profile.Quests.Daily)
	if not sourceTable then
		return
	end
	local entry = sourceTable[questId]
	if not entry.Completed or entry.Claimed then
		return
	end

	Services.PlayerDataService:Update(player, function(p)
		local tbl = p.Quests.Active[questId] and p.Quests.Active or p.Quests.Daily
		local e = tbl[questId]
		e.Claimed = true
		if def.Kind == "Main" then
			p.Quests.Active[questId] = nil
			p.Quests.Completed[questId] = true
			-- advance the chain
			if def.NextQuestId and QuestConfig.Quests[def.NextQuestId] then
				p.Quests.Active[def.NextQuestId] = {
					Id = def.NextQuestId, Progress = 0, Claimed = false, Completed = false,
				}
			end
		elseif def.Kind == "Repeatable" then
			-- reset for another lap
			p.Quests.Active[questId] = { Id = questId, Progress = 0, Claimed = false, Completed = false }
		end
	end, { "Quests" })

	QuestService:GrantReward(player, def.Reward)
	Services.NotifyService:Notify(player, "reward", `Reward claimed: {def.DisplayName}`)
end

function QuestService:Init(services)
	Services = services
	questCompletedRemote = Remotes.GetEvent("Quests", "QuestCompleted")
end

function QuestService:Start()
	Remotes.GetEvent("Quests", "ClaimQuest").OnServerEvent:Connect(function(player, questId)
		QuestService:ClaimQuest(player, questId)
	end)

	Services.PlayerDataService.ProfileLoaded:Connect(function(player)
		rollDailies(player)
		-- ensure the repeatable quest is always active
		Services.PlayerDataService:Update(player, function(p)
			if not p.Quests.Active.Repeat_Mine10k and QuestConfig.Quests.Repeat_Mine10k then
				p.Quests.Active.Repeat_Mine10k = { Id = "Repeat_Mine10k", Progress = 0, Claimed = false, Completed = false }
			end
		end, { "Quests" })
	end)

	-- Re-roll dailies at UTC midnight for online players
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in game:GetService("Players"):GetPlayers() do
				if Services.PlayerDataService:IsLoaded(player) then
					rollDailies(player)
				end
			end
		end
	end)
end

return QuestService
