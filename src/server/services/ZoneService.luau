--!strict
-- ZoneService: zone unlocking + teleportation, all server-validated.
-- Unlock requirements (coins / quest / ascension level) come from ZoneConfig.
-- Zone portals (ProximityPrompts built by WorldService) route here too.

local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ZoneConfig = require(Shared.config.ZoneConfig)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)

local ZoneService = {}

local Services: any
local limiter = RateLimiter.new()
local zoneResultRemote: RemoteEvent

-- Returns (canUnlock, reason)
function ZoneService:CanUnlock(player: Player, zoneId: string): (boolean, string?)
	local def = ZoneConfig.Zones[zoneId]
	if not def then
		return false, "Unknown zone"
	end
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return false, "Data not loaded"
	end
	if profile.UnlockedZones[zoneId] then
		return false, "Already unlocked"
	end
	local unlock = def.Unlock
	if not unlock then
		return true, nil
	end
	if unlock.QuestId and not profile.Quests.Completed[unlock.QuestId] then
		return false, "Complete the required quest first!"
	end
	if unlock.AscensionLevel and profile.AscensionCount < unlock.AscensionLevel then
		return false, `Requires Ascension {unlock.AscensionLevel}`
	end
	if unlock.Coins and profile.Coins < unlock.Coins then
		return false, "Not enough Coins"
	end
	return true, nil
end

function ZoneService:UnlockZone(player: Player, zoneId: any)
	if type(zoneId) ~= "string" then
		return
	end
	if not limiter:Allow(player.UserId, "ZoneAction") then
		return
	end
	local ok, reason = self:CanUnlock(player, zoneId)
	if not ok then
		zoneResultRemote:FireClient(player, zoneId, false, reason)
		return
	end
	local def = ZoneConfig.Zones[zoneId]
	Services.PlayerDataService:Update(player, function(profile)
		if def.Unlock and def.Unlock.Coins then
			profile.Coins -= def.Unlock.Coins
		end
		profile.UnlockedZones[zoneId] = true
	end, { "Coins", "UnlockedZones" })

	zoneResultRemote:FireClient(player, zoneId, true)
	Services.QuestService:ReportProgress(player, "UnlockZone", 1, zoneId)
	Services.TutorialService:ReportProgress(player, "UnlockZone", 1)
	Services.NotifyService:Notify(player, "success", `{def.DisplayName} unlocked!`)
end

function ZoneService:TeleportToZone(player: Player, zoneId: any, allowAutoUnlock: boolean?)
	if type(zoneId) ~= "string" then
		return
	end
	if not limiter:Allow(player.UserId, "ZoneAction") then
		return
	end
	local def = ZoneConfig.Zones[zoneId]
	local profile = Services.PlayerDataService:Get(player)
	if not def or not profile then
		return
	end
	if not profile.UnlockedZones[zoneId] then
		if allowAutoUnlock == false then
			-- gated portals never spend the player's coins from a prompt
			local _, reason = self:CanUnlock(player, zoneId)
			zoneResultRemote:FireClient(player, zoneId, false,
				reason or `Unlock {def.DisplayName} from the Islands menu!`)
			return
		end
		-- try to unlock in one step (open portal UX: hold prompt to unlock+travel)
		local ok = select(1, self:CanUnlock(player, zoneId))
		if ok then
			self:UnlockZone(player, zoneId)
			profile = Services.PlayerDataService:Get(player)
		end
		if not profile or not profile.UnlockedZones[zoneId] then
			zoneResultRemote:FireClient(player, zoneId, false, "Zone is locked")
			return
		end
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.CFrame = CFrame.new(Services.WorldService:GetSpawnPosition(zoneId))
	end
	Services.PlayerDataService:Update(player, function(p)
		p.CurrentZone = zoneId
	end, { "CurrentZone" })
end

function ZoneService:Init(services)
	Services = services
	zoneResultRemote = Remotes.GetEvent("Zones", "ZoneResult")
end

function ZoneService:Start()
	local Players = game:GetService("Players")

	-- Manual character spawning: only after profile + world are ready, always
	-- at the player's current island. Also handles respawn after death.
	Services.PlayerDataService.ProfileLoaded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
			local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
			task.wait(0.1)
			local profile = Services.PlayerDataService:Get(player)
			if root then
				root.CFrame = CFrame.new(Services.WorldService:GetSpawnPosition(
					profile and profile.CurrentZone or ZoneConfig.DefaultZone))
			end
			if humanoid then
				humanoid.Died:Connect(function()
					task.delay(3, function()
						if player.Parent then
							player:LoadCharacter()
						end
					end)
				end)
			end
		end)
		player:LoadCharacter()
	end)

	-- Fall recovery: anyone below the islands gets teleported back.
	task.spawn(function()
		while true do
			task.wait(2)
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and root.Position.Y < 0 then
					local profile = Services.PlayerDataService:Get(player)
					root.AssemblyLinearVelocity = Vector3.zero
					root.CFrame = CFrame.new(Services.WorldService:GetSpawnPosition(
						profile and profile.CurrentZone or ZoneConfig.DefaultZone))
				end
			end
		end
	end)

	Remotes.GetEvent("Zones", "UnlockZone").OnServerEvent:Connect(function(player, zoneId)
		ZoneService:UnlockZone(player, zoneId)
	end)
	Remotes.GetEvent("Zones", "TeleportToZone").OnServerEvent:Connect(function(player, zoneId)
		ZoneService:TeleportToZone(player, zoneId)
	end)

	-- Zone portals in the world
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		local station = prompt.Parent :: Instance?
		while station and station:GetAttribute("StationType") == nil do
			station = station.Parent
		end
		local stationType = station and station:GetAttribute("StationType")
		if stationType == "ZonePortal" then
			local target = station and station:GetAttribute("TargetZone")
			if type(target) == "string" then
				ZoneService:TeleportToZone(player, target)
			end
		elseif stationType == "ZonePortalGate" then
			-- gated: teleport only if already unlocked (never auto-spend)
			local target = station and station:GetAttribute("TargetZone")
			if type(target) == "string" then
				ZoneService:TeleportToZone(player, target, false)
			end
		end
	end)
end

return ZoneService
