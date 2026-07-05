--!strict
-- SideMenuButton: a single rounded-rectangle cartoon nav pill.
--   [ glossy icon chip ][ label ]  — thick dark "sticker" outline, an accent
-- rim that brightens on hover/select, and a subtle accent-tinted body so each
-- feature carries its color. Replaces the old L-shape composite (icon square +
-- text strip + corner patches), which fought any attempt to draw a clean
-- outline around the seam. Public API (Refs, CreateBadge, SetSelected,
-- SetBadge, LayoutStaggerNav) is unchanged so callers need no edits.

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
local UIAssets = require(script.Parent.UIAssets)
local AssetUtil = require(script.Parent.AssetUtil)
local Components = require(script.Parent.Components)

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

local R_UDIM = UDim.new(0, 16)

-- state -> shell body color (accent = this button's feature color). The body is
-- a dark panel nudged toward the accent so the rail still reads clean, then
-- pushed hard toward the accent when selected.
local function stateFill(state: string, accent: Color3): Color3
	-- base off Panel (brighter blue) not Panel2 (deep navy body) so the nav
	-- pills read as bright glossy buttons against the darker world/HUD.
	if state == "selected" then
		return Theme.Colors.Panel:Lerp(accent, 0.5)
	elseif state == "hover" then
		return Theme.Colors.Panel:Lerp(accent, 0.28)
	elseif state == "pressed" then
		return Theme.Colors.PanelDeep:Lerp(accent, 0.22)
	elseif state == "disabled" then
		return Theme.Colors.Panel2
	end
	return Theme.Colors.Panel:Lerp(accent, 0.14)
end

local function paintShell(holder: Frame, accent: Color3, state: string)
	local shell = holder:FindFirstChild("Shell") :: Frame?
	if not shell then
		return
	end
	local rim = shell:FindFirstChild("Rim") :: UIStroke?
	local label = shell:FindFirstChild("NavLabel", true) :: TextLabel?
	local selected = state == "selected"

	local fill = stateFill(state, accent)
	if Theme.AnimationsEnabled then
		TweenService:Create(shell, Theme.TweenFast, { BackgroundColor3 = fill }):Play()
	else
		shell.BackgroundColor3 = fill
	end
	if rim then
		rim.Transparency = if selected then 0 elseif state == "hover" then 0.2 else 0.5
	end
	if label then
		if state == "disabled" then
			label.TextColor3 = Theme.Colors.TextMuted
		elseif selected or state == "hover" then
			label.TextColor3 = Theme.Colors.TextBright
		else
			label.TextColor3 = Theme.Colors.TextSoft
		end
	end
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
	stroke.Color = Theme.Colors.Outline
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

	local holder = Instance.new("Frame")
	holder.Name = props.Id
	holder.Size = UDim2.fromOffset(sim.NavCellWidth, sim.NavCellHeight)
	holder.BackgroundTransparency = 1
	holder.ClipsDescendants = false
	holder.Parent = props.Parent

	-- shell: the one rounded body, thick outline + accent rim + gloss
	local shell = Instance.new("Frame")
	shell.Name = "Shell"
	shell.Size = UDim2.fromScale(1, 1)
	shell.BackgroundColor3 = stateFill("normal", accent)
	shell.BorderSizePixel = 0
	shell.ZIndex = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = R_UDIM
	corner.Parent = shell
	shell.Parent = holder
	Theme.ApplyGradient(shell, 0.14) -- lit-from-above gloss
	local rim = Components.ColorStroke(shell, accent, 0.5, 2)
	rim.Name = "Rim"
	Components.Outline(shell, 3) -- dark sticker border
	Components.AddSheen(shell, 0.5) -- soft top highlight (ZIndex shell+1 = 2)

	-- glossy accent icon chip on the left, vertically centered
	local iconSize = sim.NavCellHeight - 14
	local chip = Components.IconChip({
		Emoji = props.Emoji,
		Color = accent,
		Size = iconSize,
		IconId = if props.IconSpec then AssetUtil.ResolveId(props.IconSpec) else nil,
		Parent = shell,
	})
	chip.Position = UDim2.new(0, 8, 0.5, -iconSize / 2)
	chip.ZIndex = 3

	local labelX = 8 + iconSize + 10
	local label = Instance.new("TextLabel")
	label.Name = "NavLabel"
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(labelX, 0)
	label.Size = UDim2.new(1, -(labelX + 10), 1, 0)
	label.Font = Theme.Font
	label.Text = props.Label
	label.TextSize = 15
	label.TextColor3 = Theme.Colors.TextSoft
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextStrokeColor3 = Theme.Colors.Outline
	label.TextStrokeTransparency = 0.5
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.ZIndex = 3
	label.Parent = shell

	local hitbox = Instance.new("TextButton")
	hitbox.Name = "Hitbox"
	hitbox.Size = UDim2.fromScale(1, 1)
	hitbox.BackgroundTransparency = 1
	hitbox.Text = ""
	hitbox.AutoButtonColor = false
	hitbox.ZIndex = 5
	hitbox.Parent = holder

	local badge = SideMenuButton.CreateBadge(shell)

	holder:SetAttribute("AccentColor", accent)
	holder:SetAttribute("Selected", props.IsSelected == true)

	local function setVisual(state: string)
		if disabled then
			state = "disabled"
		elseif holder:GetAttribute("Selected") == true then
			state = "selected"
		end
		paintShell(holder, accent, state)
	end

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
			setVisual(if isDisabled then "disabled" else "normal")
		end,
	}

	refs.SetSelected = function(selected: boolean)
		holder:SetAttribute("Selected", selected)
		setVisual(if selected then "selected" else "normal")
	end

	setVisual(if props.IsSelected then "selected" else "normal")
	if disabled then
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
			scale.Scale = 0.96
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
	paintShell(holder, accent, if selected then "selected" else "normal")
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
