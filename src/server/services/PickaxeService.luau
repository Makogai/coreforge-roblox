--!strict
-- PickaxeService: buy / equip / upgrade pickaxes (server-authoritative) and
-- attach the equipped pickaxe model to the character's hand.
-- Pickaxes are permanent gear (survive Ascension). Damage contribution is
-- computed in BoostUtil.PickaxePower -- this service only manages ownership.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local PickaxeConfig = require(Shared.config.PickaxeConfig)
local AssetConfig = require(Shared.config.AssetConfig)
local AssetResolver = require(Shared.modules.AssetResolver)
local FormulaUtil = require(Shared.modules.FormulaUtil)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)

local PickaxeService = {}

local Services: any
local limiter = RateLimiter.new()
local resultRemote: RemoteEvent

-- ---------------------------------------------------------------------------
-- Character attachment (visual only)
-- ---------------------------------------------------------------------------
local function attachPickaxe(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local existing = character:FindFirstChild("EquippedPickaxe")
	if existing then
		existing:Destroy()
	end

	local profile = Services.PlayerDataService:Get(player)
	local def = profile and PickaxeConfig.Pickaxes[profile.EquippedPickaxe or ""]
	if not def then
		return
	end
	local entry = (AssetConfig.Pickaxes :: any)[def.ModelAsset]
	local model = entry and AssetResolver.Resolve(entry)
	if not model then
		return
	end

	-- physics-inert prop
	local primary: BasePart? = nil
	if model:IsA("BasePart") then
		primary = model
	elseif model:IsA("Model") then
		primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = false
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.Massless = true
		end
	end
	if model:IsA("BasePart") then
		model.Anchored = false
		model.CanCollide = false
		model.CanQuery = false
		model.CanTouch = false
		model.Massless = true
	end
	if not primary then
		model:Destroy()
		return
	end

	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		model:Destroy()
		return
	end

	local holder: Instance = model
	if model:IsA("BasePart") then
		-- wrap loose parts in a model so the character folder stays tidy
		local wrapper = Instance.new("Model")
		wrapper.PrimaryPart = model
		model.Parent = wrapper
		holder = wrapper
	end
	holder.Name = "EquippedPickaxe"

	local motor = Instance.new("Motor6D")
	motor.Name = "PickaxeGrip"
	motor.Part0 = hand
	motor.Part1 = primary
	-- resting grip: handle in hand, head up-forward (tune with real models)
	motor.C0 = CFrame.new(0, -0.9, -0.3) * CFrame.Angles(math.rad(-90), 0, math.rad(20))
	motor.Parent = primary

	holder.Parent = character
end

-- ---------------------------------------------------------------------------
-- Remote handlers
-- ---------------------------------------------------------------------------
local function guard(player: Player, pickaxeId: any): (any?, any?)
	if type(pickaxeId) ~= "string" or not limiter:Allow(player.UserId, "PickaxeAction") then
		return nil, nil
	end
	local def = PickaxeConfig.Pickaxes[pickaxeId]
	local profile = Services.PlayerDataService:Get(player)
	if not def or not profile then
		return nil, nil
	end
	return def, profile
end

local function onBuy(player: Player, pickaxeId: any)
	local def, profile = guard(player, pickaxeId)
	if not def or not profile then
		return
	end
	if profile.Pickaxes[def.Id] then
		resultRemote:FireClient(player, "Buy", def.Id, false, "Already owned")
		return
	end
	local price = def.Price
	if not price then
		resultRemote:FireClient(player, "Buy", def.Id, false, "Not for sale")
		return
	end
	if (profile[price.Currency] or 0) < price.Amount then
		resultRemote:FireClient(player, "Buy", def.Id, false, "Not enough " .. price.Currency)
		return
	end
	Services.PlayerDataService:Update(player, function(p)
		p[price.Currency] -= price.Amount
		p.Pickaxes[def.Id] = { Level = 0 }
	end, { price.Currency, "Pickaxes" })
	resultRemote:FireClient(player, "Buy", def.Id, true)
	Services.NotifyService:Notify(player, "reward", `{def.DisplayName} acquired!`)
end

local function onEquip(player: Player, pickaxeId: any)
	local def, profile = guard(player, pickaxeId)
	if not def or not profile then
		return
	end
	if not profile.Pickaxes[def.Id] then
		resultRemote:FireClient(player, "Equip", def.Id, false, "Not owned")
		return
	end
	if profile.EquippedPickaxe == def.Id then
		return
	end
	Services.PlayerDataService:Update(player, function(p)
		p.EquippedPickaxe = def.Id
	end, { "EquippedPickaxe" })
	attachPickaxe(player)
	resultRemote:FireClient(player, "Equip", def.Id, true)
end

local function onUpgrade(player: Player, pickaxeId: any)
	local def, profile = guard(player, pickaxeId)
	if not def or not profile then
		return
	end
	local owned = profile.Pickaxes[def.Id]
	if not owned then
		resultRemote:FireClient(player, "Upgrade", def.Id, false, "Not owned")
		return
	end
	local level = owned.Level or 0
	if level >= def.UpgradeMaxLevel then
		resultRemote:FireClient(player, "Upgrade", def.Id, false, "Max level reached")
		return
	end
	local cost = FormulaUtil.UpgradeCost(def.UpgradeBaseCost, def.UpgradeGrowth, level)
	if (profile[def.UpgradeCurrency] or 0) < cost then
		resultRemote:FireClient(player, "Upgrade", def.Id, false, "Not enough " .. def.UpgradeCurrency)
		return
	end
	local newLevel = level + 1
	Services.PlayerDataService:Update(player, function(p)
		p[def.UpgradeCurrency] -= cost
		p.Pickaxes[def.Id] = { Level = newLevel }
	end, { def.UpgradeCurrency, "Pickaxes" })
	resultRemote:FireClient(player, "Upgrade", def.Id, true, newLevel)
end

function PickaxeService:Init(services)
	Services = services
	resultRemote = Remotes.GetEvent("Pickaxes", "Result")
end

function PickaxeService:Start()
	Remotes.GetEvent("Pickaxes", "Buy").OnServerEvent:Connect(onBuy)
	Remotes.GetEvent("Pickaxes", "Equip").OnServerEvent:Connect(onEquip)
	Remotes.GetEvent("Pickaxes", "Upgrade").OnServerEvent:Connect(onUpgrade)

	Services.PlayerDataService.ProfileLoaded:Connect(function(player)
		attachPickaxe(player)
		player.CharacterAdded:Connect(function()
			task.wait(0.4) -- let the rig assemble
			attachPickaxe(player)
		end)
	end)

	Players.PlayerRemoving:Connect(function(player)
		limiter:ClearUser(player.UserId)
	end)
end

return PickaxeService
