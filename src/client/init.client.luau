--!strict
-- Client bootstrap: same contract as the server -- Init all, then Start all.
-- DataController and UIController init first (everything depends on them);
-- start order matters less because controllers subscribe to signals.

-- Loading screen: shown immediately, removed once data + character are ready.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local localPlayer = Players.LocalPlayer

local loadingGui = Instance.new("ScreenGui")
loadingGui.Name = "LoadingScreen"
loadingGui.IgnoreGuiInset = true
loadingGui.DisplayOrder = 1000
loadingGui.ResetOnSpawn = false
local loadingFrame = Instance.new("Frame")
loadingFrame.Size = UDim2.fromScale(1, 1)
loadingFrame.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
loadingFrame.Parent = loadingGui
local loadingTitle = Instance.new("TextLabel")
loadingTitle.BackgroundTransparency = 1
loadingTitle.Size = UDim2.new(1, 0, 0, 50)
loadingTitle.Position = UDim2.new(0, 0, 0.42, 0)
loadingTitle.Font = Enum.Font.GothamBold
loadingTitle.Text = "CoreForge: Infinite Isles"
loadingTitle.TextSize = 34
loadingTitle.TextColor3 = Color3.fromRGB(240, 243, 250)
loadingTitle.Parent = loadingFrame
local loadingStatus = loadingTitle:Clone()
loadingStatus.Position = UDim2.new(0, 0, 0.52, 0)
loadingStatus.Text = "Forging the isles..."
loadingStatus.TextSize = 18
loadingStatus.TextColor3 = Color3.fromRGB(140, 160, 200)
loadingStatus.Parent = loadingFrame
loadingGui.Parent = localPlayer:WaitForChild("PlayerGui")

local function dismissLoading()
	if not loadingGui.Parent then
		return
	end
	loadingStatus.Text = "Ready!"
	local tween = TweenService:Create(loadingFrame, TweenInfo.new(0.6), { BackgroundTransparency = 1 })
	TweenService:Create(loadingTitle, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
	TweenService:Create(loadingStatus, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
	tween:Play()
	tween.Completed:Wait()
	loadingGui:Destroy()
end

local controllersFolder = script:WaitForChild("controllers")

local Controllers: { [string]: any } = {}
for _, moduleScript in controllersFolder:GetChildren() do
	if moduleScript:IsA("ModuleScript") then
		Controllers[moduleScript.Name] = require(moduleScript)
	end
end
if Controllers.MusicController then
	Controllers.SoundController = Controllers.MusicController
end

-- HUDController MUST be last: it reads the complete panel registry (built by
-- every controller below calling UIController:RegisterPanel) to construct
-- the nav rail and utility bar. TooltipController must exist before it since
-- HUDController wires boost tooltips through it.
local initOrder = {
	"DataController",
	"UIController",
	"TooltipController",
	"NotificationController",
	"MusicController",
	"MiningController",
	"UpgradeController",
	"PickaxeShopController", -- prompt-opened Pickaxe Smith (no rail button)
	"ShopController",
	"CompanionController",
	"QuestController",
	"ZoneController",
	"RanksController", -- takes Trade's rail slot (trading is dormant)
	"TradeController",
	"GiftController",
	"LeaderboardController",
	"SettingsController",
	"MailController",
	"ChangelogController",
	"TutorialController",
	"HUDController",
}

for _, name in initOrder do
	local controller = Controllers[name]
	if controller and controller.Init then
		controller:Init(Controllers)
	end
end
for name, controller in Controllers do
	if not table.find(initOrder, name) and controller.Init then
		controller:Init(Controllers)
	end
end

for _, name in initOrder do
	local controller = Controllers[name]
	if controller and controller.Start then
		controller:Start()
	end
end
for name, controller in Controllers do
	if not table.find(initOrder, name) and controller.Start then
		controller:Start()
	end
end

-- Dismiss the loading screen when profile data has arrived AND the character
-- has spawned (server spawns it at the right island). 20s failsafe.
task.spawn(function()
	local Data = Controllers.DataController
	if not Data:IsLoaded() then
		Data.Loaded:Wait()
	end
	loadingStatus.Text = "Spawning..."
	if not localPlayer.Character then
		localPlayer.CharacterAdded:Wait()
	end
	task.wait(0.3)
	dismissLoading()
end)
task.delay(20, dismissLoading) -- failsafe: never trap the player on the loader

print("[CoreForge] Client ready.")
