--!strict
-- CompanionController: companion inventory panel, egg hatch flow (with
-- animation hook), and pet-follow visuals for equipped companions.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CompanionConfig = require(Shared.config.CompanionConfig)
local EggConfig = require(Shared.config.EggConfig)
local AssetConfig = require(Shared.config.AssetConfig)
local NumberFormatter = require(Shared.modules.NumberFormatter)
local AssetResolver = require(Shared.modules.AssetResolver)
local BoostUtil = require(Shared.modules.BoostUtil)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)
local UISkins = require(script.Parent.Parent.ui.UISkins)

local CompanionController = {}

local Controllers: any

local HttpService = game:GetService("HttpService")

local inventoryScroll: ScrollingFrame?
local hatchScroll: ScrollingFrame?
local slotsLabel: TextLabel?
local hatchOverlay: Frame? -- the confirm panel OR the reveal overlay
local rollingOverlay: Frame? -- the spinner shown while waiting for HatchResult
local isHatching = false -- true from "Hatch" fire until the reveal is dismissed
local activeTab = "Inventory"
local activeFilter = "All"
local animateNextBuild = false -- bounce-in only when the panel/tab opens,
-- NOT on every data refresh -- re-animating on equip/unequip made the
-- action feel laggy even though the server had already responded
local petModels: { [Player]: { Instance } } = {} -- per-player pet models (ALL players)

local function companionModelScale(companionId: string): number
	local def = CompanionConfig.Companions[companionId]
	local scale = if def then def.ModelScale else nil
	if type(scale) ~= "number" or scale <= 0 then
		return 1
	end
	return scale
end

local function applyCompanionModelScale(model: Instance, companionId: string)
	local scale = companionModelScale(companionId)
	if scale == 1 then
		return
	end

	if model:IsA("Model") then
		model:ScaleTo(scale)
	elseif model:IsA("BasePart") then
		local part = model :: BasePart
		part.Size = part.Size * scale
	end
end

local function prepareViewportModel(model: Instance, companionId: string)
	local def = CompanionConfig.Companions[companionId]
	local previewYaw = if def and def.PreviewYaw then math.rad(def.PreviewYaw) else 0
	local yawRotation = CFrame.Angles(0, previewYaw, 0)

	if model:IsA("Model") then
		local bbCF = model:GetBoundingBox()
		model:PivotTo(CFrame.new(-bbCF.Position) * model:GetPivot())
		model:PivotTo(yawRotation * model:GetPivot())
	elseif model:IsA("BasePart") then
		local part = model :: BasePart
		local rotation = part.CFrame - part.CFrame.Position
		part.CFrame = yawRotation * rotation
	end
end

local function applyViewportSilhouette(model: Instance)
	local function darken(instance: Instance)
		if instance:IsA("BasePart") then
			instance.Color = Color3.fromRGB(5, 7, 12)
			instance.Material = Enum.Material.SmoothPlastic
			instance.Transparency = 0
			instance.Reflectance = 0
			instance.CastShadow = false

			local meshPart = instance :: any
			pcall(function()
				meshPart.TextureID = ""
			end)
			pcall(function()
				meshPart.MaterialVariant = ""
			end)
		elseif instance:IsA("SpecialMesh") then
			local mesh = instance :: any
			pcall(function()
				mesh.VertexColor = Vector3.new(0.02, 0.02, 0.02)
			end)
			pcall(function()
				mesh.TextureId = ""
			end)
		elseif instance:IsA("SurfaceAppearance") then
			instance:Destroy()
		elseif instance:IsA("Highlight") then
			instance:Destroy()
		elseif instance:IsA("Decal") or instance:IsA("Texture") then
			(instance :: any).Transparency = 1
		elseif instance:IsA("PointLight") or instance:IsA("SpotLight") or instance:IsA("SurfaceLight") then
			(instance :: any).Enabled = false
		elseif instance:IsA("ParticleEmitter") or instance:IsA("Trail") or instance:IsA("Beam") then
			(instance :: any).Enabled = false
		end
	end

	darken(model)
	for _, descendant in model:GetDescendants() do
		darken(descendant)
	end
end

local function keepViewportSilhouette(model: Instance)
	local descendantConnection = model.DescendantAdded:Connect(function(descendant)
		task.defer(function()
			if model.Parent then
				applyViewportSilhouette(descendant)
			end
		end)
	end)

	task.spawn(function()
		for _ = 1, 40 do
			if not model.Parent then
				break
			end
			applyViewportSilhouette(model)
			task.wait(0.25)
		end

		if descendantConnection.Connected then
			descendantConnection:Disconnect()
		end
	end)
end

local function addShinyQuestionMark(parent: Instance, color: Color3, textSize: number)
	local q = Components.Label({
		Text = "?",
		Size = UDim2.fromScale(1, 1),
		TextSize = textSize,
		Color = color,
		XAlign = Enum.TextXAlignment.Center,
		Parent = parent,
	})
	q.TextYAlignment = Enum.TextYAlignment.Center
	q.TextStrokeColor3 = Color3.fromRGB(255, 255, 255)
	q.TextStrokeTransparency = 0.18
	q.ZIndex = 4

	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.48, color),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 230, 255)),
	})
	gradient.Rotation = -18
	gradient.Parent = q

	return q
end

-- Render the actual pet model (or its placeholder primitive) into a card's
-- art area via a ViewportFrame. Falls back to nil if nothing resolves.
local function buildPetViewport(parent: Instance, companionId: string, silhouetted: boolean?): ViewportFrame?
	local entry = (AssetConfig.Companions :: any)[companionId]
	if not entry then
		return nil
	end
	-- defensive: a malformed asset entry must fall back to the emoji, never throw
	-- (a throw here used to abort the whole inventory rebuild mid-loop).
	local ok, model = pcall(AssetResolver.Resolve, entry)
	if not ok or not model then
		return nil
	end

	local viewport = Instance.new("ViewportFrame")
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.Ambient = if silhouetted then Color3.fromRGB(12, 12, 14) else Color3.fromRGB(190, 200, 230)
	viewport.LightColor = if silhouetted then Color3.fromRGB(0, 0, 0) else Color3.fromRGB(255, 255, 255)
	viewport.Parent = parent

	local world = Instance.new("WorldModel")
	world.Parent = viewport
	model.Parent = world

	applyCompanionModelScale(model, companionId)
	local preparedOk = pcall(prepareViewportModel, model, companionId)
	if not preparedOk then
		warn(`[CompanionController] failed to prepare pet preview for '{companionId}'`)
	end
	if silhouetted then
		applyViewportSilhouette(model)
		keepViewportSilhouette(model)
	end

	-- frame the model: distance from bounding sphere
	local cf: CFrame, size: Vector3
	if model:IsA("Model") then
		cf, size = model:GetBoundingBox()
	else
		cf = (model :: BasePart).CFrame
		size = (model :: BasePart).Size
	end
	local radius = math.max(size.X, size.Y, size.Z) * 0.5
	local distance = math.max(radius / math.tan(math.rad(35 * 0.5)), 1.5)

	local camera = Instance.new("Camera")
	camera.FieldOfView = 35
	camera.CFrame = CFrame.new(cf.Position + Vector3.new(0.6, 0.45, 1).Unit * distance, cf.Position)
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	return viewport
end

local FILTERS = {
	{ Id = "All", Label = "All" },
	{ Id = "Common", Label = "Common" },
	{ Id = "Uncommon", Label = "Uncommon" },
	{ Id = "Rare", Label = "Rare" },
	{ Id = "Epic", Label = "Epic" },
	{ Id = "Legendary", Label = "Legendary" },
	{ Id = "Mythic", Label = "Mythic" },
}

-- ---------------------------------------------------------------------------
-- Inventory tab: 4-column grid of rarity cards (design) -- rarity-gradient
-- art area, EQUIPPED tag, name, rarity line, equip/delete actions, and a
-- staggered bounce-in whenever the grid rebuilds.
-- ---------------------------------------------------------------------------
local rebuildInventory: () -> () -- forward-declared: cards trigger optimistic rebuilds

local function buildCompanionCard(parent: Instance, order: number, uid: string, record: any, isEquipped: boolean)
	local def = CompanionConfig.Companions[record.Id]
	if not def then
		return
	end
	local rarity = CompanionConfig.Rarities[def.Rarity]
	local rarityColor = (Theme.RarityColors :: any)[def.Rarity] or rarity.Color

	local card = Instance.new("Frame")
	card.Name = uid
	card.BackgroundColor3 = Theme.Colors.Panel
	card.BackgroundTransparency = 0.04
	card.LayoutOrder = order
	Components.ApplyCorner(card, UDim.new(0, 16))
	Components.ColorStroke(card, rarityColor, 0.55)
	card.Parent = parent

	-- art area: soft rarity gradient (placeholder until ViewportFrame renders)
	local art = Instance.new("Frame")
	art.Name = "Art"
	art.Position = UDim2.fromOffset(10, 10)
	art.Size = UDim2.new(1, -20, 0, 92)
	art.BackgroundColor3 = rarityColor
	Components.ApplyCorner(art, UDim.new(0, 12))
	art.Parent = card
	local artGradient = Instance.new("UIGradient")
	artGradient.Rotation = 55
	artGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rarityColor),
		ColorSequenceKeypoint.new(1, Theme.Colors.Well),
	})
	artGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 0.15),
	})
	artGradient.Parent = art

	-- live pet preview; emoji fallback if the model can't resolve
	local viewport = buildPetViewport(art, record.Id)
	if not viewport then
		local glyph = Instance.new("TextLabel")
		glyph.BackgroundTransparency = 1
		glyph.Size = UDim2.fromScale(1, 1)
		glyph.Font = Enum.Font.GothamBold
		glyph.Text = record.Shiny and "✨🐾" or "🐾"
		glyph.TextSize = 34
		glyph.Parent = art
	end

	if isEquipped then
		local tag = Instance.new("TextLabel")
		tag.Position = UDim2.fromOffset(6, 6)
		tag.Size = UDim2.fromOffset(0, 16)
		tag.AutomaticSize = Enum.AutomaticSize.X
		tag.BackgroundColor3 = Theme.Colors.Accent
		tag.Font = Theme.FontBold
		tag.Text = " EQUIPPED "
		tag.TextSize = 8
		tag.TextColor3 = Theme.Colors.TextOnAccent
		tag.ZIndex = 3
		Components.ApplyCorner(tag, UDim.new(1, 0))
		tag.Parent = art
	end

	-- grade badge (top-right of art) + level pill (bottom-right of art)
	local grade = record.Grade or "C"
	local gradeColor = (Theme.GradeColors :: any)[grade] or Theme.Colors.TextSoft
	local gradeBadge = Instance.new("TextLabel")
	gradeBadge.AnchorPoint = Vector2.new(1, 0)
	gradeBadge.Position = UDim2.new(1, -6, 0, 6)
	gradeBadge.Size = UDim2.fromOffset(22, 22)
	gradeBadge.BackgroundColor3 = gradeColor
	gradeBadge.Font = Theme.Font
	gradeBadge.Text = grade
	gradeBadge.TextSize = 13
	gradeBadge.TextColor3 = Theme.Colors.PanelDeep
	gradeBadge.ZIndex = 3
	Components.ApplyCorner(gradeBadge, UDim.new(0, 7))
	gradeBadge.Parent = art

	local levelPill = Instance.new("TextLabel")
	levelPill.AnchorPoint = Vector2.new(1, 1)
	levelPill.Position = UDim2.new(1, -6, 1, -6)
	levelPill.Size = UDim2.fromOffset(0, 16)
	levelPill.AutomaticSize = Enum.AutomaticSize.X
	levelPill.BackgroundColor3 = Theme.Colors.PanelDeep
	levelPill.BackgroundTransparency = 0.2
	levelPill.Font = Theme.FontBold
	levelPill.Text = ` Lv {record.Level or 1} `
	levelPill.TextSize = 9
	levelPill.TextColor3 = Theme.Colors.TextPrimary
	levelPill.ZIndex = 3
	Components.ApplyCorner(levelPill, UDim.new(1, 0))
	levelPill.Parent = art

	local name = Components.Label({
		Text = (record.Shiny and "✨ " or "") .. def.DisplayName,
		Size = UDim2.new(1, -20, 0, 17),
		Position = UDim2.fromOffset(10, 106),
		TextSize = 13,
		Color = Theme.Colors.TextBright,
		Parent = card,
	})
	name.TextTruncate = Enum.TextTruncate.AtEnd

	Components.Label({
		Text = `{def.Rarity:upper()} · +{math.floor(def.EnergyMult * 100)}% ⚡ +{math.floor(def.CoinMult * 100)}% 🪙`,
		Size = UDim2.new(1, -20, 0, 14),
		Position = UDim2.fromOffset(10, 124),
		TextSize = 9,
		Color = rarityColor,
		Parent = card,
	})

	local equipButton = Components.Button({
		Text = isEquipped and "Unequip" or "Equip",
		Size = UDim2.new(1, -52, 0, 26),
		Position = UDim2.new(0, 10, 1, -36),
		Color = isEquipped and Theme.Colors.Raised or rarityColor,
		TextSize = 11,
		Parent = card,
		OnClick = function()
			-- optimistic local update (mirrors the server's own checks) so the
			-- card flips instantly; the server's next replication reconciles
			local Data = Controllers.DataController
			local equipped = Data:Get("EquippedCompanions") or {}
			local ctx = Controllers.UIController:BuildClientContext()
			if isEquipped then
				local idx = table.find(equipped, uid)
				if idx then
					table.remove(equipped, idx)
				end
			elseif not table.find(equipped, uid)
				and ctx and #equipped < BoostUtil.CompanionSlots(ctx) then
				table.insert(equipped, uid)
			end
			Remotes.GetEvent("Companions", isEquipped and "Unequip" or "Equip"):FireServer(uid)
			if Controllers.SoundController then
				Controllers.SoundController:Play("PetEquip")
			end
			rebuildInventory()
		end,
	})
	if isEquipped then
		equipButton.TextColor3 = Theme.Colors.TextSoft
	end

	Components.Button({
		Text = "🗑",
		Size = UDim2.fromOffset(30, 26),
		Position = UDim2.new(1, -40, 1, -36),
		Color = Theme.Colors.Raised,
		TextSize = 11,
		Parent = card,
		OnClick = function()
			Remotes.GetEvent("Companions", "Delete"):FireServer(uid)
			if Controllers.SoundController then
				Controllers.SoundController:Play("PetDelete")
			end
		end,
	}).TextColor3 = Theme.Colors.Danger

	-- bounce-in, staggered by grid order -- ONLY on panel/tab open
	if Theme.AnimationsEnabled and animateNextBuild then
		local scale = Instance.new("UIScale")
		scale.Scale = 0.6
		scale.Parent = card
		task.delay(math.min(order * 0.035, 0.5), function()
			if card.Parent then
				TweenService:Create(scale, Theme.TweenPop, { Scale = 1 }):Play()
			end
		end)
	end
end

rebuildInventory = function()
	local Data = Controllers.DataController
	if not inventoryScroll or not Data:IsLoaded() then
		return
	end
	for _, child in inventoryScroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local companions = Data:Get("Companions") or {}
	local equipped = Data:Get("EquippedCompanions") or {}
	local ctx = Controllers.UIController:BuildClientContext()
	local maxSlots = ctx and BoostUtil.CompanionSlots(ctx) or 2
	if slotsLabel then
		slotsLabel.Text = `Equipped: {#equipped}/{maxSlots} Slots`
	end

	-- sort: equipped first, then rarity desc
	local list = {}
	for uid, record in companions do
		local def = CompanionConfig.Companions[record.Id]
		if def and (activeFilter == "All" or def.Rarity == activeFilter) then
			table.insert(list, { Uid = uid, Record = record })
		end
	end
	table.sort(list, function(a, b)
		local aEquipped = table.find(equipped, a.Uid) ~= nil
		local bEquipped = table.find(equipped, b.Uid) ~= nil
		if aEquipped ~= bEquipped then
			return aEquipped
		end
		local ra = CompanionConfig.Rarities[CompanionConfig.Companions[a.Record.Id].Rarity].Order
		local rb = CompanionConfig.Rarities[CompanionConfig.Companions[b.Record.Id].Rarity].Order
		return ra > rb
	end)

	for order, item in list do
		-- one bad record must NOT abort the whole loop (that's the "empty card +
		-- no other pets" regression). Build defensively; clean up + warn on fail.
		local ok, err = pcall(buildCompanionCard, inventoryScroll :: Instance, order,
			item.Uid, item.Record, table.find(equipped, item.Uid) ~= nil)
		if not ok then
			warn(`[CompanionController] card build failed for pet '{item.Record.Id}' ({item.Uid}): {err}`)
			local partial = inventoryScroll:FindFirstChild(item.Uid)
			if partial then
				partial:Destroy() -- remove the half-built empty card
			end
		end
	end
	animateNextBuild = false -- consumed: data refreshes stay instant
end

-- ---------------------------------------------------------------------------
-- Rolling lock: block re-hatching (E-spam) from the moment "Hatch" is fired
-- until the reveal is dismissed. A spinner covers the server round-trip.
-- ---------------------------------------------------------------------------
local function finishRolling()
	if rollingOverlay then
		rollingOverlay:Destroy()
		rollingOverlay = nil
	end
end

local function showRolling()
	finishRolling()
	local overlay = Instance.new("Frame")
	overlay.Name = "HatchRolling"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.new(0, 0, 0)
	overlay.BackgroundTransparency = 0.5
	overlay.ZIndex = 60
	overlay.Parent = Controllers.UIController:GetScreenGui()
	rollingOverlay = overlay

	local spinner = Instance.new("TextLabel")
	spinner.AnchorPoint = Vector2.new(0.5, 0.5)
	spinner.Position = UDim2.fromScale(0.5, 0.45)
	spinner.Size = UDim2.fromOffset(140, 140)
	spinner.BackgroundTransparency = 1
	spinner.Font = Theme.Font
	spinner.Text = "🥚"
	spinner.TextSize = 110
	spinner.ZIndex = 61
	spinner.Parent = overlay

	local label = Components.Label({
		Text = "Hatching...",
		Size = UDim2.fromOffset(360, 32),
		Position = UDim2.new(0.5, -180, 0.5, 70),
		TextSize = 24,
		Color = Color3.new(1, 1, 1),
		XAlign = Enum.TextXAlignment.Center,
		Parent = overlay,
	})
	label.ZIndex = 61

	task.spawn(function()
		local t = 0
		while rollingOverlay == overlay and overlay.Parent do
			t += 1
			spinner.Rotation = math.sin(t * 0.35) * 20
			task.wait(0.03)
		end
	end)
end

-- Single entry point for hatching: locks, closes the confirm, shows the
-- spinner, then fires the server request. HatchResult clears the spinner.
local function beginHatch(eggId: string)
	if isHatching then
		return
	end
	isHatching = true
	if hatchOverlay then
		hatchOverlay:Destroy()
		hatchOverlay = nil
	end
	showRolling()
	if Controllers.SoundController then
		Controllers.SoundController:Play("HatchStart")
	end
	Remotes.GetEvent("Companions", "Hatch"):FireServer(eggId)
	-- safety: release the lock if the server never answers
	task.delay(6, function()
		if isHatching and rollingOverlay then
			finishRolling()
			isHatching = false
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Hatch tab: eggs on unlocked islands, with odds + hatch button
-- (server re-validates zone access, cost, everything)
-- ---------------------------------------------------------------------------
local function rebuildHatch()
	local Data = Controllers.DataController
	if not hatchScroll or not Data:IsLoaded() then
		return
	end
	for _, child in hatchScroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local unlocked = Data:Get("UnlockedZones") or {}

	local order = 0
	for eggId, eggDef in EggConfig.Eggs do
		if not unlocked[eggDef.ZoneId] then
			continue
		end
		order += 1
		local card = Components.Row(hatchScroll :: Instance, 118)
		card.LayoutOrder = order

		Components.Label({
			Text = `🥚 {eggDef.DisplayName}`,
			Size = UDim2.new(0.5, 0, 0, 20),
			Position = UDim2.fromOffset(14, 10),
			TextSize = 14,
			Color = Theme.Colors.TextBright,
			Parent = card,
		})

		local total = 0
		for _, entry in eggDef.Pool do
			total += entry.Weight
		end
		local y = 32
		for _, entry in eggDef.Pool do
			local compDef = CompanionConfig.Companions[entry.CompanionId]
			if compDef and y <= 98 then
				local rc = (Theme.RarityColors :: any)[compDef.Rarity] or Theme.Colors.TextSoft
				Components.Label({
					Text = `{compDef.DisplayName} — {string.format("%.2f", entry.Weight / total * 100)}%`,
					Size = UDim2.new(0.55, 0, 0, 14),
					Position = UDim2.fromOffset(14, y),
					TextSize = 10,
					Bold = false,
					Color = rc,
					Parent = card,
				})
				y += 15
			end
		end

		Components.Button({
			Text = `HATCH — {NumberFormatter.FormatShort(eggDef.Cost)} {eggDef.Currency}`,
			Size = UDim2.fromOffset(190, 36),
			Position = UDim2.new(1, -204, 0.5, -18),
			Color = Theme.Colors.Purple,
			TextSize = 12,
			Parent = card,
			OnClick = function()
				beginHatch(eggId)
			end,
		})
	end
end

local function buildPanel(parent: Instance): Frame
	local panel, content = Components.Panel({
		Title = "Companions",
		Subtitle = "Manage & hatch your companions",
		Emoji = "🐾",
		Accent = Theme.Colors.Purple,
		Size = UDim2.fromScale(0.72, 0.86),
		Parent = parent,
		OnClose = function()
			Controllers.UIController:ClosePanel("Companions")
		end,
	})

	-- top row: tabs left, equipped counter right
	local inventoryHolder = Instance.new("Frame")
	local hatchHolder = Instance.new("Frame")

	local tabs = Components.TabPills({
		Tabs = {
			{ Id = "Inventory", Label = "Inventory" },
			{ Id = "Hatch", Label = "Hatch Eggs" },
		},
		Active = activeTab,
		Parent = content,
		OnSelect = function(id)
			activeTab = id
			inventoryHolder.Visible = id == "Inventory"
			hatchHolder.Visible = id == "Hatch"
			if id == "Inventory" then
				animateNextBuild = true
				rebuildInventory()
			else
				rebuildHatch()
			end
		end,
	})
	tabs.Size = UDim2.new(0.6, 0, 0, 34)

	slotsLabel = Components.Label({
		Text = "Equipped: 0/2 Slots",
		Size = UDim2.new(0.35, 0, 0, 34),
		Position = UDim2.new(0.65, 0, 0, 0),
		TextSize = 12,
		Color = Theme.Colors.TextSoft,
		XAlign = Enum.TextXAlignment.Right,
		Parent = content,
	})
	slotsLabel.TextYAlignment = Enum.TextYAlignment.Center

	-- inventory: filter pills + 4-col grid
	inventoryHolder.Name = "InventoryHolder"
	inventoryHolder.Position = UDim2.fromOffset(0, 42)
	inventoryHolder.Size = UDim2.new(1, 0, 1, -42)
	inventoryHolder.BackgroundTransparency = 1
	inventoryHolder.Parent = content

	local filterRow = Components.TabPills({
		Tabs = FILTERS,
		Active = activeFilter,
		Parent = inventoryHolder,
		OnSelect = function(id)
			activeFilter = id
			rebuildInventory()
		end,
	})
	filterRow.Size = UDim2.new(1, 0, 0, 30)

	local gridHolder = Instance.new("Frame")
	gridHolder.Position = UDim2.fromOffset(0, 48) -- clear gap below the filter pills
	gridHolder.Size = UDim2.new(1, 0, 1, -48)
	gridHolder.BackgroundTransparency = 1
	gridHolder.Parent = inventoryHolder
	inventoryScroll = Components.GridList(gridHolder, 4, 186)

	-- hatch tab
	hatchHolder.Name = "HatchHolder"
	hatchHolder.Position = UDim2.fromOffset(0, 42)
	hatchHolder.Size = UDim2.new(1, 0, 1, -42)
	hatchHolder.BackgroundTransparency = 1
	hatchHolder.Visible = false
	hatchHolder.Parent = content
	hatchScroll = Components.ScrollingList(hatchHolder)

	panel.Visible = false
	return panel
end

-- ---------------------------------------------------------------------------
-- Hatch flow: prompt on egg -> confirm overlay -> server Hatch -> reveal
-- ---------------------------------------------------------------------------

-- SKINNED odds card: when a rarity has pasteable art (UISkins.Hatch.RarityCards),
-- the PNG is the whole card and we only overlay the pet + name + % at the zone
-- rects the art was designed around. Falls back to the code card otherwise.
local function buildSkinnedPetCard(
	parent: Instance,
	order: number,
	companionId: string,
	def: any,
	rc: Color3,
	isKnown: boolean,
	isSecret: boolean,
	pctText: string
)
	local card = Instance.new("ImageLabel")
	card.Name = companionId .. "Card"
	card.LayoutOrder = order
	card.BackgroundTransparency = 1
	card.Image = UISkins.Hatch.RarityCards[def.Rarity]
	card.ScaleType = Enum.ScaleType.Fit
	card.Parent = parent

	-- pet zone: real pet if known, else "?" silhouette
	local pPos, pSize, pAnchor = UISkins.Place(UISkins.Hatch.PetZone)
	local art = Instance.new("Frame")
	art.BackgroundTransparency = 1
	art.Position, art.Size, art.AnchorPoint = pPos, pSize, pAnchor
	art.ClipsDescendants = true
	art.ZIndex = 2
	art.Parent = card
	if isKnown then
		if not buildPetViewport(art, companionId) then
			local paw = Components.Label({
				Text = "🐾", Size = UDim2.fromScale(1, 1), TextSize = 32,
				XAlign = Enum.TextXAlignment.Center, Parent = art,
			})
			paw.TextYAlignment = Enum.TextYAlignment.Center
		end
	else
		buildPetViewport(art, companionId, true)
		addShinyQuestionMark(art, isSecret and Theme.Colors.TextFaint or Theme.Lighten(rc, 0.35), 48)
	end

	-- name zone
	local nPos, nSize, nAnchor = UISkins.Place(UISkins.Hatch.NameZone)
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Position, name.Size, name.AnchorPoint = nPos, nSize, nAnchor
	name.Font = Theme.Font
	name.Text = isSecret and "???" or def.DisplayName
	name.TextScaled = true
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeColor3 = Theme.Colors.Outline
	name.TextStrokeTransparency = 0.5
	name.ZIndex = 2
	name.Parent = card
	local nMax = Instance.new("UITextSizeConstraint")
	nMax.MaxTextSize = 16
	nMax.Parent = name

	-- % zone (secret shows the word, never a number)
	local cPos, cSize, cAnchor = UISkins.Place(UISkins.Hatch.PctZone)
	local pct = Instance.new("TextLabel")
	pct.BackgroundTransparency = 1
	pct.Position, pct.Size, pct.AnchorPoint = cPos, cSize, cAnchor
	pct.Font = Theme.FontBold
	pct.Text = pctText
	pct.TextScaled = true
	pct.TextColor3 = isSecret and Theme.Colors.TextFaint or Color3.new(1, 1, 1)
	pct.ZIndex = 2
	pct.Parent = card
	local cMax = Instance.new("UITextSizeConstraint")
	cMax.MaxTextSize = 15
	cMax.Parent = pct
end

-- Odds/confirm screen: shows the egg's whole pool as silhouette cards with
-- their %. Secret pets are hidden ("???", no %) -- the mystery is the hook.
local function showHatchConfirm(eggId: string)
	local eggDef = EggConfig.Eggs[eggId]
	if not eggDef then
		return
	end
	local gui = Controllers.UIController:GetScreenGui()
	if hatchOverlay then
		hatchOverlay:Destroy()
	end

	local panel, content = Components.Panel({
		Title = eggDef.DisplayName,
		Subtitle = "Hatch odds",
		Emoji = "🥚",
		Accent = Theme.Colors.Purple,
		Size = UDim2.fromScale(0.62, 0.82),
		Parent = gui,
		OnClose = function()
			if hatchOverlay then
				hatchOverlay:Destroy()
				hatchOverlay = nil
			end
		end,
	})
	hatchOverlay = panel

	local total = 0
	for _, e in eggDef.Pool do
		total += e.Weight
	end

	-- silhouette odds grid
	local gridHolder = Instance.new("Frame")
	gridHolder.Size = UDim2.new(1, 0, 1, -58)
	gridHolder.BackgroundTransparency = 1
	gridHolder.Parent = content
	local grid = Components.GridList(gridHolder, 3, 208)
	local discovered = Controllers.DataController:Get("DiscoveredPets") or {}

	for i, entry in eggDef.Pool do
		local def = CompanionConfig.Companions[entry.CompanionId]
		if not def then
			continue
		end
		local rarity = CompanionConfig.Rarities[def.Rarity]
		local isSecret = def.Rarity == "Secret"
		local rc = (Theme.RarityColors :: any)[def.Rarity] or rarity.Color
		-- REVEALED once you've hatched it before; secrets stay hidden forever
		local isKnown = discovered[entry.CompanionId] == true and not isSecret
		local pctText = isSecret and "SECRET" or string.format("%.2f%%", entry.Weight / total * 100)

		-- if this rarity has pasteable card art, use the skinned card + overlays
		if UISkins.IsSet(UISkins.Hatch.RarityCards[def.Rarity]) then
			buildSkinnedPetCard(grid, i, entry.CompanionId, def, rc, isKnown, isSecret, pctText)
			continue
		end

		-- CANDY: rarity-colored card, thick outline + rarity rim
		local card = Instance.new("Frame")
		card.LayoutOrder = i
		card.BackgroundColor3 = rc:Lerp(Theme.Colors.PanelDeep, 0.42)
		card.BackgroundTransparency = 0
		Components.ApplyCorner(card, UDim.new(0, 16))
		Components.ColorStroke(card, rc, 0.12, 2)
		Components.Outline(card, 3)
		Theme.ApplyGradient(card, 0.16)
		card.Parent = grid

		-- rarity ribbon at the top
		local ribbon = Instance.new("TextLabel")
		ribbon.AnchorPoint = Vector2.new(0.5, 0)
		ribbon.Position = UDim2.new(0.5, 0, 0, 6)
		ribbon.Size = UDim2.fromOffset(0, 18)
		ribbon.AutomaticSize = Enum.AutomaticSize.X
		ribbon.BackgroundColor3 = rc
		ribbon.Font = Theme.FontBold
		ribbon.Text = "  " .. def.Rarity:upper() .. "  "
		ribbon.TextSize = 10
		ribbon.TextColor3 = Color3.new(1, 1, 1)
		ribbon.TextStrokeColor3 = Theme.Colors.Outline
		ribbon.TextStrokeTransparency = 0.4
		ribbon.ZIndex = 3
		Components.ApplyCorner(ribbon, UDim.new(1, 0))
		Components.Outline(ribbon, 2)
		ribbon.Parent = card

		-- art: real pet if known, else a "?" silhouette
		local art = Instance.new("Frame")
		art.AnchorPoint = Vector2.new(0.5, 0)
		art.Position = UDim2.new(0.5, 0, 0, 28)
		art.Size = UDim2.new(1, -18, 0, 118)
		art.BackgroundColor3 = isSecret and Color3.fromRGB(16, 18, 28) or Theme.Darken(rc, 0.2)
		art.BackgroundTransparency = 0.1
		Components.ApplyCorner(art, UDim.new(0, 12))
		art.ClipsDescendants = true
		art.Parent = card

		if isKnown then
			if not buildPetViewport(art, entry.CompanionId) then
				local paw = Components.Label({
					Text = "🐾", Size = UDim2.fromScale(1, 1), TextSize = 32,
					XAlign = Enum.TextXAlignment.Center, Parent = art,
				})
				paw.TextYAlignment = Enum.TextYAlignment.Center
			end
		else
			buildPetViewport(art, entry.CompanionId, true)
			addShinyQuestionMark(art, isSecret and Theme.Colors.TextFaint or Theme.Lighten(rc, 0.35), 48)
		end

		local name = Components.Label({
			Text = isSecret and "???" or def.DisplayName,
			Size = UDim2.new(1, -8, 0, 18),
			Position = UDim2.fromOffset(4, 156),
			TextSize = 13,
			Color = Color3.new(1, 1, 1),
			XAlign = Enum.TextXAlignment.Center,
			Parent = card,
		})
		name.TextTruncate = Enum.TextTruncate.AtEnd
		name.TextStrokeColor3 = Theme.Colors.Outline
		name.TextStrokeTransparency = 0.5

		-- secret pets never show a %
		Components.Label({
			Text = isSecret and "SECRET" or string.format("%.2f%%", entry.Weight / total * 100),
			Size = UDim2.new(1, -8, 0, 16),
			Position = UDim2.fromOffset(4, 176),
			TextSize = 11,
			Bold = false,
			Color = isSecret and Theme.Colors.TextFaint or Color3.new(1, 1, 1),
			XAlign = Enum.TextXAlignment.Center,
			Parent = card,
		})
	end

	-- hatch button (bottom); shows the multiplier if TripleHatch pass owned
	local triple = Controllers.DataController.Passes.TripleHatch
	local hatchCount = triple and EggConfig.TripleHatchCount or 1
	local totalCost = eggDef.Cost * hatchCount
	local hatchText = if triple
		then `HATCH ×{hatchCount} — {NumberFormatter.FormatShort(totalCost)} {eggDef.Currency}`
		else `HATCH — {NumberFormatter.FormatShort(eggDef.Cost)} {eggDef.Currency}`

	if UISkins.IsSet(UISkins.Hatch.Button) then
		-- SKIN: your button PNG + the price text drawn on top
		local btn = Instance.new("ImageButton")
		btn.Size = UDim2.new(1, 0, 0, 52)
		btn.Position = UDim2.new(0, 0, 1, -52)
		btn.BackgroundTransparency = 1
		btn.Image = UISkins.Hatch.Button
		btn.ScaleType = Enum.ScaleType.Slice
		btn.SliceCenter = UISkins.Hatch.ButtonSlice
		btn.AutoButtonColor = false
		btn.Parent = content
		local label = Components.Label({
			Text = hatchText,
			Size = UDim2.fromScale(1, 1),
			TextSize = 18,
			Color = Color3.new(1, 1, 1),
			XAlign = Enum.TextXAlignment.Center,
			Parent = btn,
		})
		label.TextYAlignment = Enum.TextYAlignment.Center
		label.TextStrokeColor3 = Theme.Colors.Outline
		label.TextStrokeTransparency = 0.35
		btn.Activated:Connect(function()
			beginHatch(eggId)
		end)
	else
		Components.Button({
			Text = hatchText,
			Variant = "gold",
			Size = UDim2.new(1, 0, 0, 46),
			Position = UDim2.new(0, 0, 1, -46),
			TextSize = 15,
			Parent = content,
			OnClick = function()
				beginHatch(eggId)
			end,
		})
	end
end

-- Build a centered pet reveal card (UIScale-driven pop, never off-screen).
local function buildRevealCard(parent: Instance, result: any): Frame
	local def = CompanionConfig.Companions[result.CompanionId]
	local rarity = def and CompanionConfig.Rarities[def.Rarity]
	local rc = def and ((Theme.RarityColors :: any)[def.Rarity] or (rarity and rarity.Color)) or Theme.Colors.TextSoft

	-- big rarity-colored reveal card
	local card = Instance.new("Frame")
	card.Size = UDim2.fromOffset(250, 320)
	card.BackgroundColor3 = rc:Lerp(Theme.Colors.PanelDeep, 0.4)
	card.ZIndex = 52
	Components.ApplyCorner(card, UDim.new(0, 20))
	Components.ColorStroke(card, rc, 0.1, 2.5)
	Components.Outline(card, 4)
	Theme.ApplyGradient(card, 0.18)
	card.Parent = parent

	-- rarity ribbon
	local ribbon = Instance.new("TextLabel")
	ribbon.AnchorPoint = Vector2.new(0.5, 0)
	ribbon.Position = UDim2.new(0.5, 0, 0, 12)
	ribbon.Size = UDim2.fromOffset(0, 26)
	ribbon.AutomaticSize = Enum.AutomaticSize.X
	ribbon.BackgroundColor3 = rc
	ribbon.Font = Theme.FontBold
	ribbon.Text = "  " .. (def and def.Rarity:upper() or "") .. "  "
	ribbon.TextSize = 14
	ribbon.TextColor3 = Color3.new(1, 1, 1)
	ribbon.TextStrokeColor3 = Theme.Colors.Outline
	ribbon.TextStrokeTransparency = 0.4
	ribbon.ZIndex = 54
	Components.ApplyCorner(ribbon, UDim.new(1, 0))
	Components.Outline(ribbon, 2)
	ribbon.Parent = card

	-- the actual pet (viewport), emoji fallback
	local art = Instance.new("Frame")
	art.AnchorPoint = Vector2.new(0.5, 0)
	art.Position = UDim2.new(0.5, 0, 0, 46)
	art.Size = UDim2.fromOffset(150, 150)
	art.BackgroundColor3 = Theme.Darken(rc, 0.2)
	art.BackgroundTransparency = 0.1
	art.ClipsDescendants = true
	art.ZIndex = 53
	Components.ApplyCorner(art, UDim.new(0, 16))
	art.Parent = card
	if not buildPetViewport(art, result.CompanionId) then
		local emoji = Components.Label({
			Text = result.Shiny and "✨" or "🐾",
			Size = UDim2.fromScale(1, 1), TextSize = 60,
			XAlign = Enum.TextXAlignment.Center, Parent = art,
		})
		emoji.TextYAlignment = Enum.TextYAlignment.Center
		emoji.ZIndex = 54
	end

	local nameLabel = Components.Label({
		Text = (result.Shiny and "✨ " or "") .. (def and def.DisplayName or result.CompanionId),
		Size = UDim2.new(1, -16, 0, 28),
		Position = UDim2.fromOffset(8, 204),
		TextSize = 20,
		Color = Color3.new(1, 1, 1),
		XAlign = Enum.TextXAlignment.Center,
		Parent = card,
	})
	nameLabel.ZIndex = 54
	nameLabel.TextStrokeColor3 = Theme.Colors.Outline
	nameLabel.TextStrokeTransparency = 0.4

	-- prominent grade badge
	local grade = result.Grade or "C"
	local gradeColor = (Theme.GradeColors :: any)[grade] or Theme.Colors.TextSoft
	local gradeBadge = Instance.new("TextLabel")
	gradeBadge.AnchorPoint = Vector2.new(0.5, 0)
	gradeBadge.Position = UDim2.new(0.5, 0, 0, 240)
	gradeBadge.Size = UDim2.fromOffset(120, 34)
	gradeBadge.BackgroundColor3 = gradeColor
	gradeBadge.Font = Theme.Font
	gradeBadge.Text = `GRADE {grade}`
	gradeBadge.TextSize = 18
	gradeBadge.TextColor3 = Theme.Colors.PanelDeep
	gradeBadge.TextStrokeColor3 = Color3.new(1, 1, 1)
	gradeBadge.TextStrokeTransparency = 0.6
	gradeBadge.ZIndex = 54
	Components.ApplyCorner(gradeBadge, UDim.new(0, 12))
	Components.Outline(gradeBadge, 2)
	gradeBadge.Parent = card
	return card
end

-- Reveal: egg drops in, wiggles, cracks with a flash, then the pet(s) pop in.
-- Everything is anchored dead-center so it can NEVER render off-screen.
local function showHatchReveal(eggId: string, results: { any })
	local gui = Controllers.UIController:GetScreenGui()
	if hatchOverlay then
		hatchOverlay:Destroy()
		hatchOverlay = nil
	end

	local fast = Controllers.DataController.Passes.FastHatch == true
	local step = fast and 0.05 or 0.09 -- wiggle beat length

	local overlay = Instance.new("Frame")
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.new(0, 0, 0)
	overlay.BackgroundTransparency = 0.4
	overlay.ZIndex = 50
	overlay.Parent = gui
	hatchOverlay = overlay

	local egg = Instance.new("TextLabel")
	egg.Name = "Egg"
	egg.AnchorPoint = Vector2.new(0.5, 0.5)
	egg.Position = UDim2.fromScale(0.5, 0.5)
	egg.Size = UDim2.fromOffset(210, 210)
	egg.BackgroundTransparency = 1
	egg.Font = Theme.Font
	egg.Text = "🥚"
	egg.TextSize = 165
	egg.ZIndex = 51
	egg.Parent = overlay

	-- soft glow backdrop behind the egg (child so it pops/fades with it)
	local glow = Instance.new("Frame")
	glow.Name = "EggGlow"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromScale(1.5, 1.5)
	glow.BackgroundColor3 = Theme.Colors.Purple
	glow.BackgroundTransparency = 0.78
	glow.BorderSizePixel = 0
	glow.ZIndex = 50
	local glowCorner = Instance.new("UICorner")
	glowCorner.CornerRadius = UDim.new(1, 0)
	glowCorner.Parent = glow
	glow.Parent = egg

	local dismiss = Instance.new("TextButton")
	dismiss.Size = UDim2.fromScale(1, 1)
	dismiss.BackgroundTransparency = 1
	dismiss.Text = ""
	dismiss.ZIndex = 55
	dismiss.Parent = overlay
	local function cleanup()
		if overlay.Parent then
			overlay:Destroy()
		end
		if hatchOverlay == overlay then
			hatchOverlay = nil
		end
		isHatching = false -- roll fully done: re-allow hatching
	end
	dismiss.Activated:Connect(cleanup)

	task.spawn(function()
		-- drop-in pop
		local scale = Instance.new("UIScale")
		scale.Scale = 0.2
		scale.Parent = egg
		TweenService:Create(scale, Theme.TweenPop, { Scale = 1 }):Play()
		task.wait(fast and 0.12 or 0.3)

		-- wiggle (accelerating)
		local wiggles = fast and 2 or 5
		for i = 1, wiggles do
			local ang = 10 + i * 3
			TweenService:Create(egg, TweenInfo.new(step), { Rotation = ang }):Play()
			task.wait(step)
			TweenService:Create(egg, TweenInfo.new(step), { Rotation = -ang }):Play()
			task.wait(step)
		end
		TweenService:Create(egg, TweenInfo.new(step), { Rotation = 0 }):Play()
		task.wait(step)

		if not overlay.Parent then
			return
		end

		-- crack: white flash + egg pops out
		local flash = Instance.new("Frame")
		flash.Size = UDim2.fromScale(1, 1)
		flash.BackgroundColor3 = Color3.new(1, 1, 1)
		flash.BackgroundTransparency = 1
		flash.ZIndex = 52
		flash.Parent = overlay
		TweenService:Create(flash, TweenInfo.new(0.1), { BackgroundTransparency = 0.15 }):Play()
		TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 1.4 }):Play()
		TweenService:Create(egg, TweenInfo.new(0.12), { TextTransparency = 1 }):Play()
		task.wait(0.12)
		egg:Destroy()
		if Controllers.SoundController then
			Controllers.SoundController:Play("HatchReveal")
		end
		TweenService:Create(flash, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()

		if not overlay.Parent then
			return
		end

		-- reveal card(s), centered row
		local container = Instance.new("Frame")
		container.AnchorPoint = Vector2.new(0.5, 0.5)
		container.Position = UDim2.fromScale(0.5, 0.5)
		container.Size = UDim2.fromOffset(0, 340)
		container.AutomaticSize = Enum.AutomaticSize.X
		container.BackgroundTransparency = 1
		container.ZIndex = 52
		container.Parent = overlay
		local rowLayout = Instance.new("UIListLayout")
		rowLayout.FillDirection = Enum.FillDirection.Horizontal
		rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		rowLayout.Padding = UDim.new(0, 16)
		rowLayout.Parent = container

		for i, result in results do
			local card = buildRevealCard(container, result)
			card.LayoutOrder = i
			local cardScale = Instance.new("UIScale")
			cardScale.Scale = 0.4
			cardScale.Parent = card
			task.delay((i - 1) * 0.12, function()
				if card.Parent then
					TweenService:Create(cardScale, Theme.TweenPop, { Scale = 1 }):Play()
				end
			end)
		end

		task.delay(8, cleanup)
	end)
end

-- ---------------------------------------------------------------------------
-- Pet follow visuals: EVERY player's pets are rendered locally on each client
-- from the server-replicated "EquippedPets" attribute (smooth + zero network).
-- Pets are always anchored + non-collidable so they can never push players.
-- ---------------------------------------------------------------------------
local function makePetSafe(instance: Instance)
	local function harden(part: Instance)
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	harden(instance)
	for _, descendant in instance:GetDescendants() do
		harden(descendant)
	end
end

-- Floating name above a world pet: pet name (rarity color) + "Lv N · Grade".
-- Built once per model inside syncPetsFor -- text never updates per-frame;
-- level-ups refresh via the EquippedPets attribute (which rebuilds models).
local function findPetBillboardAdornee(model: Instance): BasePart?
	if model:IsA("BasePart") then
		return model
	end
	if not model:IsA("Model") then
		return nil
	end
	if model.PrimaryPart then
		return model.PrimaryPart
	end

	local bestPart: BasePart?
	local bestVolume = 0
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			local size = descendant.Size
			local volume = size.X * size.Y * size.Z
			if volume > bestVolume then
				bestPart = descendant
				bestVolume = volume
			end
		end
	end
	return bestPart
end

local function attachPetBillboard(model: Instance, pet: any)
	local def = CompanionConfig.Companions[pet.Id]
	if not def then
		return
	end
	local adornee = findPetBillboardAdornee(model)
	if not adornee then
		return
	end
	local modelHeight = adornee.Size.Y
	if model:IsA("Model") then
		local _, boundsSize = model:GetBoundingBox()
		modelHeight = boundsSize.Y
	end
	local rarityColor = (Theme.RarityColors :: any)[def.Rarity] or Theme.Colors.TextPrimary
	local grade = pet.Grade or "C"
	local gradeColor = (Theme.GradeColors :: any)[grade] or Theme.Colors.TextSoft

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "PetTag"
	billboard.Adornee = adornee
	billboard.Size = UDim2.fromOffset(160, 52)
	billboard.StudsOffset = Vector3.new(0, math.max(modelHeight * 0.55 + 1.15, 2.3), 0)
	billboard.MaxDistance = 75
	billboard.LightInfluence = 0
	billboard.AlwaysOnTop = true

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Size = UDim2.new(1, 0, 0, 22)
	nameLabel.Font = Theme.Font
	nameLabel.Text = (pet.Shiny and "✨ " or "") .. def.DisplayName
	nameLabel.TextSize = 16
	nameLabel.TextColor3 = rarityColor
	nameLabel.TextStrokeColor3 = Theme.Colors.Outline
	nameLabel.TextStrokeTransparency = 0.35
	nameLabel.Parent = billboard

	local infoRow = Instance.new("Frame")
	infoRow.AnchorPoint = Vector2.new(0.5, 0)
	infoRow.BackgroundTransparency = 1
	infoRow.Position = UDim2.new(0.5, 0, 0, 26)
	infoRow.Size = UDim2.fromOffset(90, 22)
	infoRow.Parent = billboard

	local infoLayout = Instance.new("UIListLayout")
	infoLayout.FillDirection = Enum.FillDirection.Horizontal
	infoLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	infoLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	infoLayout.SortOrder = Enum.SortOrder.LayoutOrder
	infoLayout.Padding = UDim.new(0, 6)
	infoLayout.Parent = infoRow

	local gradeBadge = Instance.new("TextLabel")
	gradeBadge.BackgroundColor3 = gradeColor
	gradeBadge.LayoutOrder = 1
	gradeBadge.Size = UDim2.fromOffset(22, 22)
	gradeBadge.Font = Theme.Font
	gradeBadge.Text = grade
	gradeBadge.TextSize = 13
	gradeBadge.TextColor3 = Color3.new(1, 1, 1)
	gradeBadge.TextStrokeColor3 = Theme.Colors.Outline
	gradeBadge.TextStrokeTransparency = 0.35
	gradeBadge.Parent = infoRow
	Components.ApplyCorner(gradeBadge, UDim.new(1, 0))
	Components.Outline(gradeBadge, 2)

	local levelLabel = Instance.new("TextLabel")
	levelLabel.BackgroundTransparency = 1
	levelLabel.LayoutOrder = 2
	levelLabel.Size = UDim2.fromOffset(52, 22)
	levelLabel.Font = Enum.Font.GothamBold
	levelLabel.Text = `Lv {pet.Level or 1}`
	levelLabel.TextSize = 13
	levelLabel.TextColor3 = Color3.new(1, 1, 1)
	levelLabel.TextStrokeColor3 = Theme.Colors.Outline
	levelLabel.TextStrokeTransparency = 0.45
	levelLabel.TextXAlignment = Enum.TextXAlignment.Left
	levelLabel.Parent = infoRow

	billboard.Parent = adornee
end

local function syncPetsFor(plr: Player)
	local old = petModels[plr]
	if old then
		for _, model in old do
			model:Destroy()
		end
	end
	petModels[plr] = nil

	-- ShowOtherPets setting: always render your OWN pets, only hide others'.
	if plr ~= Players.LocalPlayer then
		local settings = Controllers.DataController:Get("Settings")
		if settings and settings.ShowOtherPets == false then
			return
		end
	end

	local json = plr:GetAttribute("EquippedPets")
	if type(json) ~= "string" then
		return
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok or type(list) ~= "table" then
		return
	end
	local lowGraphics = Controllers.DataController:Get("Settings")
	local skipLights = lowGraphics ~= nil and lowGraphics.LowGraphics == true
	local models = {}
	for _, pet in list do
		local entry = (AssetConfig.Companions :: any)[pet.Id]
		local model = entry and AssetResolver.Resolve(entry)
		if model then
			applyCompanionModelScale(model, pet.Id)
			makePetSafe(model)
			if skipLights then
				for _, light in model:GetDescendants() do
					if light:IsA("PointLight") then
						light:Destroy()
					end
				end
			end
			model.Name = `Pet_{plr.Name}`
			local def = CompanionConfig.Companions[pet.Id]
			model:SetAttribute("FollowYaw", if def and def.FollowYaw then def.FollowYaw else 0)
			model.Parent = workspace
			if not skipLights then -- LowGraphics: skip billboards too
				attachPetBillboard(model, pet)
			end
			table.insert(models, model)
		end
	end
	petModels[plr] = models
end

local function updatePetPositions(dt: number)
	for plr, models in petModels do
		local character = plr.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			continue
		end
		for index, model in models do
			local angle = (index / #models) * math.pi * 2
			local offset = Vector3.new(math.cos(angle) * 4, 1 + math.sin(os.clock() * 2 + index) * 0.4, math.sin(angle) * 4)
			local target = root.Position - root.CFrame.LookVector * 3 + offset
			local followYaw = model:GetAttribute("FollowYaw")
			local yawOffset = if type(followYaw) == "number" then math.rad(followYaw) else 0
			local targetCF = CFrame.lookAt(target, target + root.CFrame.LookVector) * CFrame.Angles(0, yawOffset, 0)
			if model:IsA("BasePart") then
				model.CFrame = model.CFrame:Lerp(targetCF, math.min(dt * 6, 1))
			elseif model:IsA("Model") then
				model:PivotTo(model:GetPivot():Lerp(targetCF, math.min(dt * 6, 1)))
			end
		end
	end
end

local function watchPlayer(plr: Player)
	syncPetsFor(plr)
	plr:GetAttributeChangedSignal("EquippedPets"):Connect(function()
		syncPetsFor(plr)
	end)
end

-- ---------------------------------------------------------------------------
function CompanionController:Init(controllers)
	Controllers = controllers
end

function CompanionController:Start()
	Controllers.UIController:RegisterPanel("Companions", buildPanel, {
		Icon = "Companions", Label = "Pets", Placement = "Rail",
		OnOpen = function()
			if activeTab == "Hatch" then
				rebuildHatch()
			else
				animateNextBuild = true
				rebuildInventory()
			end
		end,
	})

	Controllers.DataController.Changed:Connect(function(key: string)
		if key == "Companions" or key == "EquippedCompanions" then
			rebuildInventory()
		end
		if key == "Settings" then
			-- ShowOtherPets/LowGraphics may have changed -- re-sync everyone.
			for _, plr in Players:GetPlayers() do
				syncPetsFor(plr)
			end
		end
	end)

	-- render pets for everyone already here and everyone who joins/leaves
	for _, plr in Players:GetPlayers() do
		watchPlayer(plr)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(plr)
		local models = petModels[plr]
		if models then
			for _, model in models do
				model:Destroy()
			end
			petModels[plr] = nil
		end
	end)

	Remotes.GetEvent("Companions", "HatchResult").OnClientEvent:Connect(function(eggId, results, reason)
		finishRolling() -- clear the spinner regardless of outcome
		if results then
			showHatchReveal(eggId, results) -- clears isHatching when dismissed
		else
			isHatching = false -- error/no-result: release the lock now
			if reason then
				Controllers.NotificationController:Toast("error", tostring(reason))
			end
		end
	end)

	-- Egg prompts open the hatch confirm (blocked while a roll is in progress)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local station = prompt.Parent :: Instance?
		while station and station:GetAttribute("StationType") == nil do
			station = station.Parent
		end
		if station and station:GetAttribute("StationType") == "Egg" then
			if isHatching then
				return -- roll in progress: ignore the E-press
			end
			local eggId = station:GetAttribute("EggId")
			if type(eggId) == "string" then
				showHatchConfirm(eggId)
			end
		end
	end)

	RunService.Heartbeat:Connect(updatePetPositions)
end

return CompanionController
