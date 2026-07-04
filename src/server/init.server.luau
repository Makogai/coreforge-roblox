--!strict
-- Server bootstrap: builds remotes, then Init()s and Start()s every service.
--
-- Service contract:
--   Service:Init(servicesRegistry)?  -- wire dependencies, grab remotes
--   Service:Start()?                 -- connect events, spawn loops
-- Init runs for ALL services before any Start, so cross-references are safe.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.modules.Remotes)
local GameConfig = require(Shared.config.GameConfig)

print(`[CoreForge] Booting server -- {GameConfig.GameName}`)

-- Characters spawn manually AFTER the world is built and the profile is
-- loaded (ZoneService handles it) -- prevents spawning into the void.
game:GetService("Players").CharacterAutoLoads = false

-- 1. Remotes first: services grab them during Init.
Remotes.BuildAll()

-- 2. Collect services.
local servicesFolder = script:WaitForChild("services")
local Services: { [string]: any } = {}
for _, moduleScript in servicesFolder:GetChildren() do
	if moduleScript:IsA("ModuleScript") then
		Services[moduleScript.Name] = require(moduleScript)
	end
end

-- 3. Init in dependency-safe order (data + world first, then the rest).
local initOrder = {
	"PlayerDataService",
	"NotifyService",
	"WorldService",
	"SocialService",
	"MonetizationService",
	"BoostService",
	"QuestService",
	"TutorialService",
	"EconomyService",
	"MiningService",
	"UpgradeService",
	"PickaxeService",
	"ZoneService",
	"CompanionService",
	"DailyRewardService",
	"AscensionService",
	"GiftService",
	"TradeService",
	"LeaderboardService",
}

for _, name in initOrder do
	local service = Services[name]
	if service and service.Init then
		service:Init(Services)
	end
end
-- any service not in the explicit order still gets initialized
for name, service in Services do
	if not table.find(initOrder, name) and service.Init then
		service:Init(Services)
	end
end

-- 4. Start everything. PlayerDataService starts LAST so every service has
-- connected to ProfileLoaded before the first profile can load.
for _, name in initOrder do
	if name ~= "PlayerDataService" then
		local service = Services[name]
		if service and service.Start then
			service:Start()
		end
	end
end
for name, service in Services do
	if not table.find(initOrder, name) and service.Start then
		service:Start()
	end
end
Services.PlayerDataService:Start()

print("[CoreForge] Server ready.")
