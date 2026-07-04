--!strict
-- DataController: read-only client replica of the player's profile.
-- Receives the full snapshot on join and per-key deltas afterwards.
-- Everything else on the client reads through here and subscribes to Changed.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.modules.Remotes)
local Signal = require(Shared.modules.Signal)

local DataController = {
	Loaded = Signal.new() :: any, -- fired once when the snapshot arrives
	Changed = Signal.new() :: any, -- (key, newValue) on every delta
	Passes = {} :: { [string]: boolean }, -- owned game passes (server-pushed)
	PassesChanged = Signal.new() :: any,
}

local data: any = nil

function DataController:Get(key: string?): any
	if key == nil then
		return data
	end
	return data and data[key]
end

function DataController:IsLoaded(): boolean
	return data ~= nil
end

-- Convenience: yields until data exists.
function DataController:WaitForData(): any
	if data then
		return data
	end
	self.Loaded:Wait()
	return data
end

function DataController:Init()
	Remotes.GetEvent("UI", "DataSnapshot").OnClientEvent:Connect(function(snapshot)
		local firstLoad = data == nil
		data = snapshot
		if firstLoad then
			DataController.Loaded:Fire()
		end
		for key, value in snapshot do
			DataController.Changed:Fire(key, value)
		end
	end)

	Remotes.GetEvent("UI", "DataChanged").OnClientEvent:Connect(function(key, value)
		if data then
			data[key] = value
			DataController.Changed:Fire(key, value)
		end
	end)

	Remotes.GetEvent("Monetization", "PassesUpdated").OnClientEvent:Connect(function(owned)
		DataController.Passes = owned or {}
		DataController.PassesChanged:Fire(DataController.Passes)
	end)
end

return DataController
