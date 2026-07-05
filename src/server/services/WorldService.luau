--!strict
-- WorldService: builds the physical world from ZoneConfig + AssetConfig.
-- Everything is a swappable placeholder: drop real models into
-- ReplicatedStorage/Assets/... and they replace the primitives automatically.
--
-- Structure created:
--   Workspace/World/Zones/<ZoneId>/
--     Island (BasePart)
--     Stations/ (SellStation, UpgradeNPC, Egg, AscensionPortal, ZonePortal)
--     Nodes/   (populated by MiningService)
--
-- Interactive parts carry attributes the client/services key off:
--   StationType: "Sell" | "Upgrade" | "Egg" | "AscensionPortal" | "ZonePortal"
--   ZoneId, EggId, TargetZone

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ZoneConfig = require(Shared.config.ZoneConfig)
local AssetConfig = require(Shared.config.AssetConfig)
local EggConfig = require(Shared.config.EggConfig)
local AssetResolver = require(Shared.modules.AssetResolver)

local WorldService = {}

local zoneFolders: { [string]: Folder } = {}
local nodeSpawnPoints: { [string]: { Vector3 } } = {} -- zoneId -> positions
local playerSpawnOverrides: { [string]: Vector3 } = {} -- zoneId -> PlayerSpawn marker pos

local function topOf(zoneDef): number
	return zoneDef.Origin.Y + zoneDef.IslandSize.Y / 2
end

local function makePrompt(parent: BasePart, actionText: string, objectText: string, holdDuration: number): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = holdDuration
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

local function primaryPart(instance: Instance): BasePart
	if instance:IsA("BasePart") then
		return instance
	end
	local model = instance :: Model
	return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart") :: BasePart
end

local function buildStation(assetKey: string, position: Vector3, attrs: { [string]: any }, parent: Instance): Instance?
	local entry = (AssetConfig.Stations :: any)[assetKey]
	local instance = AssetResolver.Resolve(entry)
	if not instance then
		return nil
	end
	instance.Name = assetKey
	AssetResolver.PlaceAt(instance, position)
	for k, v in attrs do
		instance:SetAttribute(k, v)
	end
	instance.Parent = parent
	local part = primaryPart(instance)
	if part then
		part.CanCollide = false
	end
	return instance
end

local function buildZone(zoneDef, zonesRoot: Folder)
	local zoneFolder = Instance.new("Folder")
	zoneFolder.Name = zoneDef.Id
	zoneFolder.Parent = zonesRoot
	zoneFolders[zoneDef.Id] = zoneFolder

	-- Island platform (replaced by Assets/Zones/<id> model if present)
	local islandEntry = (AssetConfig.Zones :: any)[zoneDef.Id]
	local islandModel = islandEntry and AssetResolver.Resolve(islandEntry)
	if islandModel then
		islandModel.Name = "Island"
		AssetResolver.PlaceAt(islandModel, zoneDef.Origin - Vector3.new(0, zoneDef.IslandSize.Y / 2, 0))
		islandModel.Parent = zoneFolder
	else
		local island = Instance.new("Part")
		island.Name = "Island"
		island.Anchored = true
		island.Size = zoneDef.IslandSize
		island.Position = zoneDef.Origin
		island.Color = zoneDef.ThemeColor
		island.Material = Enum.Material.Grass
		island.TopSurface = Enum.SurfaceType.Smooth
		island.Parent = zoneFolder

		-- simple floating-island underside for the silhouette
		local under = Instance.new("Part")
		under.Name = "IslandBase"
		under.Anchored = true
		under.Shape = Enum.PartType.Ball
		under.Size = Vector3.new(zoneDef.IslandSize.X * 0.7, zoneDef.IslandSize.X * 0.35, zoneDef.IslandSize.Z * 0.7)
		under.Position = zoneDef.Origin - Vector3.new(0, zoneDef.IslandSize.X * 0.16, 0)
		under.Color = zoneDef.ThemeColor:Lerp(Color3.new(0.2, 0.15, 0.1), 0.6)
		under.Material = Enum.Material.Slate
		under.CanCollide = false
		under.Parent = zoneFolder
	end

	-- ===== Layout markers (visual editing!) ==================================
	-- Island model builders can place invisible-intent marker parts INSIDE
	-- their island model to control layout, no code needed:
	--   "SellStation" | "UpgradeNPC" | "AscensionPortal" | "Egg"
	--   "ZonePortalNext" | "ZonePortalBack"  -> station spawns at that part
	--   "NodeSpawn" (any number)             -> mining node spawn points
	--   "EventNodeSpawn"                     -> boss/event node location
	-- Markers are made invisible at runtime. No markers = default ring layout.
	local base = Vector3.new(zoneDef.Origin.X, topOf(zoneDef), zoneDef.Origin.Z)
	local markers: { [string]: BasePart } = {}
	local nodeMarkers: { Vector3 } = {}
	local MARKER_NAMES = {
		SellStation = true, UpgradeNPC = true, AscensionPortal = true,
		Egg = true, ZonePortalNext = true, ZonePortalBack = true, EventNodeSpawn = true,
		PlayerSpawn = true, ZonePortalGate = true, PickaxeStand = true,
	}
	if islandModel then
		for _, descendant in islandModel:GetDescendants() do
			if descendant:IsA("BasePart") then
				if descendant.Name == "NodeSpawn" then
					table.insert(nodeMarkers, descendant.Position)
					descendant.Transparency = 1
					descendant.CanCollide = false
					descendant.CanQuery = false
				elseif MARKER_NAMES[descendant.Name] then
					markers[descendant.Name] = descendant
					descendant.Transparency = 1
					descendant.CanCollide = false
					descendant.CanQuery = false
				end
			end
		end
	end
	local function stationPos(markerName: string, defaultOffset: Vector3): Vector3
		local marker = markers[markerName]
		return marker and marker.Position or base + defaultOffset
	end
	if markers.PlayerSpawn then
		playerSpawnOverrides[zoneDef.Id] = markers.PlayerSpawn.Position + Vector3.new(0, 3, 0)
	end

	-- Invisible perimeter walls so players can't walk/fall off the island
	local wallHeight = 60
	local wallY = topOf(zoneDef) + wallHeight / 2
	local wallSpecs = {
		{ Size = Vector3.new(zoneDef.IslandSize.X + 4, wallHeight, 2), Offset = Vector3.new(0, 0, zoneDef.IslandSize.Z / 2 + 1) },
		{ Size = Vector3.new(zoneDef.IslandSize.X + 4, wallHeight, 2), Offset = Vector3.new(0, 0, -zoneDef.IslandSize.Z / 2 - 1) },
		{ Size = Vector3.new(2, wallHeight, zoneDef.IslandSize.Z + 4), Offset = Vector3.new(zoneDef.IslandSize.X / 2 + 1, 0, 0) },
		{ Size = Vector3.new(2, wallHeight, zoneDef.IslandSize.Z + 4), Offset = Vector3.new(-zoneDef.IslandSize.X / 2 - 1, 0, 0) },
	}
	for i, spec in wallSpecs do
		local wall = Instance.new("Part")
		wall.Name = "Wall" .. i
		wall.Anchored = true
		wall.CanCollide = true
		wall.CanQuery = false -- don't block mining raycasts
		wall.Transparency = 1
		wall.Size = spec.Size
		wall.Position = Vector3.new(zoneDef.Origin.X, wallY, zoneDef.Origin.Z) + spec.Offset
		wall.Parent = zoneFolder
	end

	local stations = Instance.new("Folder")
	stations.Name = "Stations"
	stations.Parent = zoneFolder

	local nodesFolder = Instance.new("Folder")
	nodesFolder.Name = "Nodes"
	nodesFolder.Parent = zoneFolder

	-- Stations ---------------------------------------------------------------
	if zoneDef.HasSellStation then
		local station = buildStation("SellStation", stationPos("SellStation", Vector3.new(0, 0, -zoneDef.IslandSize.Z * 0.32)),
			{ StationType = "Sell", ZoneId = zoneDef.Id }, stations)
		if station then
			makePrompt(primaryPart(station), "Refine Energy", "Forge", 0.5)
		end
	end

	if zoneDef.HasUpgradeNPC then
		local npc = buildStation("UpgradeNPC", stationPos("UpgradeNPC", Vector3.new(zoneDef.IslandSize.X * 0.3, 0, -zoneDef.IslandSize.Z * 0.3)),
			{ StationType = "Upgrade", ZoneId = zoneDef.Id }, stations)
		if npc then
			makePrompt(primaryPart(npc), "Upgrades", "Forgemaster", 0)
		end
	end

	-- Pickaxe Smith: a PHYSICAL stand for buying/equipping/upgrading pickaxes
	-- (deliberately NOT on the menu rail -- players must walk to it). Built by
	-- default wherever the Upgrade NPC is (Starter Island), and placeable on
	-- any island via a `PickaxeStand` marker. See ZONES.md.
	if zoneDef.HasUpgradeNPC or markers.PickaxeStand then
		local stand = buildStation("PickaxeStand", stationPos("PickaxeStand", Vector3.new(zoneDef.IslandSize.X * 0.3, 0, zoneDef.IslandSize.Z * 0.05)),
			{ StationType = "Pickaxe", ZoneId = zoneDef.Id }, stations)
		if stand then
			makePrompt(primaryPart(stand), "Pickaxes", "Pickaxe Smith", 0)
		end
	end

	if zoneDef.EggId then
		local eggDef = EggConfig.Eggs[zoneDef.EggId]
		local entry = (AssetConfig.Eggs :: any)[zoneDef.EggId]
		local egg = AssetResolver.Resolve(entry)
		if egg then
			egg.Name = zoneDef.EggId
			AssetResolver.PlaceAt(egg, stationPos("Egg",
				Vector3.new(-zoneDef.IslandSize.X * 0.3, 0, -zoneDef.IslandSize.Z * 0.3)))
			egg:SetAttribute("StationType", "Egg")
			egg:SetAttribute("EggId", zoneDef.EggId)
			egg:SetAttribute("ZoneId", zoneDef.Id)
			egg.Parent = stations
			makePrompt(primaryPart(egg), "Hatch", eggDef and eggDef.DisplayName or "Egg", 0)
		end
	end

	if zoneDef.HasAscensionPortal then
		local portal = buildStation("AscensionPortal", stationPos("AscensionPortal", Vector3.new(0, 0, zoneDef.IslandSize.Z * 0.35)),
			{ StationType = "AscensionPortal", ZoneId = zoneDef.Id }, stations)
		if portal then
			makePrompt(primaryPart(portal), "Ascend", "Ascension Portal", 1.5)
		end
	end

	-- Portal to the NEXT zone in progression order
	local nextZone: any
	for _, other in ZoneConfig.Ordered do
		if other.Order == zoneDef.Order + 1 then
			nextZone = other
			break
		end
	end
	if nextZone then
		local gateMarker = markers.ZonePortalGate
		if gateMarker then
			-- GATED variant (see ZONES.md "Portal variants & gates"):
			-- the prompt NEVER auto-unlocks -- it only teleports players who
			-- already unlocked the target (unlock happens in the Islands menu)
			-- and a translucent energy wall physically blocks locked players
			-- (per-player collision handled client-side; server gameplay is
			-- zone-locked regardless). Marker Part's size = wall size.
			local portal = buildStation("ZonePortal", gateMarker.Position,
				{ StationType = "ZonePortalGate", ZoneId = zoneDef.Id, TargetZone = nextZone.Id }, stations)
			if portal then
				makePrompt(primaryPart(portal), "Enter", nextZone.DisplayName, 0.5)
			end

			local wall = Instance.new("Part")
			wall.Name = "ZoneGateWall"
			wall.Anchored = true
			wall.CanCollide = true
			wall.CanQuery = false
			wall.Transparency = 0.45
			wall.Material = Enum.Material.ForceField
			wall.Color = nextZone.ThemeColor
			wall.Size = gateMarker.Size
			wall.CFrame = gateMarker.CFrame
			wall:SetAttribute("GateTargetZone", nextZone.Id)
			wall.Parent = zoneFolder
		else
			-- OPEN variant (default): prompt auto-unlocks when affordable,
			-- then teleports (ZoneService.TeleportToZone default path)
			local portal = buildStation("ZonePortal", stationPos("ZonePortalNext", Vector3.new(zoneDef.IslandSize.X * 0.4, 0, 0)),
				{ StationType = "ZonePortal", ZoneId = zoneDef.Id, TargetZone = nextZone.Id }, stations)
			if portal then
				makePrompt(primaryPart(portal), "Travel", nextZone.DisplayName, 0.5)
			end
		end
	end
	-- Portal BACK to the previous zone
	local prevZone: any
	for _, other in ZoneConfig.Ordered do
		if other.Order == zoneDef.Order - 1 then
			prevZone = other
			break
		end
	end
	if prevZone then
		local portal = buildStation("ZonePortal", stationPos("ZonePortalBack", Vector3.new(-zoneDef.IslandSize.X * 0.4, 0, 0)),
			{ StationType = "ZonePortal", ZoneId = zoneDef.Id, TargetZone = prevZone.Id }, stations)
		if portal then
			portal.Name = "ZonePortalBack"
			makePrompt(primaryPart(portal), "Travel", prevZone.DisplayName, 0.5)
		end
	end

	-- Node spawn points: NodeSpawn markers win; otherwise deterministic ring --
	local spawns = {}
	if #nodeMarkers > 0 then
		spawns = nodeMarkers
	else
		local rng = Random.new(zoneDef.Order * 7919) -- stable per zone
		for i = 1, zoneDef.NodeCount do
			local angle = (i / zoneDef.NodeCount) * math.pi * 2 + rng:NextNumber() * 0.4
			local radius = zoneDef.IslandSize.X * (0.18 + rng:NextNumber() * 0.14)
			table.insert(spawns, Vector3.new(
				zoneDef.Origin.X + math.cos(angle) * radius,
				topOf(zoneDef),
				zoneDef.Origin.Z + math.sin(angle) * radius
			))
		end
	end
	-- event node: marker or dead center-north (always LAST in the list)
	if zoneDef.EventNodeId then
		table.insert(spawns, stationPos("EventNodeSpawn",
			Vector3.new(0, 0, zoneDef.IslandSize.Z * 0.15)))
	end
	nodeSpawnPoints[zoneDef.Id] = spawns
end

-- Public ---------------------------------------------------------------------
function WorldService:GetZoneFolder(zoneId: string): Folder?
	return zoneFolders[zoneId]
end

function WorldService:GetNodesFolder(zoneId: string): Folder?
	local zone = zoneFolders[zoneId]
	return zone and zone:FindFirstChild("Nodes") :: Folder?
end

function WorldService:GetNodeSpawns(zoneId: string): { Vector3 }
	return nodeSpawnPoints[zoneId] or {}
end

function WorldService:GetSpawnPosition(zoneId: string): Vector3
	local override = playerSpawnOverrides[zoneId]
	if override then
		return override
	end
	local def = ZoneConfig.Zones[zoneId]
	if not def then
		def = ZoneConfig.Zones[ZoneConfig.DefaultZone]
	end
	return Vector3.new(def.Origin.X, topOf(def) + 4, def.Origin.Z)
end

-- Build a node model for MiningService.
function WorldService:CreateNodeModel(nodeId: string, position: Vector3, parent: Instance): Instance?
	local entry = (AssetConfig.Nodes :: any)[nodeId]
	local instance = AssetResolver.Resolve(entry)
	if not instance then
		warn(`[WorldService] No asset/placeholder for node {nodeId}`)
		return nil
	end
	instance.Name = nodeId
	AssetResolver.PlaceAt(instance, position)
	instance.Parent = parent
	return instance
end

function WorldService:Start()
	local worldFolder = workspace:FindFirstChild("World") :: Folder?
	if not worldFolder then
		worldFolder = Instance.new("Folder")
		worldFolder.Name = "World"
		worldFolder.Parent = workspace
	end
	local zonesRoot = Instance.new("Folder")
	zonesRoot.Name = "Zones"
	zonesRoot.Parent = worldFolder

	for _, zoneDef in ZoneConfig.Ordered do
		buildZone(zoneDef, zonesRoot)
	end

	-- Spawn location on Starter Island
	local spawnPos = self:GetSpawnPosition(ZoneConfig.DefaultZone)
	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "StarterSpawn"
	spawnLocation.Size = Vector3.new(8, 1, 8)
	spawnLocation.Position = spawnPos
	spawnLocation.Anchored = true
	spawnLocation.Neutral = true
	spawnLocation.Transparency = 1 -- engine fallback only; players never see it
	spawnLocation.CanCollide = false
	spawnLocation.CanQuery = false
	spawnLocation.Parent = worldFolder
end

return WorldService
