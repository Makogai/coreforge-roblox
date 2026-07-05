--!strict
-- MiningController: click/tap mining input + node feedback.
--   * Click/tap a node (or hold with auto-swing) to fire Mining/RequestHit.
--   * Renders health bars over damaged nodes (from replicated attributes).
--   * Floating damage/energy numbers + hit sounds on MineResult.
--   * Auto-mine (proximity) toggle button.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.config.GameConfig)
local AssetConfig = require(Shared.config.AssetConfig)
local NumberFormatter = require(Shared.modules.NumberFormatter)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)

local MiningController = {}

local Controllers: any
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local requestHitRemote: RemoteEvent
local holdMining = false

-- ---------------------------------------------------------------------------
-- Node lookup: model under Workspace/World/Zones/*/Nodes with a Guid attribute
-- ---------------------------------------------------------------------------
local function nodeFromInstance(instance: Instance?): Instance?
	local current = instance
	while current and current ~= workspace do
		if current:GetAttribute("Guid") ~= nil then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function nodePosition(node: Instance): Vector3
	if node:IsA("BasePart") then
		return node.Position
	elseif node:IsA("Model") then
		return node:GetPivot().Position
	end
	return Vector3.zero
end

local function targetNodeUnderCursor(): Instance?
	local mousePos = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mousePos.X, mousePos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: any }
	local result = workspace:Raycast(ray.Origin, ray.Direction * 100, params)
	return result and nodeFromInstance(result.Instance)
end

-- ---------------------------------------------------------------------------
-- Pickaxe swing: plays the MineSwing animation if an id is pasted in
-- AssetConfig.Animations.MineSwing, otherwise a procedural tool-swing on the
-- equipped pickaxe's Motor6D (works with zero assets, visible to the swinger).
-- ---------------------------------------------------------------------------
local swingTrack: AnimationTrack? = nil
local proceduralSwinging = false

local function resetSwingTrack()
	if swingTrack then
		swingTrack:Stop(0)
		swingTrack = nil
	end
end

local function ensureSwingTrack(): AnimationTrack?
	local id = (AssetConfig.Animations :: any).MineSwing
	if not id or id == "rbxassetid://0" or id == "" then
		return nil
	end
	if swingTrack then
		return swingTrack
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if ok then
		swingTrack = track
	end
	return swingTrack
end

local function proceduralSwing()
	if proceduralSwinging then
		return
	end
	local character = player.Character
	local holder = character and character:FindFirstChild("EquippedPickaxe")
	if not holder then
		return
	end
	local primary: BasePart? = if holder:IsA("Model")
		then holder.PrimaryPart
		elseif holder:IsA("BasePart") then holder
		else nil
	local motor = primary and primary:FindFirstChild("PickaxeGrip")
	if not motor or not motor:IsA("Motor6D") then
		return
	end
	proceduralSwinging = true
	local rest = motor.C0
	local swung = rest * CFrame.Angles(math.rad(-70), 0, 0)
	local up = TweenService:Create(motor,
		TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { C0 = swung })
	up.Completed:Connect(function()
		TweenService:Create(motor,
			TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { C0 = rest }):Play()
		task.delay(0.15, function()
			proceduralSwinging = false
		end)
	end)
	up:Play()
end

local function swingPickaxe()
	local track = ensureSwingTrack()
	if track then
		track:Play(0.05)
	else
		proceduralSwing()
	end
end

local function tryHit(node: Instance?)
	if not node then
		return
	end
	if node:GetAttribute("Alive") == false then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	if (root.Position - nodePosition(node)).Magnitude > GameConfig.Mining.MaxHitDistance then
		return
	end
	requestHitRemote:FireServer(node:GetAttribute("Guid"))
	swingPickaxe()
end

-- ---------------------------------------------------------------------------
-- Feedback: floating text + sound + health bars
-- ---------------------------------------------------------------------------
local function playSound(soundKey: string, position: Vector3?)
	local spec = (AssetConfig.Sounds :: any)[soundKey]
	if not spec then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = spec.Id
	sound.Volume = spec.Volume
	if position then
		local holder = Instance.new("Part")
		holder.Anchored = true
		holder.CanCollide = false
		holder.Transparency = 1
		holder.Size = Vector3.one
		holder.Position = position
		holder.Parent = workspace
		sound.Parent = holder
		Debris:AddItem(holder, 3)
	else
		sound.Parent = workspace
		Debris:AddItem(sound, 3)
	end
	sound:Play()
end

function MiningController:ShowFloatingText(worldPos: Vector3, text: string, color: Color3)
	local settings = Controllers.DataController:Get("Settings")
	if settings and settings.FloatingNumbers == false then
		return
	end
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Position = worldPos + Vector3.new(math.random(-15, 15) / 10, 2, math.random(-15, 15) / 10)
	part.Parent = workspace

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(120, 34)
	billboard.AlwaysOnTop = true
	billboard.Parent = part

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Theme.Font
	label.Text = text
	label.TextSize = 22
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.4
	label.Parent = billboard

	TweenService:Create(part, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = part.Position + Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(part, 0.9)
end

local function updateHealthBar(node: Instance)
	local health = node:GetAttribute("Health") or 0
	local maxHealth = node:GetAttribute("MaxHealth") or 1
	local alive = node:GetAttribute("Alive")

	local existing = node:FindFirstChild("HealthBar", true)
	if not alive or health >= maxHealth then
		if existing then
			existing:Destroy()
		end
		return
	end

	local billboard = existing :: BillboardGui?
	local fill: Frame
	if not billboard then
		billboard = Instance.new("BillboardGui")
		billboard.Name = "HealthBar"
		billboard.Size = UDim2.fromOffset(90, 12)
		billboard.StudsOffsetWorldSpace = Vector3.new(0, 5, 0)
		billboard.AlwaysOnTop = true
		local back = Instance.new("Frame")
		back.Name = "Back"
		back.Size = UDim2.fromScale(1, 1)
		back.BackgroundColor3 = Theme.Colors.Background
		Components.ApplyCorner(back, UDim.new(0, 4))
		back.Parent = billboard
		fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = Theme.Colors.Success
		Components.ApplyCorner(fill, UDim.new(0, 4))
		fill.Parent = back
		local adornee = node:IsA("BasePart") and node or node:FindFirstChildWhichIsA("BasePart")
		billboard.Adornee = adornee
		billboard.Parent = node
	else
		fill = billboard:FindFirstChild("Fill", true) :: Frame
	end
	local fraction = math.clamp(health / math.max(maxHealth, 1), 0, 1)
	fill.Size = UDim2.fromScale(fraction, 1)
	fill.BackgroundColor3 = fraction > 0.5 and Theme.Colors.Success
		or fraction > 0.25 and Theme.Colors.Warning
		or Theme.Colors.Danger
end

-- ---------------------------------------------------------------------------
-- Wiring
-- ---------------------------------------------------------------------------
function MiningController:Init(controllers)
	Controllers = controllers
	requestHitRemote = Remotes.GetEvent("Mining", "RequestHit")
end

function MiningController:Start()
	-- reload the swing animation track on each new character (new Animator)
	player.CharacterAdded:Connect(resetSwingTrack)

	-- Click / tap / hold input
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			holdMining = true
			tryHit(targetNodeUnderCursor())
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			holdMining = false
		end
	end)
	-- Hold-to-mine: keep swinging at the server's cadence while held
	task.spawn(function()
		while true do
			task.wait(GameConfig.Mining.BaseSwingCooldown)
			if holdMining then
				tryHit(targetNodeUnderCursor())
			end
		end
	end)

	-- Server feedback
	Remotes.GetEvent("Mining", "MineResult").OnClientEvent:Connect(function(nodeGuid, damage, energyGained, destroyed)
		-- find the node by attribute (cheap: search zone folders)
		local world = workspace:FindFirstChild("World")
		local node: Instance? = nil
		if world then
			for _, descendant in world:GetDescendants() do
				if descendant:GetAttribute("Guid") == nodeGuid then
					node = descendant
					break
				end
			end
		end
		if node then
			local pos = nodePosition(node)
			MiningController:ShowFloatingText(pos, "-" .. NumberFormatter.FormatShort(damage), Theme.Colors.Danger)
			if energyGained > 0 then
				MiningController:ShowFloatingText(pos + Vector3.new(0, 1.5, 0),
					"+" .. NumberFormatter.FormatShort(energyGained) .. " Energy", Theme.Colors.Energy)
			end
			playSound(destroyed and "NodeBreak" or "MineHit", pos)
			updateHealthBar(node)
			-- PLACEHOLDER: emit AssetConfig.VFX.MineHit / NodeBreak particles here
		end
	end)

	Remotes.GetEvent("Mining", "NodeUpdate").OnClientEvent:Connect(function(nodeGuid, state)
		local world = workspace:FindFirstChild("World")
		if not world then
			return
		end
		for _, descendant in world:GetDescendants() do
			if descendant:GetAttribute("Guid") == nodeGuid then
				updateHealthBar(descendant)
				break
			end
		end
	end)

	-- Sell feedback
	Remotes.GetEvent("Economy", "SellResult").OnClientEvent:Connect(function(energySold, coinsGained)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			MiningController:ShowFloatingText(root.Position + Vector3.new(0, 3, 0),
				"+" .. NumberFormatter.FormatShort(coinsGained) .. " Coins", Theme.Colors.Coins)
		end
		playSound("Sell")
	end)

	-- Auto-Mine toggle lives in HUDController's bottom-center HUD now.
end

return MiningController
