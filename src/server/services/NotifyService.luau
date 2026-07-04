--!strict
-- NotifyService: tiny helper for server -> client toasts and floating text.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.modules.Remotes)

local NotifyService = {}

local notifyRemote: RemoteEvent
local floatingTextRemote: RemoteEvent

-- kind: "info" | "success" | "error" | "reward"
function NotifyService:Notify(player: Player, kind: string, message: string)
	notifyRemote:FireClient(player, kind, message)
end

function NotifyService:NotifyAll(kind: string, message: string)
	notifyRemote:FireAllClients(kind, message)
end

function NotifyService:FloatingText(player: Player, worldPos: Vector3, text: string, colorName: string)
	floatingTextRemote:FireClient(player, worldPos, text, colorName)
end

function NotifyService:Init()
	notifyRemote = Remotes.GetEvent("UI", "Notify")
	floatingTextRemote = Remotes.GetEvent("UI", "FloatingText")
end

return NotifyService
