--!strict
-- SideMenuButton: L-shape nav button — tall icon square + shorter text strip
-- attached bottom-right, reading as ONE continuous silhouette.
--
-- Design rules (user spec):
--   * one continuous shape, same color everywhere -- NO border on the seam
--   * no outline lines at all: the L reads from its silhouette; drawn edge
--     segments caused corner gaps / double lines / seam artifacts (removed)
--   * flat fill (no per-plate gradients -- two plates with separate gradients
--     produced a visible tone step at the junction)
--   * selected = fill tinted toward the button's accent + bright label
--   * icon ~48px in the 56px square; text must never clip (padding + truncate)
--
-- Asset hook: UIAssets.Frames.SideMenuNormal/Hover/Selected (9-slice) replace
-- the flat fills when real ids are pasted; until then solid Panel color.

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
local UIAssets = require(script.Parent.UIAssets)
local AssetUtil = require(script.Parent.AssetUtil)

local SideMenuButton = {}

export type Props = {
	Id: string,
	Label: string,
	Emoji: string,
	IconSpec: { Id: string }?,
	Color: Color3?,
	Order: number?,
	IsSelected: boolean?,
	IsDisabled: boolean?,
	Parent: Instance?,
	OnClick: (() -> ())?,
}

export type Refs = {
	Holder: Frame,
	Badge: TextLabel,
	SetSelected: (selected: boolean) -> (),
	SetBadge: (count: number?, important: boolean?) -> (),
	SetDisabled: (disabled: boolean) -> (),
}

local SLICE = Theme.Simulator.NineSliceCenter
local R = 12
local R_UDIM = UDim.new(0, R)
local SEAM_OVERLAP = 2
-- MUST be fully opaque. The L is composed of overlapping same-color layers
-- (fill + corner patches + seam overlap); with ANY transparency the overlap
-- regions compound and show as ghost squares, and rounded corner edges peek
-- through from beneath the patches. Opaque same-color layers are invisible.
local FILL_TRANSPARENCY = 0

-- named fields (NOT positional {Vector2, UDim2} -- Luau infers mixed-array
-- tables badly; see handoff notes)
-- Patch positions: UDim2 is (xScale, xOffset, yScale, yOffset). The bottom
-- rows previously had scale values in the OFFSET slots (0,1,0,0 instead of
-- 0,0,1,0), which drew the patches floating above the button's top edge --
-- the visible ghost squares -- while leaving the actual corners rounded.
local PATCH_LAYOUT: { [string]: { Anchor: Vector2, Pos: UDim2 } } = {
	TL = { Anchor = Vector2.new(0, 0), Pos = UDim2.new(0, 0, 0, 0) },
	TR = { Anchor = Vector2.new(1, 0), Pos = UDim2.new(1, 0, 0, 0) },
	BL = { Anchor = Vector2.new(0, 1), Pos = UDim2.new(0, 0, 1, 0) },
	BR = { Anchor = Vector2.new(1, 1), Pos = UDim2.new(1, 0, 1, 0) },
}

-- state -> fill color (accent = this button's feature color)
local function stateFill(state: string, accent: Color3): Color3
	if state == "selected" then
		return Theme.Colors.Panel:Lerp(accent, 0.16)
	elseif state == "hover" then
		return Theme.Lighten(Theme.Colors.Panel, 0.05)
	elseif state == "pressed" then
		return Theme.Colors.Panel2
	elseif state == "disabled" then
		return Theme.Colors.Panel2
	end
	return Theme.Colors.Panel
end

local function stateFrameSpec(state: string): { Id: string }
	if state == "selected" then
		return UIAssets.Frames.SideMenuSelected
	elseif state == "hover" or state == "pressed" then
		return UIAssets.Frames.SideMenuHover
	end
	return UIAssets.Frames.SideMenuNormal
end

local function applyPlateBg(plate: GuiObject, spec: { Id: string }?, fallback: Color3)
	AssetUtil.ClearAssetBackground(plate)
	if spec and AssetUtil.ResolveId(spec) then
		AssetUtil.ApplyNineSlice(plate, spec, fallback, SLICE)
	elseif plate:IsA("Frame") then
		plate.BackgroundColor3 = fallback
		plate.BackgroundTransparency = FILL_TRANSPARENCY
	end
end

local function paintFill(fill: Frame, state: string, accent: Color3)
	local bg = stateFill(state, accent)
	local spec = stateFrameSpec(state)
	local usingAsset = AssetUtil.ResolveId(spec) ~= nil
	applyPlateBg(fill, spec, bg)
	for _, child in fill:GetChildren() do
		if child:IsA("Frame") and string.sub(child.Name, 1, 5) == "Patch" then
			-- patches square off corners of the FLAT fill; with a real 9-slice
			-- frame image the shape comes from the asset, so hide them
			child.Visible = not usingAsset
			child.BackgroundColor3 = bg
			child.BackgroundTransparency = FILL_TRANSPARENCY
		end
	end
end

local function paintHolder(holder: Frame, accent: Color3, state: string)
	local iconSquare = holder:FindFirstChild("IconSquare") :: Frame?
	local textStrip = holder:FindFirstChild("TextStrip") :: Frame?
	local label = holder:FindFirstChild("NavLabel", true) :: TextLabel?
	if iconSquare then
		paintFill(iconSquare, state, accent)
	end
	if textStrip then
		paintFill(textStrip, state, accent)
	end
	if label then
		if state == "disabled" then
			label.TextColor3 = Theme.Colors.TextMuted
		elseif state == "selected" or state == "hover" then
			label.TextColor3 = Theme.Colors.TextBright
		else
			label.TextColor3 = Theme.Colors.TextSoft
		end
	end
end

local function addPatch(parent: Frame, patchId: string)
	local layout = PATCH_LAYOUT[patchId]
	local patch = Instance.new("Frame")
	patch.Name = "Patch" .. patchId
	patch.Size = UDim2.fromOffset(R + 1, R + 1)
	patch.AnchorPoint = layout.Anchor
	patch.Position = layout.Pos
	patch.BorderSizePixel = 0
	patch.BackgroundColor3 = Theme.Colors.Panel
	patch.BackgroundTransparency = FILL_TRANSPARENCY
	patch.ZIndex = 2
	patch.Parent = parent
end

local function buildFill(name: string, size: UDim2, position: UDim2, squarePatches: { string }): Frame
	local fill = Instance.new("Frame")
	fill.Name = name
	fill.Size = size
	fill.Position = position
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = Theme.Colors.Panel
	fill.BackgroundTransparency = FILL_TRANSPARENCY
	fill.ZIndex = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = R_UDIM
	corner.Parent = fill
	applyPlateBg(fill, UIAssets.Frames.SideMenuNormal, Theme.Colors.Panel)
	for _, patchId in squarePatches do
		addPatch(fill, patchId)
	end
	return fill
end

function SideMenuButton.CreateBadge(parent: Instance, important: boolean?): TextLabel
	local sb = UIAssets.SideButton
	local spec = if important then sb.BadgeImportant else sb.Badge
	local badge = Instance.new("TextLabel")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, 4, 0, -4)
	badge.Size = UDim2.fromOffset(18, 18)
	badge.BackgroundColor3 = if important then Theme.Colors.Warning else Theme.Colors.DangerBright
	badge.Font = Theme.FontBold
	badge.Text = ""
	badge.TextSize = 10
	badge.TextColor3 = Color3.new(1, 1, 1)
	badge.Visible = false
	badge.ZIndex = 8
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = badge
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.Navy
	stroke.Thickness = 2
	stroke.Parent = badge
	badge.Parent = parent

	local id = spec and AssetUtil.ResolveId(spec)
	if id then
		badge.BackgroundTransparency = 1
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = id
		img.ScaleType = Enum.ScaleType.Fit
		img.Parent = badge
	end

	return badge
end

function SideMenuButton.SetBadge(badge: TextLabel, count: number?, important: boolean?)
	local show = (count or 0) > 0 or important == true
	badge.Visible = show
	if not show then
		return
	end
	badge.Text = if important then "!" else tostring(math.min(count or 0, 9))
end

function SideMenuButton.Create(props: Props): Refs
	local sim = Theme.Simulator
	local accent = props.Color or Theme.Colors.Accent
	local disabled = props.IsDisabled == true
	local iconSquare = sim.NavIconZoneWidth
	local textWidth = sim.NavCellWidth - iconSquare
	local textTop = sim.NavCellHeight - sim.NavTextHeight

	local holder = Instance.new("Frame")
	holder.Name = props.Id
	holder.Size = UDim2.fromOffset(sim.NavCellWidth, sim.NavCellHeight)
	holder.BackgroundTransparency = 1
	holder.ClipsDescendants = false
	holder.Parent = props.Parent

	-- Icon fill: round outer corners, square off BR where the text attaches
	local iconPlate = buildFill(
		"IconSquare",
		UDim2.fromOffset(iconSquare, iconSquare),
		UDim2.fromOffset(0, 0),
		{ "BR" }
	)
	iconPlate.Parent = holder

	local iconAnchor = Instance.new("Frame")
	iconAnchor.Name = "IconAnchor"
	iconAnchor.Size = UDim2.fromScale(1, 1)
	iconAnchor.BackgroundTransparency = 1
	iconAnchor.ZIndex = 3
	iconAnchor.Parent = iconPlate
	AssetUtil.ApplyIcon({
		Parent = iconAnchor,
		IconSpec = props.IconSpec,
		Emoji = props.Emoji,
		Size = UDim2.fromOffset(sim.NavIconSize, sim.NavIconSize),
		ZIndex = 4,
	})

	-- Text fill: overlaps the seam, square off its left corners
	local textStrip = buildFill(
		"TextStrip",
		UDim2.fromOffset(textWidth + SEAM_OVERLAP, sim.NavTextHeight),
		UDim2.fromOffset(iconSquare - SEAM_OVERLAP, textTop),
		{ "TL", "BL" }
	)
	textStrip.ZIndex = 2
	textStrip.Parent = holder

	-- NOTE: no UIPadding on the strip itself -- UIPadding displaces ALL
	-- children including the corner-squaring patches, which un-squared the
	-- left corners. The label carries its own inset instead.
	local label = Instance.new("TextLabel")
	label.Name = "NavLabel"
	label.Position = UDim2.fromOffset(10, 0)
	label.Size = UDim2.new(1, -22, 1, 0)
	label.BackgroundTransparency = 1
	label.Font = Theme.Font
	label.Text = props.Label
	label.TextSize = 12
	label.TextColor3 = Theme.Colors.TextSoft
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.ZIndex = 3
	label.Parent = textStrip

	local hitbox = Instance.new("TextButton")
	hitbox.Name = "Hitbox"
	hitbox.Size = UDim2.fromScale(1, 1)
	hitbox.BackgroundTransparency = 1
	hitbox.Text = ""
	hitbox.AutoButtonColor = false
	hitbox.ZIndex = 5
	hitbox.Parent = holder

	local badge = SideMenuButton.CreateBadge(iconPlate)

	local refs: Refs = {
		Holder = holder,
		Badge = badge,
		SetSelected = function() end,
		SetBadge = function(count: number?, important: boolean?)
			SideMenuButton.SetBadge(badge, count, important)
		end,
		SetDisabled = function(isDisabled: boolean)
			disabled = isDisabled
			hitbox.Active = not isDisabled
			paintHolder(holder, accent, if isDisabled then "disabled" else "normal")
		end,
	}

	local function setVisual(state: string)
		if disabled then
			state = "disabled"
		elseif holder:GetAttribute("Selected") == true then
			state = "selected"
		end
		paintHolder(holder, accent, state)
	end

	refs.SetSelected = function(selected: boolean)
		holder:SetAttribute("Selected", selected)
		setVisual(if selected then "selected" else "normal")
	end

	holder:SetAttribute("AccentColor", accent)
	holder:SetAttribute("Selected", props.IsSelected == true)
	setVisual(if props.IsSelected then "selected" else "normal")

	if props.IsDisabled then
		refs.SetDisabled(true)
	end

	hitbox.MouseEnter:Connect(function()
		if disabled or holder:GetAttribute("Selected") then
			return
		end
		setVisual("hover")
	end)
	hitbox.MouseLeave:Connect(function()
		if disabled then
			return
		end
		setVisual(if holder:GetAttribute("Selected") then "selected" else "normal")
	end)
	hitbox.MouseButton1Down:Connect(function()
		if disabled then
			return
		end
		if Theme.AnimationsEnabled then
			local scale = holder:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
			scale.Parent = holder
			scale.Scale = 0.97
		end
		if not holder:GetAttribute("Selected") then
			setVisual("pressed")
		end
	end)
	hitbox.MouseButton1Up:Connect(function()
		if disabled then
			return
		end
		if Theme.AnimationsEnabled then
			local scale = holder:FindFirstChildOfClass("UIScale")
			if scale then
				TweenService:Create(scale, Theme.TweenFast, { Scale = 1 }):Play()
			end
		end
		setVisual(if holder:GetAttribute("Selected") then "selected" else "hover")
	end)
	hitbox.Activated:Connect(function()
		if disabled or not props.OnClick then
			return
		end
		props.OnClick()
	end)

	return refs
end

function SideMenuButton.SetSelected(holder: Frame, selected: boolean)
	holder:SetAttribute("Selected", selected)
	local accent = holder:GetAttribute("AccentColor") :: Color3? or Theme.Colors.Accent
	paintHolder(holder, accent, if selected then "selected" else "normal")
end

function SideMenuButton.LayoutStaggerNav(dock: Frame, holders: { Frame })
	local sim = Theme.Simulator
	local colW = sim.NavCellWidth + sim.NavGap
	local rowH = sim.NavCellHeight + sim.NavGap
	for i, holder in holders do
		local zeroIdx = i - 1
		local col = zeroIdx % 2
		local row = math.floor(zeroIdx / 2)
		local x = col * colW
		local y = row * rowH + (if col == 1 then sim.NavStaggerOffset else 0)
		holder.Position = UDim2.fromOffset(x, y)
		holder.AnchorPoint = Vector2.new(0, 0)
	end
	local rows = math.ceil(#holders / 2)
	local totalH = rows * rowH + sim.NavStaggerOffset
	dock.Size = UDim2.fromOffset(sim.NavDockWidth, totalH)
end

return SideMenuButton
