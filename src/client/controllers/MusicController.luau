--!strict
-- MusicController: loops through AssetConfig.Music.Tracks as 2D background music.
-- Empty track list = silent (nothing plays until ids are pasted). Advances to
-- the next track when one ends; SetEnabled() lets Settings mute/unmute it.

local SoundService = game:GetService("SoundService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AssetConfig = require(Shared.config.AssetConfig)

local MusicController = {}

local sound: Sound? = nil
local trackIndex = 0
local enabled = true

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

function MusicController:SetEnabled(on: boolean)
	enabled = on
	if not sound then
		return
	end
	if on then
		if sound.SoundId == "" then
			playNext()
		else
			sound:Resume()
		end
	else
		sound:Pause()
	end
end

function MusicController:Init() end

function MusicController:Start()
	local music = (AssetConfig :: any).Music
	local s = Instance.new("Sound")
	s.Name = "BackgroundMusic"
	s.Volume = (music and music.Volume) or 0.35
	s.Looped = false -- advance manually so multiple tracks cycle
	s.Parent = SoundService
	s.Ended:Connect(playNext)
	sound = s
	playNext()
end

return MusicController
