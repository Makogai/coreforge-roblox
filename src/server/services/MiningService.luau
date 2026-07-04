--!strict
-- MiningService: server-authoritative mining.
--   * Owns every node's live state (health, alive, respawn timers).
--   * Validates every hit: rate limit, zone access, distance, swing cooldown.
--   * Grants Energy through PlayerDataService only (client sends intents).
--   * Supports click/tap mining and optional proximity (stand-near) mining.
--   * Event nodes (mini-boss / storm surge) cycle active/inactive on timers.
--
-- Node state replicates via attributes on the node model:
--   Guid, NodeId, Health, MaxHealth, Alive  (clients render bars/effects from these)

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.config.GameConfig)
local NodeConfig = require(Shared.config.NodeConfig)
local ZoneConfig = require(Shared.config.ZoneConfig)
local FormulaUtil = require(Shared.modules.FormulaUtil)
local BoostUtil = require(Shared.modules.BoostUtil)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)

local MiningService = {}

type NodeState = {
	Guid: string,
	NodeId: string,
	ZoneId: string,
	Position: Vector3,
	Health: number,
	MaxHealth: number,
	Alive: boolean,
	Model: Instance?,
	IsEvent: boolean,
	EventActive: boolean,
}

local Services: any
local limiter = RateLimiter.new()
local nodes: { [string]: NodeState } = {}
local lastSwing: { [number]: number } = {} -- userId -> os.clock()
local proximityEnabled: { [number]: boolean } = {}
local rng = Random.new()

local mineResultRemote: RemoteEvent
local nodeUpdateRemote: RemoteEvent

-- ---------------------------------------------------------------------------
-- Node lifecycle
-- ---------------------------------------------------------------------------
local function effectiveMaxHealth(def, zoneDef): number
	return math.floor(def.Health * zoneDef.NodeHealthMult)
end

local function pushNodeAttributes(state: NodeState)
	local model = state.Model
	if model then
		model:SetAttribute("Health", state.Health)
		model:SetAttribute("MaxHealth", state.MaxHealth)
		model:SetAttribute("Alive", state.Alive)
	end
end

local function setNodeVisible(state: NodeState, visible: boolean)
	local model = state.Model
	if not model then
		return
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Transparency = visible and 0 or 1
		elseif descendant:IsA("PointLight") then
			descendant.Enabled = visible
		end
	end
	if model:IsA("BasePart") then
		model.Transparency = visible and 0 or 1
	end
end

local function spawnNode(nodeId: string, zoneId: string, position: Vector3): NodeState?
	local def = NodeConfig[nodeId]
	local zoneDef = ZoneConfig.Zones[zoneId]
	if not def or not zoneDef then
		return nil
	end
	local nodesFolder = Services.WorldService:GetNodesFolder(zoneId)
	if not nodesFolder then
		return nil
	end

	local guid = HttpService:GenerateGUID(false)
	local model = Services.WorldService:CreateNodeModel(nodeId, position, nodesFolder)
	local maxHealth = effectiveMaxHealth(def, zoneDef)

	local state: NodeState = {
		Guid = guid,
		NodeId = nodeId,
		ZoneId = zoneId,
		Position = position,
		Health = maxHealth,
		MaxHealth = maxHealth,
		Alive = true,
		Model = model,
		IsEvent = def.IsEventNode == true,
		EventActive = def.IsEventNode ~= true, -- event nodes start dormant
	}
	if model then
		model:SetAttribute("Guid", guid)
		model:SetAttribute("NodeId", nodeId)
		model:SetAttribute("ZoneId", zoneId)
	end
	nodes[guid] = state
	if state.IsEvent then
		state.Alive = false
		setNodeVisible(state, false)
	end
	pushNodeAttributes(state)
	return state
end

local function respawnNode(state: NodeState, delaySeconds: number)
	task.delay(delaySeconds, function()
		if not nodes[state.Guid] then
			return
		end
		state.Health = state.MaxHealth
		state.Alive = true
		setNodeVisible(state, true)
		pushNodeAttributes(state)
		nodeUpdateRemote:FireAllClients(state.Guid, { Alive = true, Health = state.Health })
	end)
end

-- ---------------------------------------------------------------------------
-- Hit processing
-- ---------------------------------------------------------------------------
local activateEventNode -- forward-declared (used by applyHit, defined below)

local function grantEnergy(player: Player, ctx, amount: number): number
	-- cap by backpack, honoring AutoSell pass
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return 0
	end
	local capacity = BoostUtil.BackpackCapacity(ctx)
	local space = capacity - profile.Energy
	if space <= 0 then
		if ctx.Passes.AutoSell then
			Services.EconomyService:AutoSell(player)
			profile = Services.PlayerDataService:Get(player)
			space = capacity - profile.Energy
		end
		if space <= 0 then
			return 0
		end
	end
	local granted = math.min(amount, space)
	if granted > 0 then
		Services.PlayerDataService:AddCurrency(player, "Energy", granted)
		Services.QuestService:ReportProgress(player, "MineEnergy", granted)
		Services.TutorialService:ReportProgress(player, "MineEnergy", granted)
		Services.CompanionService:AddEquippedXp(player, granted) -- in-memory only
	end
	return granted
end

local function applyHit(player: Player, state: NodeState, efficiency: number)
	local ctx = Services.BoostService:GetContext(player)
	if not ctx then
		return
	end
	local def = NodeConfig[state.NodeId]
	local zoneDef = ZoneConfig.Zones[state.ZoneId]

	local damage = math.max(1, math.floor(BoostUtil.MiningDamage(ctx) * efficiency))
	state.Health = math.max(0, state.Health - damage)

	local energyMult = BoostUtil.EnergyMultiplier(ctx)
	local perHit = math.floor(def.RewardPerHit * zoneDef.RewardMult * energyMult * efficiency)
	local gained = grantEnergy(player, ctx, math.max(perHit, efficiency >= 1 and 1 or 0))

	local destroyed = state.Health <= 0
	if destroyed then
		state.Alive = false
		setNodeVisible(state, false)

		-- destruction payout
		local reward = math.floor(def.Reward * zoneDef.RewardMult * energyMult)
		gained += grantEnergy(player, ctx, reward)

		local respawnIn = state.IsEvent and (def.EventCooldown or def.RespawnTime) or def.RespawnTime
		if state.IsEvent then
			-- event nodes go dormant; the event loop reactivates them
			state.EventActive = false
			pushNodeAttributes(state)
			nodeUpdateRemote:FireAllClients(state.Guid, { Alive = false })
			task.delay(respawnIn, function()
				activateEventNode(state)
			end)
		else
			respawnNode(state, respawnIn)
		end
	end

	pushNodeAttributes(state)
	mineResultRemote:FireClient(player, state.Guid, damage, gained, destroyed)
	if destroyed then
		nodeUpdateRemote:FireAllClients(state.Guid, { Alive = false })
	end
end

activateEventNode = function(state: NodeState)
	if not nodes[state.Guid] then
		return
	end
	local def = NodeConfig[state.NodeId]
	state.Health = state.MaxHealth
	state.Alive = true
	state.EventActive = true
	setNodeVisible(state, true)
	pushNodeAttributes(state)
	nodeUpdateRemote:FireAllClients(state.Guid, { Alive = true, Health = state.Health, EventStarted = true })

	-- auto-expire if not killed within the active window
	local duration = def.EventDurationActive or 120
	task.delay(duration, function()
		if nodes[state.Guid] and state.Alive and state.EventActive then
			state.Alive = false
			state.EventActive = false
			setNodeVisible(state, false)
			pushNodeAttributes(state)
			nodeUpdateRemote:FireAllClients(state.Guid, { Alive = false })
			task.delay(def.EventCooldown or 300, function()
				activateEventNode(state)
			end)
		end
	end)
end

local function validateHit(player: Player, nodeGuid: any): NodeState?
	if type(nodeGuid) ~= "string" then
		return nil
	end
	if not limiter:Allow(player.UserId, "MineHit") then
		return nil
	end
	local state = nodes[nodeGuid]
	if not state or not state.Alive then
		return nil
	end

	local profile = Services.PlayerDataService:Get(player)
	if not profile or not profile.UnlockedZones[state.ZoneId] then
		return nil
	end

	-- distance check
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	if (root.Position - state.Position).Magnitude > GameConfig.Mining.MaxHitDistance then
		return nil
	end

	-- swing cooldown (server clock; generous 10% tolerance for latency)
	local now = os.clock()
	local cooldown = math.max(GameConfig.Mining.MinSwingCooldown, GameConfig.Mining.BaseSwingCooldown)
	if now - (lastSwing[player.UserId] or 0) < cooldown * 0.9 then
		return nil
	end
	lastSwing[player.UserId] = now
	return state
end

-- ---------------------------------------------------------------------------
-- Service wiring
-- ---------------------------------------------------------------------------
function MiningService:Init(services)
	Services = services
	mineResultRemote = Remotes.GetEvent("Mining", "MineResult")
	nodeUpdateRemote = Remotes.GetEvent("Mining", "NodeUpdate")
end

function MiningService:Start()
	-- Populate every zone with nodes
	for _, zoneDef in ZoneConfig.Ordered do
		local spawns = Services.WorldService:GetNodeSpawns(zoneDef.Id)
		local regularSpawnCount = zoneDef.EventNodeId and (#spawns - 1) or #spawns
		for i = 1, regularSpawnCount do
			-- weighted node type pick per spawn point
			local pool = {}
			for _, nodeId in zoneDef.NodeIds do
				local def = NodeConfig[nodeId]
				if def and def.Weight > 0 then
					table.insert(pool, { Id = nodeId, Weight = def.Weight })
				end
			end
			if #pool > 0 then
				local pick = FormulaUtil.PickWeighted(pool, rng)
				spawnNode(pick.Id, zoneDef.Id, spawns[i])
			end
		end
		-- event node on its reserved spawn
		if zoneDef.EventNodeId and #spawns > 0 then
			local state = spawnNode(zoneDef.EventNodeId, zoneDef.Id, spawns[#spawns])
			if state then
				local def = NodeConfig[zoneDef.EventNodeId]
				task.delay(def.EventCooldown or 300, function()
					activateEventNode(state)
				end)
			end
		end
	end

	-- Click/tap mining
	Remotes.GetEvent("Mining", "RequestHit").OnServerEvent:Connect(function(player, nodeGuid)
		local state = validateHit(player, nodeGuid)
		if state then
			applyHit(player, state, 1)
		end
	end)

	-- Proximity mining toggle
	Remotes.GetEvent("Mining", "SetProximityMining").OnServerEvent:Connect(function(player, enabled)
		if GameConfig.Flags.ProximityMiningEnabled then
			proximityEnabled[player.UserId] = enabled == true
		end
	end)

	-- Proximity mining loop
	if GameConfig.Flags.ProximityMiningEnabled then
		task.spawn(function()
			while true do
				task.wait(GameConfig.Mining.ProximityTickRate)
				for _, player in Players:GetPlayers() do
					if proximityEnabled[player.UserId] then
						local character = player.Character
						local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
						local profile = Services.PlayerDataService:Get(player)
						if root and profile then
							-- nearest alive node in range, in an unlocked zone
							local best: NodeState?, bestDist = nil, GameConfig.Mining.ProximityRadius
							for _, state in nodes do
								if state.Alive and profile.UnlockedZones[state.ZoneId] then
									local dist = (root.Position - state.Position).Magnitude
									if dist < bestDist then
										best, bestDist = state, dist
									end
								end
							end
							if best then
								applyHit(player, best, GameConfig.Mining.ProximityEfficiency)
							end
						end
					end
				end
			end
		end)
	end

	Players.PlayerRemoving:Connect(function(player)
		lastSwing[player.UserId] = nil
		proximityEnabled[player.UserId] = nil
		limiter:ClearUser(player.UserId)
	end)
end

return MiningService
