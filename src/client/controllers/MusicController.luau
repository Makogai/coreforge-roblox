--!strict
-- MusicController: loops through AssetConfig.Music.Tracks as 2D background music
-- and also exposes a fallback one-shot SFX API. This controller is known to load
-- in-game, so SFX can still work even if the dedicated SoundController has not
-- synced into Studio yet.
-- Empty track list = silent (nothing plays until ids are pasted). Advances to
-- the next track when one ends; SetEnabled() lets Settings mute/unmute it.

local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AssetConfig = require(Shared.config.AssetConfig)

local MusicController = {}

local Controllers: any
local localPlayer = Players.LocalPlayer
local sound: Sound? = nil
local trackIndex = 0
local enabled = true
local sfxEnabled = true
local musicBaseVolume = 0.35
local musicVolume = 1
local sfxVolume = 1
local sfxTemplates: { [string]: Sound } = {}
local started = false

local function normalizeSoundId(id: string): string
	if string.find(id, "rbxassetid://", 1, true) then
		return id
	end
	return "rbxassetid://" .. id
end

local function validSoundId(id: any): boolean
	return type(id) == "string" and id ~= "" and id ~= "rbxassetid://0"
end

local function sfxAllowed(): boolean
	local settings = Controllers and Controllers.DataController and Controllers.DataController:Get("Settings")
	return sfxEnabled and not (settings and settings.SFX == false)
end

local function validTracks(): { string }
	local out = {}
	local music = (AssetConfig :: any).Music
	if music and type(music.Tracks) == "table" then
		for _, id in music.Tracks do
			if type(id) == "string" and id ~= "" and id ~= "rbxassetid://0" then
				table.insert(out, id)
			end
		end
	end
	return out
end

local function buildSfxTemplates()
	if next(sfxTemplates) ~= nil then
		return
	end
	for key, spec in (AssetConfig.Sounds :: any) do
		if spec and validSoundId(spec.Id) then
			local template = Instance.new("Sound")
			template.Name = key .. "Template"
			template.SoundId = normalizeSoundId(spec.Id)
			template.Volume = 0
			template.PlaybackSpeed = spec.PlaybackSpeed or 1
			template.Parent = SoundService
			sfxTemplates[key] = template
		end
	end
	task.spawn(function()
		local preloadList = {}
		for _, template in sfxTemplates do
			table.insert(preloadList, template)
		end
		if #preloadList > 0 then
			local ok, err = pcall(ContentProvider.PreloadAsync, ContentProvider, preloadList)
			if not ok then
				warn(`[MusicController] SFX preload failed: {err}`)
			end
		end
	end)
end

local function attachClickSound(instance: Instance)
	if not instance:IsA("GuiButton") then
		return
	end
	if instance:GetAttribute("CoreForgeClickSound") then
		return
	end
	instance:SetAttribute("CoreForgeClickSound", true)
	instance.Activated:Connect(function()
		MusicController:Play("UIClick")
	end)
end

local function playNext()
	if not enabled or not sound then
		return
	end
	local tracks = validTracks()
	if #tracks == 0 then
		return
	end
	trackIndex = (trackIndex % #tracks) + 1
	sound.SoundId = tracks[trackIndex]
	sound:Play()
end

local function applyAudioSettings(settings: any)
	MusicController:SetEnabled(not (settings and settings.Music == false))
	MusicController:SetSfxEnabled(not (settings and settings.SFX == false))
	MusicController:SetVolume(if settings and type(settings.MusicVolume) == "number" then settings.MusicVolume else 1)
	MusicController:SetSfxVolume(if settings and type(settings.SFXVolume) == "number" then settings.SFXVolume else 1)
end

function MusicController:SetEnabled(on: boolean)
	enabled = on
	if not sound then
		return
	end
	if on then
		sound.Volume = musicBaseVolume * musicVolume
		if sound.SoundId == "" then
			playNext()
		else
			sound:Resume()
		end
	else
		sound:Pause()
	end
end

function MusicController:SetSfxEnabled(on: boolean)
	sfxEnabled = on
end

function MusicController:SetVolume(value: number)
	musicVolume = math.clamp(value, 0, 1)
	if sound then
		sound.Volume = musicBaseVolume * musicVolume
	end
end

function MusicController:SetSfxVolume(value: number)
	sfxVolume = math.clamp(value, 0, 1)
end

function MusicController:Play(key: string, volumeMultiplier: number?)
	if not sfxAllowed() then
		return
	end
	local spec = (AssetConfig.Sounds :: any)[key]
	if not spec then
		warn(`[MusicController] Missing SFX config for '{key}'`)
		return
	end
	if not validSoundId(spec.Id) then
		return
	end

	local template = sfxTemplates[key]
	local sfx = if template then template:Clone() else Instance.new("Sound")
	sfx.Name = key
	sfx.SoundId = normalizeSoundId(spec.Id)
	sfx.Volume = math.clamp((spec.Volume or 0.5) * sfxVolume * (volumeMultiplier or 1), 0, 10)
	sfx.PlaybackSpeed = spec.PlaybackSpeed or 1
	sfx.Parent = SoundService
	sfx:Play()
	task.delay(2, function()
		if sfx.Parent and not sfx.IsLoaded then
			warn(`[MusicController] SFX '{key}' did not load: {sfx.SoundId}`)
		end
	end)
	Debris:AddItem(sfx, spec.Lifetime or 10)
end

function MusicController:PlayAt(key: string, _position: Vector3, volumeMultiplier: number?)
	MusicController:Play(key, volumeMultiplier)
end

function MusicController:Init(controllers)
	Controllers = controllers
end

function MusicController:Start()
	if started then
		return
	end
	started = true
	local music = (AssetConfig :: any).Music
	musicBaseVolume = (music and music.Volume) or 0.35
	buildSfxTemplates()
	for _, child in SoundService:GetChildren() do
		if child:IsA("Sound") and child.Name == "BackgroundMusic" then
			child:Stop()
			child:Destroy()
		end
	end
	local s = Instance.new("Sound")
	s.Name = "BackgroundMusic"
	s.Volume = musicBaseVolume * musicVolume
	s.Looped = false -- advance manually so multiple tracks cycle
	s.Parent = SoundService
	s.Ended:Connect(playNext)
	sound = s
	if Controllers and Controllers.DataController then
		local settings = Controllers.DataController:Get("Settings") or {}
		applyAudioSettings(settings)
		Controllers.DataController.Loaded:Connect(function()
			applyAudioSettings(Controllers.DataController:Get("Settings") or {})
		end)
		Controllers.DataController.Changed:Connect(function(key: string, value: any)
			if key == "Settings" then
				applyAudioSettings(value)
			end
		end)
	end
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	for _, descendant in playerGui:GetDescendants() do
		attachClickSound(descendant)
	end
	playerGui.DescendantAdded:Connect(attachClickSound)
	playNext()
end

return MusicController
