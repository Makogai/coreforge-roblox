--!strict
-- SoundController: centralized one-shot SFX playback from AssetConfig.Sounds.
-- Paste sound asset ids in src/shared/config/AssetConfig.luau under Sounds.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AssetConfig = require(Shared.config.AssetConfig)

local SoundController = {}

local Controllers: any
local localPlayer = Players.LocalPlayer
local enabled = true

local function isValidId(id: any): boolean
	return type(id) == "string" and id ~= "" and id ~= "rbxassetid://0"
end

local function normalizeSoundId(id: string): string
	if string.find(id, "rbxassetid://", 1, true) then
		return id
	end
	return "rbxassetid://" .. id
end

local function currentSfxEnabled(): boolean
	local settings = Controllers and Controllers.DataController and Controllers.DataController:Get("Settings")
	return not (settings and settings.SFX == false)
end

local function watchLoad(key: string, sound: Sound)
	task.delay(2, function()
		if sound.Parent and not sound.IsLoaded then
			warn(`[SoundController] Sound '{key}' has not loaded yet: {sound.SoundId}. Check audio permissions and asset id.`)
		end
	end)
	sound.Loaded:Connect(function()
		if sound.Parent and not sound.Playing and sound.TimePosition == 0 then
			sound:Play()
		end
	end)
end

function SoundController:SetEnabled(on: boolean)
	enabled = on
end

function SoundController:SetSfxEnabled(on: boolean)
	enabled = on
end

function SoundController:Play(key: string, volumeMultiplier: number?)
	if not enabled or not currentSfxEnabled() then
		return
	end
	local spec = (AssetConfig.Sounds :: any)[key]
	if not spec then
		warn(`[SoundController] Missing sound config for '{key}'`)
		return
	end
	if not isValidId(spec.Id) then
		return
	end

	local sound = Instance.new("Sound")
	sound.Name = key
	sound.SoundId = normalizeSoundId(spec.Id)
	sound.Volume = (spec.Volume or 0.5) * (volumeMultiplier or 1)
	sound.PlaybackSpeed = spec.PlaybackSpeed or 1
	sound.Parent = SoundService
	sound:Play()
	watchLoad(key, sound)
	Debris:AddItem(sound, spec.Lifetime or 10)
end

function SoundController:PlayAt(key: string, position: Vector3, volumeMultiplier: number?)
	if not enabled or not currentSfxEnabled() then
		return
	end
	local spec = (AssetConfig.Sounds :: any)[key]
	if not spec then
		warn(`[SoundController] Missing sound config for '{key}'`)
		return
	end
	if not isValidId(spec.Id) then
		return
	end

	if spec.Positional == false then
		SoundController:Play(key, volumeMultiplier)
		return
	end

	local holder = Instance.new("Part")
	holder.Name = key .. "Sound"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Position = position
	holder.Parent = workspace

	local sound = Instance.new("Sound")
	sound.Name = key
	sound.SoundId = normalizeSoundId(spec.Id)
	sound.Volume = (spec.Volume or 0.5) * (volumeMultiplier or 1)
	sound.PlaybackSpeed = spec.PlaybackSpeed or 1
	sound.RollOffMaxDistance = spec.RollOffMaxDistance or 80
	sound.Parent = holder
	sound:Play()
	watchLoad(key, sound)
	Debris:AddItem(holder, spec.Lifetime or 10)
end

function SoundController:Init(controllers)
	Controllers = controllers
end

function SoundController:Start()
	local settings = Controllers.DataController:Get("Settings") or {}
	enabled = settings.SFX ~= false
	Controllers.DataController.Changed:Connect(function(key: string, value: any)
		if key == "Settings" then
			enabled = not (value and value.SFX == false)
		end
	end)

	local function attachClickSound(instance: Instance)
		if not instance:IsA("GuiButton") or instance:GetAttribute("ClickSoundAttached") then
			return
		end
		instance:SetAttribute("ClickSoundAttached", true)
		instance.Activated:Connect(function()
			SoundController:Play("UIClick")
		end)
	end

	local playerGui = localPlayer:WaitForChild("PlayerGui")
	for _, descendant in playerGui:GetDescendants() do
		attachClickSound(descendant)
	end
	playerGui.DescendantAdded:Connect(attachClickSound)
end

return SoundController
