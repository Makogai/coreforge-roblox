--!strict
-- TutorialService: advances the beginner tutorial from REAL server-observed
-- actions (never client claims). Completion pays BalanceConfig.TutorialReward.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TutorialConfig = require(Shared.config.TutorialConfig)
local BalanceConfig = require(Shared.config.BalanceConfig)
local Remotes = require(Shared.modules.Remotes)

local TutorialService = {}

local Services: any
local tutorialUpdateRemote: RemoteEvent

local function currentStepDef(profile: any)
	return TutorialConfig.Steps[profile.TutorialState.Step]
end

function TutorialService:ReportProgress(player: Player, objectiveType: string, amount: number)
	local profile = Services.PlayerDataService:Get(player)
	if not profile or profile.TutorialState.Completed then
		return
	end
	local stepDef = currentStepDef(profile)
	if not stepDef or stepDef.ObjectiveType ~= objectiveType then
		return
	end

	local completedAll = false
	Services.PlayerDataService:Update(player, function(p)
		p.TutorialState.Progress += amount
		if p.TutorialState.Progress >= stepDef.Target then
			p.TutorialState.Step += 1
			p.TutorialState.Progress = 0
			if p.TutorialState.Step > #TutorialConfig.Steps then
				p.TutorialState.Completed = true
				completedAll = true
			end
		end
	end, { "TutorialState" })

	local newState = Services.PlayerDataService:Get(player).TutorialState
	tutorialUpdateRemote:FireClient(player, newState.Step, newState.Completed)

	if completedAll then
		local reward = BalanceConfig.TutorialReward
		if reward.Coins then
			Services.PlayerDataService:AddCurrency(player, "Coins", reward.Coins)
		end
		if reward.Gems then
			Services.PlayerDataService:AddCurrency(player, "Gems", reward.Gems)
		end
		Services.NotifyService:Notify(player, "reward",
			`Tutorial complete! +{reward.Coins or 0} Coins, +{reward.Gems or 0} Gems`)
	end
end

function TutorialService:Init(services)
	Services = services
	tutorialUpdateRemote = Remotes.GetEvent("UI", "TutorialUpdate")
end

function TutorialService:Start()
	Services.PlayerDataService.ProfileLoaded:Connect(function(player, profile)
		tutorialUpdateRemote:FireClient(player, profile.TutorialState.Step, profile.TutorialState.Completed)
	end)
end

return TutorialService
