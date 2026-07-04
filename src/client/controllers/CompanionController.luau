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

local CompanionController = {}

local Controllers: any

local HttpService = game:GetService("HttpService")

local inventoryScroll: ScrollingFrame?
local hatchScroll: ScrollingFrame?
local slotsLabel: TextLabel?
local activeTab = "Inventory"
local activeFilter = "All"
local animateNextBuild = false -- bounce-in only when the panel/tab opens,
-- NOT on every data refresh -- re-animating on equip/unequip made the
-- action feel laggy even though the server had already responded
local petModels: { [Player]: { Instance } } = {} -- per-player pet models (ALL players)

-- Render the actual pet model (or its placeholder primitive) into a card's
-- art area via a ViewportFrame. Falls back to nil if nothing resolves.
local function buildPetViewport(parent: Instance, companionId: string): ViewportFrame?
	local entry = (AssetConfig.Companions :: any)[companionId]
	local model = entry and AssetResolver.Resolve(entry)
	if not model then
		return nil
	end

	local viewport = Instance.new("ViewportFrame")
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.Ambient = Color3.fromRGB(190, 200, 230)
	viewport.LightColor = Color3.fromRGB(255, 255, 255)
	viewport.Parent = parent

	local world = Instance.new("WorldModel")
	world.Parent = viewport
	model.Parent = world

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
		buildCompanionCard(inventoryScroll :: Instance, order,
			item.Uid, item.Record, table.find(equipped, item.Uid) ~= nil)
	end
	animateNextBuild = false -- consumed: data refreshes stay instant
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
				Remotes.GetEvent("Companions", "Hatch"):FireServer(eggId)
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
local hatchOverlay: Frame?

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
		Size = UDim2.fromScale(0.36, 0.62),
		Parent = gui,
		OnClose = function()
			if hatchOverlay then
				hatchOverlay:Destroy()
				hatchOverlay = nil
			end
		end,
	})
	hatchOverlay = panel

	local scroll = Components.ScrollingList(content)

	-- odds list (display only; server rolls)
	for _, entry in eggDef.Pool do
		local def = CompanionConfig.Companions[entry.CompanionId]
		if def then
			local rarity = CompanionConfig.Rarities[def.Rarity]
			local total = 0
			for _, e in eggDef.Pool do
				total += e.Weight
			end
			local row = Components.Row(scroll, 34)
			Components.Label({
				Text = def.DisplayName,
				Size = UDim2.new(0.6, 0, 1, 0),
				Position = UDim2.fromOffset(10, 0),
				TextSize = Theme.TextSizes.Small,
				Color = rarity.Color,
				Parent = row,
			}).TextYAlignment = Enum.TextYAlignment.Center
			local pct = Components.Label({
				Text = string.format("%.2f%%", entry.Weight / total * 100),
				Size = UDim2.new(0.35, 0, 1, 0),
				Position = UDim2.new(0.62, 0, 0, 0),
				TextSize = Theme.TextSizes.Small,
				XAlign = Enum.TextXAlignment.Right,
				Parent = row,
			})
			pct.TextYAlignment = Enum.TextYAlignment.Center
		end
	end

	local hatchButton = Components.Row(scroll, 50)
	hatchButton.BackgroundTransparency = 1
	hatchButton.LayoutOrder = 999
	Components.Button({
		Text = `HATCH — {NumberFormatter.FormatShort(eggDef.Cost)} {eggDef.Currency}`,
		Size = UDim2.fromScale(1, 1),
		Color = Theme.Colors.Success,
		Parent = hatchButton,
		OnClick = function()
			Remotes.GetEvent("Companions", "Hatch"):FireServer(eggId)
		end,
	})
end

local function showHatchReveal(results: { any })
	local gui = Controllers.UIController:GetScreenGui()
	if hatchOverlay then
		hatchOverlay:Destroy()
		hatchOverlay = nil
	end

	-- Hatch duration honors the FastHatch pass (display-only pacing).
	local duration = 1.2
	if Controllers.DataController.Passes.FastHatch then
		duration *= EggConfig.FastHatchDurationMult
	end

	local overlay = Instance.new("Frame")
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.new(0, 0, 0)
	overlay.BackgroundTransparency = 0.5
	overlay.ZIndex = 50
	overlay.Parent = gui
	hatchOverlay = overlay

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 16)
	layout.Parent = overlay

	for _, result in results do
		local def = CompanionConfig.Companions[result.CompanionId]
		if not def then
			continue
		end
		local rarity = CompanionConfig.Rarities[def.Rarity]

		local card = Instance.new("Frame")
		card.Size = UDim2.fromOffset(170, 210)
		card.BackgroundColor3 = Theme.Colors.Panel
		card.ZIndex = 51
		Components.ApplyCorner(card)
		Components.ApplyStroke(card, rarity.Color)
		card.Parent = overlay

		-- PLACEHOLDER: swap this color swatch for a ViewportFrame render of
		-- AssetConfig.Companions[def.Id] + AssetConfig.Animations.HatchCelebrate
		local swatch = Instance.new("Frame")
		swatch.Size = UDim2.fromOffset(90, 90)
		swatch.Position = UDim2.new(0.5, -45, 0, 20)
		swatch.BackgroundColor3 = rarity.Color
		swatch.ZIndex = 52
		Components.ApplyCorner(swatch, UDim.new(1, 0))
		swatch.Parent = card

		local nameLabel = Components.Label({
			Text = (result.Shiny and "✨ " or "") .. def.DisplayName,
			Size = UDim2.new(1, -16, 0, 26),
			Position = UDim2.fromOffset(8, 122),
			XAlign = Enum.TextXAlignment.Center,
			Parent = card,
		})
		nameLabel.ZIndex = 52
		local rarityLabel = Components.Label({
			Text = def.Rarity,
			Size = UDim2.new(1, -16, 0, 20),
			Position = UDim2.fromOffset(8, 150),
			TextSize = Theme.TextSizes.Small,
			Color = rarity.Color,
			XAlign = Enum.TextXAlignment.Center,
			Parent = card,
		})
		rarityLabel.ZIndex = 52

		-- hatch GRADE (E..S) -- the roll players hunt for
		local resultGrade = result.Grade or "C"
		local gradeLabel = Components.Label({
			Text = `GRADE {resultGrade}`,
			Size = UDim2.new(1, -16, 0, 18),
			Position = UDim2.fromOffset(8, 172),
			TextSize = 13,
			Color = (Theme.GradeColors :: any)[resultGrade] or Theme.Colors.TextSoft,
			XAlign = Enum.TextXAlignment.Center,
			Parent = card,
		})
		gradeLabel.ZIndex = 52

		card.Size = UDim2.fromOffset(0, 0)
		TweenService:Create(card, TweenInfo.new(duration, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Size = UDim2.fromOffset(170, 210) }):Play()
	end

	local dismiss = Instance.new("TextButton")
	dismiss.Size = UDim2.fromScale(1, 1)
	dismiss.BackgroundTransparency = 1
	dismiss.Text = ""
	dismiss.ZIndex = 53
	dismiss.Parent = overlay
	dismiss.Activated:Connect(function()
		overlay:Destroy()
		if hatchOverlay == overlay then
			hatchOverlay = nil
		end
	end)
	task.delay(6, function()
		if overlay.Parent then
			overlay:Destroy()
			if hatchOverlay == overlay then
				hatchOverlay = nil
			end
		end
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
local function attachPetBillboard(model: Instance, pet: any)
	local def = CompanionConfig.Companions[pet.Id]
	if not def then
		return
	end
	local adornee: BasePart? = if model:IsA("BasePart")
		then model
		elseif model:IsA("Model") then (model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart"))
		else nil
	if not adornee then
		return
	end
	local rarityColor = (Theme.RarityColors :: any)[def.Rarity] or Theme.Colors.TextPrimary
	local grade = pet.Grade or "C"
	local gradeColor = (Theme.GradeColors :: any)[grade] or Theme.Colors.TextSoft

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "PetTag"
	billboard.Adornee = adornee
	billboard.Size = UDim2.fromOffset(120, 34)
	billboard.StudsOffset = Vector3.new(0, 2.2, 0)
	billboard.MaxDistance = 60
	billboard.LightInfluence = 0

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Size = UDim2.new(1, 0, 0, 18)
	nameLabel.Font = Theme.Font
	nameLabel.Text = (pet.Shiny and "✨ " or "") .. def.DisplayName
	nameLabel.TextSize = 12
	nameLabel.TextColor3 = rarityColor
	nameLabel.TextStrokeTransparency = 0.5
	nameLabel.Parent = billboard

	local infoLabel = Instance.new("TextLabel")
	infoLabel.BackgroundTransparency = 1
	infoLabel.Size = UDim2.new(1, 0, 0, 14)
	infoLabel.Position = UDim2.fromOffset(0, 18)
	infoLabel.Font = Enum.Font.GothamBold
	infoLabel.Text = `Lv {pet.Level or 1} · {grade}`
	infoLabel.TextSize = 9
	infoLabel.TextColor3 = gradeColor
	infoLabel.TextStrokeTransparency = 0.6
	infoLabel.Parent = billboard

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
			makePetSafe(model)
			if skipLights then
				for _, light in model:GetDescendants() do
					if light:IsA("PointLight") then
						light:Destroy()
					end
				end
			end
			model.Name = `Pet_{plr.Name}`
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
			if model:IsA("BasePart") then
				model.Position = model.Position:Lerp(target, math.min(dt * 6, 1))
			elseif model:IsA("Model") then
				model:PivotTo(model:GetPivot():Lerp(CFrame.new(target), math.min(dt * 6, 1)))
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
		if results then
			showHatchReveal(results)
		elseif reason then
			Controllers.NotificationController:Toast("error", tostring(reason))
		end
	end)

	-- Egg prompts open the hatch confirm
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local station = prompt.Parent :: Instance?
		while station and station:GetAttribute("StationType") == nil do
			station = station.Parent
		end
		if station and station:GetAttribute("StationType") == "Egg" then
			local eggId = station:GetAttribute("EggId")
			if type(eggId) == "string" then
				showHatchConfirm(eggId)
			end
		end
	end)

	RunService.Heartbeat:Connect(updatePetPositions)
end

return CompanionController
