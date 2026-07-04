--!strict
-- Remotes: runtime accessor for remotes created by RemoteService.
-- Server: RemoteService calls Remotes.BuildAll() at startup.
-- Client: Remotes.Get("Mining", "RequestHit") waits for the instance.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RemoteNames = require(script.Parent.RemoteNames)

local Remotes = {}

local FOLDER_NAME = "Remotes"

-- Server-only: create every remote declared in RemoteNames.
function Remotes.BuildAll(): Folder
	assert(RunService:IsServer(), "Remotes.BuildAll is server-only")
	local root = ReplicatedStorage:FindFirstChild(FOLDER_NAME) :: Folder?
	if not root then
		root = Instance.new("Folder")
		root.Name = FOLDER_NAME
		root.Parent = ReplicatedStorage
	end
	for category, defs in RemoteNames do
		local catFolder = root:FindFirstChild(category) :: Folder?
		if not catFolder then
			catFolder = Instance.new("Folder")
			catFolder.Name = category
			catFolder.Parent = root
		end
		for _, def in defs do
			if not catFolder:FindFirstChild(def.Name) then
				local remote: Instance
				if def.Kind == "Function" then
					remote = Instance.new("RemoteFunction")
				else
					remote = Instance.new("RemoteEvent")
				end
				remote.Name = def.Name
				remote.Parent = catFolder
			end
		end
	end
	return root :: Folder
end

function Remotes.GetEvent(category: string, name: string): RemoteEvent
	local def = assert(RemoteNames[category] and RemoteNames[category][name], `Unknown remote {category}/{name}`)
	assert(def.Kind == "Event", `{category}/{name} is not a RemoteEvent`)
	local root = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	local catFolder = root:WaitForChild(category)
	return catFolder:WaitForChild(def.Name) :: RemoteEvent
end

function Remotes.GetFunction(category: string, name: string): RemoteFunction
	local def = assert(RemoteNames[category] and RemoteNames[category][name], `Unknown remote {category}/{name}`)
	assert(def.Kind == "Function", `{category}/{name} is not a RemoteFunction`)
	local root = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	local catFolder = root:WaitForChild(category)
	return catFolder:WaitForChild(def.Name) :: RemoteFunction
end

return Remotes
