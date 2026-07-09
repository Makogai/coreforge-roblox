--!strict
-- Components: reusable UI building blocks, ported from the approved design
-- (design.html). Glassy dark-navy cards, white hairline borders, colored
-- icon chips with soft glows, gradient accent buttons, pill tabs.
-- All components read Theme.AnimationsEnabled / LowGraphics automatically.

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
local UIAssets = require(script.Parent.UIAssets)
local UISkins = require(script.Parent.UISkins)

local Components = {}

-- ---------------------------------------------------------------------------
-- primitives
-- ---------------------------------------------------------------------------
local function applyCorner(instance: Instance, radius: UDim?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or Theme.CornerRadius
	corner.Parent = instance
end

-- White hairline border: rgba(255,255,255,0.09) in the design.
local function hairline(instance: Instance, transparency: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = transparency or 0.91
	stroke.Thickness = 1.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = instance
	return stroke
end

-- Colored stroke with design-style alpha (e.g. accent 0x55 ≈ transparency 0.67).
local function colorStroke(instance: Instance, color: Color3, transparency: number?, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Transparency = transparency or 0.67
	stroke.Thickness = thickness or 1.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = instance
	return stroke
end

-- CARTOON signature: a thick dark "sticker" outline with rounded joins.
-- This is the single biggest lever toward the target mockup look.
local function outline(instance: Instance, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.Outline
	stroke.Transparency = 0
	stroke.Thickness = thickness or 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = instance
	return stroke
end
Components.Outline = outline

-- Glossy top sheen: a soft white highlight blob across the upper portion of a
-- rounded element, giving the "lit-from-above candy" look. Parent must clip
-- (or be rounded enough that the sheen's own rounding reads as a highlight).
local function addSheen(target: GuiObject, heightScale: number?)
	if Theme.LowGraphics then
		return
	end
	local sheen = Instance.new("Frame")
	sheen.Name = "Sheen"
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.BackgroundTransparency = 0.72
	sheen.BorderSizePixel = 0
	sheen.AnchorPoint = Vector2.new(0.5, 0)
	sheen.Position = UDim2.new(0.5, 0, 0, 3)
	sheen.Size = UDim2.new(1, -10, heightScale or 0.42, 0)
	sheen.ZIndex = (target.ZIndex or 1) + 1
	sheen.Active = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = sheen
	-- fade the sheen out toward its bottom so it reads as a soft highlight
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	grad.Parent = sheen
	sheen.Parent = target
end
Components.AddSheen = addSheen

-- Full glossy button/chip treatment: darken-toward-bottom gradient + top
-- sheen + thick dark outline. Returns nothing; mutates `target`.
local function makeGlossy(target: GuiObject, outlineThickness: number?)
	Theme.ApplyGradient(target, 0.18) -- multiplier gradient darkens the bottom
	target.ClipsDescendants = true
	addSheen(target)
	outline(target, outlineThickness)
end
Components.MakeGlossy = makeGlossy

local function popTween(target: Instance, fromScale: number)
	if not Theme.AnimationsEnabled then
		return
	end
	local scale = target:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = target
	scale.Scale = fromScale
	TweenService:Create(scale, Theme.TweenPop, { Scale = 1 }):Play()
end

-- Decorative children inside TextButtons must not steal clicks from the button.
local function passThroughInput(root: GuiObject)
	root.Active = false
	for _, child in root:GetDescendants() do
		if child:IsA("GuiObject") then
			child.Active = false
		end
	end
end

Components.ApplyCorner = applyCorner
Components.Hairline = hairline
Components.ColorStroke = colorStroke

-- Legacy-compatible stroke: older call sites pass (instance, Color3?, thickness?).
-- No color = design hairline; a color = soft colored stroke.
function Components.ApplyStroke(instance: Instance, color: Color3?, thickness: number?): UIStroke
	if color then
		return colorStroke(instance, color, 0.6, thickness)
	end
	return hairline(instance)
end

-- Soft drop shadow — always ZIndex 0 so it stays BEHIND sibling content.
function Components.AddDropShadow(target: GuiObject, offset: number?)
	if Theme.LowGraphics then
		return
	end
	local shadow = Instance.new("Frame")
	shadow.Name = "DropShadow"
	shadow.BackgroundColor3 = Color3.new(0, 0, 0)
	shadow.BackgroundTransparency = 0.6
	shadow.BorderSizePixel = 0
	shadow.Size = UDim2.new(1, 0, 1, 0)
	shadow.Position = UDim2.fromOffset(0, offset or 5)
	shadow.ZIndex = 0
	shadow.Active = false
	local corner = target:FindFirstChildOfClass("UICorner")
	if corner then
		local shadowCorner = Instance.new("UICorner")
		shadowCorner.CornerRadius = corner.CornerRadius
		shadowCorner.Parent = shadow
	end
	shadow.Parent = target
end

-- Resolve an icon id: real image (if configured) else nil (caller shows emoji).
local function resolvedIconId(idSpec: { Id: string }?): string?
	if idSpec and idSpec.Id and idSpec.Id ~= "rbxassetid://0" and idSpec.Id ~= "" then
		return idSpec.Id
	end
	return nil
end
Components.ResolveIconId = resolvedIconId

-- ---------------------------------------------------------------------------
-- IconChip: the design's signature element. Rounded square with a soft
-- color-tinted gradient fill, colored border, glow, and a glyph (emoji or
-- image) centered inside. Used in stat capsules, nav, panel headers, rows.
-- ---------------------------------------------------------------------------
function Components.IconChip(props: {
	Emoji: string,
	Color: Color3,
	Size: number?,
	IconId: string?,
	Parent: Instance?,
}): Frame
	-- CARTOON: vibrant accent fill, thick dark outline, glossy sheen. (The
	-- mockup uses a HEXAGON frame here -- a true hex needs an image sprite, so
	-- this stays a rounded square until UIAssets provides a hex frame id.)
	local size = props.Size or 40
	local chip = Instance.new("Frame")
	chip.Name = "IconChip"
	chip.Size = UDim2.fromOffset(size, size)
	chip.BackgroundColor3 = props.Color
	chip.BackgroundTransparency = 0
	applyCorner(chip, UDim.new(0, math.floor(size * 0.3)))
	chip.Parent = props.Parent
	chip.ZIndex = 2

	local iconId = resolvedIconId(props.IconId and { Id = props.IconId } or nil)
	if iconId then
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(0.66, 0.66)
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.Image = iconId
		image.ZIndex = chip.ZIndex + 2
		image.Parent = chip
	else
		local glyph = Instance.new("TextLabel")
		glyph.BackgroundTransparency = 1
		glyph.Size = UDim2.fromScale(1, 1)
		glyph.Font = Enum.Font.GothamBold
		glyph.Text = props.Emoji
		glyph.TextSize = math.floor(size * 0.52)
		glyph.ZIndex = chip.ZIndex + 2
		glyph.Parent = chip
	end
	makeGlossy(chip, math.max(2, math.floor(size * 0.06)))
	passThroughInput(chip)
	return chip
end

-- ---------------------------------------------------------------------------
-- Label
-- ---------------------------------------------------------------------------
function Components.Label(props: {
	Text: string,
	Size: UDim2?,
	Position: UDim2?,
	TextSize: number?,
	Color: Color3?,
	Bold: boolean?,
	XAlign: Enum.TextXAlignment?,
	Parent: Instance?,
}): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = props.Size or UDim2.fromScale(1, 0)
	label.AutomaticSize = props.Size and Enum.AutomaticSize.None or Enum.AutomaticSize.Y
	label.Position = props.Position or UDim2.new()
	label.Font = props.Bold == false and Theme.FontBody or Theme.Font
	label.Text = props.Text
	label.TextSize = props.TextSize or Theme.TextSizes.Body
	label.TextColor3 = props.Color or Theme.Colors.TextPrimary
	label.TextXAlignment = props.XAlign or Enum.TextXAlignment.Left
	label.TextWrapped = true
	label.ZIndex = 2
	label.Parent = props.Parent
	return label
end

-- ---------------------------------------------------------------------------
-- Button: bright accent-fill action button (design: gradient fill, dark
-- text, hover scale, soft glow). Returns a real TextButton -- callers may
-- mutate .Text / .BackgroundColor3 for afford/state changes.
-- Variant: "primary" (cyan), "gold", "ghost" (raised neutral) or pass Color.
-- ---------------------------------------------------------------------------
function Components.Button(props: {
	Text: string,
	Size: UDim2?,
	Position: UDim2?,
	Color: Color3?,
	Variant: string?,
	TextSize: number?,
	Parent: Instance?,
	OnClick: (() -> ())?,
}): TextButton
	local variant = props.Variant
	local bg: Color3
	if props.Color then
		bg = props.Color
	elseif variant == "gold" then
		bg = Theme.Colors.Gold
	elseif variant == "ghost" then
		bg = Theme.Colors.Raised
	else
		bg = Theme.Colors.Accent
	end

	local button = Instance.new("TextButton")
	button.Size = props.Size or UDim2.new(1, 0, 0, 40)
	button.Position = props.Position or UDim2.new()
	button.BackgroundColor3 = bg
	button.Font = Theme.Font
	button.Text = props.Text
	button.TextSize = props.TextSize or Theme.TextSizes.Body
	-- CARTOON: white text with a dark stroke on every button (the mockup look),
	-- overriding the per-color choice above for consistency + readability.
	button.TextColor3 = Color3.new(1, 1, 1)
	button.TextStrokeColor3 = Theme.Colors.Outline
	button.TextStrokeTransparency = 0.35
	button.AutoButtonColor = false
	button.ClipsDescendants = true
	applyCorner(button, Theme.CornerRadiusSmall)
	button.Parent = props.Parent
	-- candy gloss = a strong top->bottom gradient (lit-from-above) does the whole
	-- bevel. NO separate bottom strip: a square-cornered child gets clipped to the
	-- button's RECTANGLE (not its rounded corner), so its corners poked out below
	-- the pill as a dark hanging line. The gradient can't poke.
	Theme.ApplyGradient(button, 0.26)
	outline(button, variant == "ghost" and 2 or 3)

	-- top rim highlight: inset 16px on each side + rounded, so it sits safely
	-- inside the corners and never touches the button edge (no poke).
	local rim = Instance.new("Frame")
	rim.Name = "Rim"
	rim.AnchorPoint = Vector2.new(0.5, 0)
	rim.Position = UDim2.new(0.5, 0, 0, 4)
	rim.Size = UDim2.new(1, -16, 0, 3)
	rim.BackgroundColor3 = Color3.new(1, 1, 1)
	rim.BackgroundTransparency = 0.4
	rim.BorderSizePixel = 0
	rim.ZIndex = button.ZIndex + 1
	rim.Active = false
	applyCorner(rim, UDim.new(1, 0))
	rim.Parent = button

	button.MouseEnter:Connect(function()
		if Theme.AnimationsEnabled then
			local scale = button:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
			scale.Parent = button
			TweenService:Create(scale, Theme.TweenFast, { Scale = 1.04 }):Play()
		end
	end)
	button.MouseLeave:Connect(function()
		local scale = button:FindFirstChildOfClass("UIScale")
		if scale then
			TweenService:Create(scale, Theme.TweenFast, { Scale = 1 }):Play()
		end
	end)

	if props.OnClick then
		local debounce = false
		button.Activated:Connect(function()
			if debounce then
				return
			end
			debounce = true
			popTween(button, 0.94);
			(props.OnClick :: () -> ())()
			task.wait(0.15)
			debounce = false
		end)
	end
	return button
end

-- ---------------------------------------------------------------------------
-- UtilityButton: topbar icon (design: 40px dark square, hairline, icon chip
-- glyph, tiny label BELOW, badge). Returns the container; inner "Button".
-- ---------------------------------------------------------------------------
function Components.UtilityButton(props: {
	Name: string,
	Emoji: string,
	Label: string?,
	Color: Color3?,
	IconId: string?,
	Parent: Instance?,
	OnClick: () -> (),
}): Frame
	local container = Instance.new("Frame")
	container.Name = props.Name
	container.Size = UDim2.fromOffset(44, 56)
	container.BackgroundTransparency = 1
	container.Parent = props.Parent

	local button = Instance.new("TextButton")
	button.Name = "Button"
	button.Size = UDim2.fromOffset(40, 40)
	button.Position = UDim2.fromOffset(2, 0)
	button.BackgroundColor3 = Theme.Colors.Panel
	button.BackgroundTransparency = 0.07
	button.Text = ""
	button.AutoButtonColor = false
	applyCorner(button, UDim.new(0, 13))
	hairline(button)
	button.Parent = container

	local color: Color3 = props.Color or Theme.Colors.Slate
	local iconId = resolvedIconId(props.IconId and { Id = props.IconId } or nil)
	if iconId then
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromOffset(22, 22)
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.Image = iconId
		image.Active = false
		image.Parent = button
	else
		local chip = Components.IconChip({ Emoji = props.Emoji, Color = color, Size = 28, Parent = button })
		chip.Position = UDim2.fromOffset(6, 6)
	end

	if props.Label then
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, 0, 0, 12)
		label.Position = UDim2.new(0, 0, 0, 42)
		label.Font = Theme.FontBold
		label.Text = props.Label
		label.TextSize = 9
		label.TextColor3 = Theme.Colors.TextMuted
		label.Parent = container
	end

	button.MouseEnter:Connect(function()
		TweenService:Create(button, Theme.TweenFast, { Position = UDim2.fromOffset(2, -2) }):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(button, Theme.TweenFast, { Position = UDim2.fromOffset(2, 0) }):Play()
	end)
	button.Activated:Connect(function()
		popTween(button, 0.9)
		props.OnClick()
	end)
	return container
end

-- ---------------------------------------------------------------------------
-- SideNavButton: left dock item (design: glassy card, icon chip + label,
-- active = accent tint + accent border + white text).
-- ---------------------------------------------------------------------------
function Components.SideNavButton(props: {
	Name: string,
	Emoji: string,
	Label: string,
	Color: Color3?,
	IconId: string?,
	Parent: Instance?,
	OnClick: () -> (),
}): Frame
	local color = props.Color or Theme.Colors.Accent

	local holder = Instance.new("Frame")
	holder.Name = props.Name
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 0, 46)
	holder.Parent = props.Parent

	local button = Instance.new("TextButton")
	button.Name = "Button"
	button.Size = UDim2.fromScale(1, 1)
	button.BackgroundColor3 = Theme.Colors.Panel
	button.BackgroundTransparency = 0.07
	button.Text = ""
	button.AutoButtonColor = false
	applyCorner(button, UDim.new(0, 14))
	local stroke = hairline(button)
	stroke.Name = "SelectStroke"
	button.Parent = holder

	local chip = Components.IconChip({ Emoji = props.Emoji, Color = color, Size = 28, IconId = props.IconId, Parent = button })
	chip.Position = UDim2.new(0, 9, 0.5, -14)

	local label = Instance.new("TextLabel")
	label.Name = "NavLabel"
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, -54, 1, 0)
	label.Position = UDim2.fromOffset(46, 0)
	label.Font = Theme.Font
	label.Text = props.Label
	label.TextSize = 14
	label.TextColor3 = Color3.fromRGB(195, 206, 230) -- #c3cee6
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Active = false
	label.Parent = button

	holder:SetAttribute("AccentColor", color)
	holder:SetAttribute("Selected", false)

	button.MouseEnter:Connect(function()
		if not holder:GetAttribute("Selected") then
			TweenService:Create(button, Theme.TweenFast, { BackgroundTransparency = 0 }):Play()
		end
	end)
	button.MouseLeave:Connect(function()
		if not holder:GetAttribute("Selected") then
			TweenService:Create(button, Theme.TweenFast, { BackgroundTransparency = 0.07 }):Play()
		end
	end)
	button.Activated:Connect(function()
		popTween(button, 0.96)
		props.OnClick()
	end)
	return holder
end

function Components.SetNavSelected(holder: Frame, selected: boolean)
	holder:SetAttribute("Selected", selected)
	local button = holder:FindFirstChild("Button") :: TextButton?
	if not button then
		return
	end
	local stroke = button:FindFirstChild("SelectStroke") :: UIStroke?
	local label = button:FindFirstChild("NavLabel") :: TextLabel?
	local accent = holder:GetAttribute("AccentColor") :: Color3? or Theme.Colors.Accent
	if selected then
		button.BackgroundColor3 = accent
		TweenService:Create(button, Theme.TweenFast, { BackgroundTransparency = 0.85 }):Play()
		if stroke then
			TweenService:Create(stroke, Theme.TweenFast, { Color = accent, Transparency = 0.4 }):Play()
		end
		if label then
			label.TextColor3 = Color3.new(1, 1, 1)
		end
	else
		button.BackgroundColor3 = Theme.Colors.Panel
		TweenService:Create(button, Theme.TweenFast, { BackgroundTransparency = 0.07 }):Play()
		if stroke then
			TweenService:Create(stroke, Theme.TweenFast, { Color = Color3.new(1, 1, 1), Transparency = 0.91 }):Play()
		end
		if label then
			label.TextColor3 = Color3.fromRGB(195, 206, 230)
		end
	end
end

-- ---------------------------------------------------------------------------
-- Badge: red gradient notification pill with dark border (design).
-- ---------------------------------------------------------------------------
function Components.Badge(parent: Instance): TextLabel
	local badge = Instance.new("TextLabel")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, 5, 0, -5)
	badge.Size = UDim2.fromOffset(18, 18)
	badge.BackgroundColor3 = Theme.Colors.DangerBright
	badge.Font = Theme.FontBold
	badge.Text = ""
	badge.TextSize = 10
	badge.TextColor3 = Color3.new(1, 1, 1)
	badge.Visible = false
	badge.ZIndex = 8
	applyCorner(badge, UDim.new(1, 0))
	colorStroke(badge, Theme.Colors.Navy, 0, 2)
	Theme.ApplyGradient(badge, 0.25)
	badge.Parent = parent
	return badge
end

-- ---------------------------------------------------------------------------
-- TabPills: row of selectable pill tabs (design: active = accent tint bg +
-- accent border + white text). Returns (frame, setActive).
-- ---------------------------------------------------------------------------
function Components.TabPills(props: {
	Tabs: { { Id: string, Label: string } },
	Active: string?,
	Parent: Instance?,
	OnSelect: (id: string) -> (),
}): (Frame, (id: string) -> ())
	local row = Instance.new("Frame")
	row.Name = "Tabs"
	row.Size = UDim2.new(1, 0, 0, 34)
	row.BackgroundTransparency = 1
	row.Parent = props.Parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.Parent = row

	local buttons: { [string]: TextButton } = {}
	local strokes: { [string]: UIStroke } = {}
	local activeId = props.Active

	local function paint()
		for id, button in buttons do
			local isActive = id == activeId
			button.BackgroundColor3 = isActive and Theme.Colors.Accent or Theme.Colors.Panel
			button.BackgroundTransparency = 0
			button.TextColor3 = isActive and Color3.new(1, 1, 1) or Theme.Colors.TextSoft
			strokes[id].Color = isActive and Color3.new(1, 1, 1) or Theme.Colors.Accent
			strokes[id].Transparency = isActive and 0.35 or 0.7
		end
	end

	for i, tab in props.Tabs do
		local button = Instance.new("TextButton")
		button.Name = tab.Id
		button.AutomaticSize = Enum.AutomaticSize.X
		button.Size = UDim2.fromOffset(0, 34)
		button.Font = Theme.Font
		button.Text = tab.Label
		button.TextSize = 13
		button.TextStrokeColor3 = Theme.Colors.Outline
		button.TextStrokeTransparency = 0.5
		button.AutoButtonColor = false
		button.LayoutOrder = i
		applyCorner(button, UDim.new(0, 12))
		Theme.ApplyGradient(button, 0.16)
		strokes[tab.Id] = hairline(button) -- accent rim (recolored in paint)
		outline(button, 2) -- CANDY: dark sticker border
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 16)
		pad.PaddingRight = UDim.new(0, 16)
		pad.Parent = button
		button.Parent = row
		buttons[tab.Id] = button
		button.Activated:Connect(function()
			activeId = tab.Id
			paint()
			props.OnSelect(tab.Id)
		end)
	end
	paint()

	return row, function(id: string)
		activeId = id
		paint()
	end
end

-- ---------------------------------------------------------------------------
-- TextInput
-- ---------------------------------------------------------------------------
function Components.TextInput(props: {
	Placeholder: string,
	Size: UDim2?,
	Position: UDim2?,
	Parent: Instance?,
}): TextBox
	local box = Instance.new("TextBox")
	box.Size = props.Size or UDim2.new(1, 0, 0, 40)
	box.Position = props.Position or UDim2.new()
	box.BackgroundColor3 = Theme.Colors.Well
	box.Font = Theme.FontBody
	box.PlaceholderText = props.Placeholder
	box.PlaceholderColor3 = Theme.Colors.TextFaint
	box.Text = ""
	box.TextSize = Theme.TextSizes.Body
	box.TextColor3 = Theme.Colors.TextPrimary
	box.ClearTextOnFocus = false
	applyCorner(box, Theme.CornerRadiusSmall)
	hairline(box)
	outline(box, 2) -- CANDY: dark sticker border
	box.Parent = props.Parent
	return box
end

-- ---------------------------------------------------------------------------
-- ToggleSwitch (design: 44x24, accent track when on, raised when off)
-- ---------------------------------------------------------------------------
function Components.ToggleSwitch(props: {
	Value: boolean,
	Size: UDim2?,
	Position: UDim2?,
	Parent: Instance?,
	OnToggle: (newValue: boolean) -> (),
}): (TextButton, (value: boolean) -> ())
	local track = Instance.new("TextButton")
	track.Size = props.Size or UDim2.fromOffset(44, 24)
	track.Position = props.Position or UDim2.new()
	track.Text = ""
	track.AutoButtonColor = false
	track.BackgroundColor3 = props.Value and Theme.Colors.BuyGreen or Theme.Colors.Raised
	applyCorner(track, Theme.CornerRadiusPill)
	Theme.ApplyGradient(track, 0.16)
	outline(track, 2) -- CANDY: dark sticker border
	track.Parent = props.Parent

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(20, 20)
	knob.Position = props.Value and UDim2.new(1, -22, 0.5, -10) or UDim2.new(0, 2, 0.5, -10)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.ZIndex = 2
	applyCorner(knob, Theme.CornerRadiusPill)
	outline(knob, 2)
	knob.Parent = track

	local value = props.Value
	local function setVisual(v: boolean, animate: boolean)
		local goalPos = v and UDim2.new(1, -22, 0.5, -10) or UDim2.new(0, 2, 0.5, -10)
		local goalColor = v and Theme.Colors.BuyGreen or Theme.Colors.Raised
		if animate and Theme.AnimationsEnabled then
			TweenService:Create(knob, Theme.TweenFast, { Position = goalPos }):Play()
			TweenService:Create(track, Theme.TweenFast, { BackgroundColor3 = goalColor }):Play()
		else
			knob.Position = goalPos
			track.BackgroundColor3 = goalColor
		end
	end

	track.Activated:Connect(function()
		value = not value
		setVisual(value, true)
		props.OnToggle(value)
	end)

	return track, function(v: boolean)
		value = v
		setVisual(v, true)
	end
end

-- ---------------------------------------------------------------------------
-- Panel: premium modal window shared by all feature panels.
-- Upgrades uses a custom size; other panels inherit default scale sizing.
-- ---------------------------------------------------------------------------
function Components.Panel(props: {
	Title: string,
	Subtitle: string?,
	Emoji: string?,
	Accent: Color3?,
	Size: UDim2?,
	Parent: Instance?,
	OnClose: (() -> ())?,
	HeaderIconId: string?,
}): (Frame, Frame)
	local accent = props.Accent or Theme.Colors.Accent
	local modal = Theme.Modal

	local panel = Instance.new("Frame")
	panel.Name = props.Title .. "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = props.Size or UDim2.fromScale(modal.DefaultWidthScale, modal.DefaultHeightScale)
	panel.BackgroundColor3 = Theme.Colors.Panel2
	panel.BackgroundTransparency = 0.02
	applyCorner(panel, Theme.CornerRadiusPanel)
	panel.ClipsDescendants = true
	panel.Parent = props.Parent

	if UISkins.IsSet(UISkins.Modal.Body) then
		-- SKIN: your PNG is the whole window (9-slice so it stretches). We drop the
		-- code chrome and let the art provide the frame.
		panel.BackgroundTransparency = 1
		local body = Instance.new("ImageLabel")
		body.Name = "SkinBody"
		body.BackgroundTransparency = 1
		body.Size = UDim2.fromScale(1, 1)
		body.Image = UISkins.Modal.Body
		body.ScaleType = Enum.ScaleType.Slice
		body.SliceCenter = UISkins.Modal.BodySlice
		body.ZIndex = 0
		body.Parent = panel
	else
		-- CARTOON: thick dark sticker outline + a bright accent rim just inside it.
		local glowStroke = colorStroke(panel, accent, 0.3, 2)
		glowStroke.Name = "GlowStroke"
		outline(panel, 4)
		Theme.ApplyPanelGradient(panel)
	end

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(modal.MinWidth, modal.MinHeight)
	sizeConstraint.MaxSize = Vector2.new(modal.MaxWidth, modal.MaxHeight)
	sizeConstraint.Parent = panel

local headerTopInset = 18
local headerSideInset = 14

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, modal.HeaderHeight + headerTopInset)
header.BackgroundTransparency = 1
header.ZIndex = 5
header.Parent = panel

	local divider = Instance.new("Frame")
	divider.BackgroundColor3 = accent
	divider.BackgroundTransparency = 0.82
	divider.BorderSizePixel = 0
	divider.Size = UDim2.new(1, -(modal.Padding + headerSideInset) * 2, 0, 1)
	divider.Position = UDim2.new(0, modal.Padding + headerSideInset, 1, -1)
	divider.Parent = header

	-- no cross-panel fallback: without an explicit HeaderIconId the chip
	-- shows the panel's emoji (falling back to Upgrades' icon would brand
	-- every panel with the pickaxe once that asset id is pasted)
	local headerIconId = props.HeaderIconId
	local chip = Components.IconChip({
		Emoji = props.Emoji or "📦",
		Color = accent,
		Size = 46,
		IconId = headerIconId,
		Parent = header,
	})
	chip.Position = UDim2.fromOffset(modal.Padding + headerSideInset, 16 + headerTopInset)

	local titleLabel = Components.Label({
		Text = props.Title,
		Size = UDim2.new(1, -160, 0, 30),
		Position = UDim2.fromOffset(modal.Padding + headerSideInset + 58, 12 + headerTopInset),
		TextSize = Theme.TextSizes.Title + 6, -- big chunky headline
		Color = Color3.new(1, 1, 1),
		Parent = header,
	})
	titleLabel.TextStrokeColor3 = Theme.Colors.Outline
	titleLabel.TextStrokeTransparency = 0.25
	if props.Subtitle then
		Components.Label({
			Text = props.Subtitle,
			Size = UDim2.new(1, -160, 0, 18),
			Position = UDim2.fromOffset(modal.Padding + headerSideInset + 58, 44 + headerTopInset),
			TextSize = 12,
			Bold = false,
			Color = Theme.Colors.TextMuted,
			Parent = header,
		})
	end

	-- CARTOON: chunky red glossy close button.
	local closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseButton"
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.new(1, -(modal.Padding + headerSideInset), 0, 14 + headerTopInset)
	closeButton.Size = UDim2.fromOffset(42, 42)
	closeButton.BackgroundColor3 = Theme.Colors.CloseRed
	closeButton.Font = Theme.FontBold
	closeButton.Text = "X" -- plain X: GothamBold has no ✕ glyph (renders as tofu)
	closeButton.TextSize = 22
	closeButton.TextColor3 = Color3.new(1, 1, 1)
	closeButton.TextStrokeColor3 = Theme.Colors.Outline
	closeButton.TextStrokeTransparency = 0.4
	closeButton.AutoButtonColor = false
	closeButton.ClipsDescendants = true
	closeButton.ZIndex = 10
	applyCorner(closeButton, UDim.new(0, 13))
	closeButton.Parent = header
	if UISkins.IsSet(UISkins.Modal.Close) then
		-- SKIN: your close-button PNG is the whole button (shared everywhere).
		closeButton.Text = ""
		closeButton.BackgroundTransparency = 1
		local img = Instance.new("ImageLabel")
		img.Name = "SkinClose"
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = UISkins.Modal.Close
		img.ScaleType = Enum.ScaleType.Fit
		img.ZIndex = 12
		img.Parent = closeButton
	else
		Theme.ApplyGradient(closeButton, 0.22)
		outline(closeButton, 3)
		local closeRim = Instance.new("Frame")
		closeRim.AnchorPoint = Vector2.new(0.5, 0)
		closeRim.Position = UDim2.new(0.5, 0, 0, 4)
		closeRim.Size = UDim2.new(1, -14, 0, 3)
		closeRim.BackgroundColor3 = Color3.new(1, 1, 1)
		closeRim.BackgroundTransparency = 0.5
		closeRim.BorderSizePixel = 0
		closeRim.ZIndex = 11
		closeRim.Active = false
		applyCorner(closeRim, UDim.new(1, 0))
		closeRim.Parent = closeButton

		local closeIconId = Components.ResolveIconId((UIAssets.Misc :: any).Close)
		if closeIconId then
			closeButton.Text = ""
			local closeImg = Instance.new("ImageLabel")
			closeImg.BackgroundTransparency = 1
			closeImg.Size = UDim2.fromScale(0.5, 0.5)
			closeImg.AnchorPoint = Vector2.new(0.5, 0.5)
			closeImg.Position = UDim2.fromScale(0.5, 0.5)
			closeImg.Image = closeIconId
			closeImg.ZIndex = 12
			closeImg.Parent = closeButton
		end
	end

	closeButton.MouseEnter:Connect(function()
		if Theme.AnimationsEnabled then
			TweenService:Create(closeButton, Theme.TweenFast, {
				BackgroundColor3 = Theme.Lighten(Theme.Colors.CloseRed, 0.12),
			}):Play()
		end
	end)
	closeButton.MouseLeave:Connect(function()
		TweenService:Create(closeButton, Theme.TweenFast, {
			BackgroundColor3 = Theme.Colors.CloseRed,
		}):Play()
	end)
	if props.OnClose then
		closeButton.Activated:Connect(function()
			if Theme.AnimationsEnabled then
				popTween(closeButton, 0.9)
			end
			props.OnClose()
		end)
	end

local contentPadX = modal.Padding + 16
local contentPadTop = modal.HeaderHeight + 20
local contentPadBottom = modal.Padding + 18

local content = Instance.new("Frame")
content.Name = "Content"
content.Position = UDim2.fromOffset(contentPadX, contentPadTop)
content.Size = UDim2.new(
	1,
	-contentPadX * 2,
	1,
	-(contentPadTop + contentPadBottom)
)
content.BackgroundTransparency = 1
content.ClipsDescendants = false
content.Parent = panel
	content.BackgroundTransparency = 1
	content.ClipsDescendants = false
	content.Parent = panel

	return panel, content
end

-- ---------------------------------------------------------------------------
-- ScrollingList / GridList / Row
-- ---------------------------------------------------------------------------
function Components.ScrollingList(parent: Instance): (ScrollingFrame, UIListLayout)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Scroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = Theme.Colors.Accent
	scroll.ScrollBarImageTransparency = 0.5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.Parent = parent

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 8)
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = scroll

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	return scroll, layout
end

-- Scrolling grid (design uses 2/3/4/7-column grids in panels).
-- Inner UIPadding keeps first-row/column card strokes from being clipped at
-- the scroll edges (same fix that made the Upgrades grid read cleanly).
function Components.GridList(parent: Instance, columns: number, cellHeight: number): (ScrollingFrame, UIGridLayout)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = Theme.Colors.Accent
	scroll.ScrollBarImageTransparency = 0.5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.Parent = parent

	local inset = 6
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, inset)
	pad.PaddingLeft = UDim.new(0, inset)
	pad.PaddingRight = UDim.new(0, inset + 2) -- extra room for the scrollbar
	pad.PaddingBottom = UDim.new(0, inset)
	pad.Parent = scroll

	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(12, 12)
	-- subtract the horizontal padding so N columns still fit exactly
	grid.CellSize = UDim2.new(1 / columns, -12 - math.ceil((inset * 2 + 2) / columns), 0, cellHeight)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	return scroll, grid
end

-- Responsive 1–2 column grid (desktop = 2, narrow = 1). Returns scroll + updater.
function Components.ResponsiveUpgradeGrid(parent: Instance): (ScrollingFrame, () -> ())
	local layout = Theme.UpgradeLayout
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "UpgradeGrid"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = Theme.Colors.Accent
	scroll.ScrollBarImageTransparency = 0.5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ClipsDescendants = true
	scroll.Parent = parent

	local inset = layout.GridInset
	local scrollPad = Instance.new("UIPadding")
	scrollPad.PaddingTop = UDim.new(0, inset)
	scrollPad.PaddingLeft = UDim.new(0, inset)
	scrollPad.PaddingRight = UDim.new(0, inset + 2)
	scrollPad.PaddingBottom = UDim.new(0, inset)
	scrollPad.Parent = scroll

	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	local function refreshColumns()
		local pad = scroll:FindFirstChildOfClass("UIPadding")
		local padX = if pad then pad.PaddingLeft.Offset + pad.PaddingRight.Offset else 0
		local width = scroll.AbsoluteSize.X - padX
		local columns = if width > 0 and width < layout.MobileBreakpoint
			then layout.ColumnsMobile
			else layout.ColumnsDesktop
		local gap = layout.CardGap
		local cellWidth = if width > 0
			then (width - gap * (columns - 1)) / columns
			else layout.MinCardWidth
		grid.CellPadding = UDim2.fromOffset(gap, gap)
		grid.CellSize = UDim2.fromOffset(math.max(cellWidth, 1), layout.CardHeight + 4)
	end

	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(refreshColumns)
	task.defer(refreshColumns)

	return scroll, refreshColumns
end

-- Glassy list card (design: #101a2e, radius 16, hairline).
function Components.Row(parent: Instance, height: number?): Frame
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, height or 64)
	row.BackgroundColor3 = Theme.Colors.Panel
	applyCorner(row, Theme.CornerRadius)
	hairline(row)
	row.Parent = parent
	return row
end

-- Card for grids (no width adjustment -- grid layout sizes it).
function Components.Card(parent: Instance): Frame
	local card = Instance.new("Frame")
	card.BackgroundColor3 = Theme.Colors.Panel
	applyCorner(card, Theme.CornerRadius)
	hairline(card)
	card.Parent = parent
	return card
end

-- ---------------------------------------------------------------------------
-- ProgressBar (design: dark trough #060a13, radius 8, gradient fill)
-- ---------------------------------------------------------------------------
function Components.ProgressBar(props: {
	Size: UDim2?,
	Position: UDim2?,
	Color: Color3?,
	Parent: Instance?,
}): (Frame, Frame, TextLabel)
	local back = Instance.new("Frame")
	back.Size = props.Size or UDim2.new(1, 0, 0, 14)
	back.Position = props.Position or UDim2.new()
	back.BackgroundColor3 = Theme.Colors.Background
	applyCorner(back, UDim.new(0, 8))
	hairline(back, 0.94)
	outline(back, 2) -- CANDY: dark sticker border on the track
	back.ClipsDescendants = true
	back.Parent = props.Parent

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = props.Color or Theme.Colors.Accent
	applyCorner(fill, UDim.new(0, 8))
	Theme.ApplyGradient(fill, 0.25)
	fill.Parent = back

	-- glossy top highlight on the fill (inset + rounded, so no corner poke)
	local fillSheen = Instance.new("Frame")
	fillSheen.Name = "Sheen"
	fillSheen.AnchorPoint = Vector2.new(0.5, 0)
	fillSheen.Position = UDim2.new(0.5, 0, 0, 1)
	fillSheen.Size = UDim2.new(1, -4, 0.42, 0)
	fillSheen.BackgroundColor3 = Color3.new(1, 1, 1)
	fillSheen.BackgroundTransparency = 0.6
	fillSheen.BorderSizePixel = 0
	fillSheen.Active = false
	fillSheen.ZIndex = 2
	applyCorner(fillSheen, UDim.new(1, 0))
	fillSheen.Parent = fill

	local text = Components.Label({
		Text = "",
		Size = UDim2.fromScale(1, 1),
		TextSize = Theme.TextSizes.Tiny,
		XAlign = Enum.TextXAlignment.Center,
		Parent = back,
	})
	text.TextYAlignment = Enum.TextYAlignment.Center
	text.ZIndex = 2
	text.TextStrokeTransparency = 0.6

	return back, fill, text
end

function Components.SetProgress(fill: Frame, fraction: number, animate: boolean?)
	fraction = math.clamp(fraction, 0, 1)
	if animate and Theme.AnimationsEnabled then
		TweenService:Create(fill, Theme.TweenFast, { Size = UDim2.fromScale(fraction, 1) }):Play()
	else
		fill.Size = UDim2.fromScale(fraction, 1)
	end
end

-- ---------------------------------------------------------------------------
-- StatCapsule (design currency chip: 44px pill, gradient dark bg, colored
-- border, icon chip 32, stacked value + uppercase label)
-- ---------------------------------------------------------------------------
function Components.StatCapsule(props: {
	Name: string,
	Label: string,
	Emoji: string,
	Color: Color3,
	IconId: string?,
	Parent: Instance?,
	LayoutOrder: number?,
}): (Frame, TextLabel)
	local capsule = Instance.new("Frame")
	capsule.Name = props.Name .. "Capsule"
	capsule.AutomaticSize = Enum.AutomaticSize.X
	capsule.Size = UDim2.fromOffset(0, 44)
	capsule.BackgroundColor3 = Theme.Colors.Panel2
	capsule.BackgroundTransparency = 0.07
	capsule.LayoutOrder = props.LayoutOrder or 0
	applyCorner(capsule, UDim.new(0, 22))
	colorStroke(capsule, props.Color, 0.75)
	Theme.ApplyGradient(capsule, 0.12)
	capsule.Parent = props.Parent

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = capsule

	local chip = Components.IconChip({
		Emoji = props.Emoji,
		Color = props.Color,
		Size = 32,
		IconId = props.IconId,
		Parent = capsule,
	})
	chip.Position = UDim2.new(0, 0, 0.5, -16)

	local value = Instance.new("TextLabel")
	value.BackgroundTransparency = 1
	value.AutomaticSize = Enum.AutomaticSize.X
	value.Size = UDim2.new(0, 0, 0, 18)
	value.Position = UDim2.fromOffset(40, 5)
	value.Font = Theme.Font
	value.Text = "0"
	value.TextSize = 14
	value.TextColor3 = Theme.Colors.TextBright
	value.TextXAlignment = Enum.TextXAlignment.Left
	value.Parent = capsule

	local caption = Instance.new("TextLabel")
	caption.BackgroundTransparency = 1
	caption.AutomaticSize = Enum.AutomaticSize.X
	caption.Size = UDim2.new(0, 0, 0, 12)
	caption.Position = UDim2.fromOffset(40, 24)
	caption.Font = Theme.FontBold
	caption.Text = props.Label:upper()
	caption.TextSize = 8
	caption.TextColor3 = Color3.fromRGB(118, 134, 168) -- #7686a8
	caption.TextXAlignment = Enum.TextXAlignment.Left
	caption.Parent = capsule

	return capsule, value
end

-- ---------------------------------------------------------------------------
-- ProfileCard (kept from our layout, restyled to the design language)
-- ---------------------------------------------------------------------------
function Components.ProfileCard(props: {
	Parent: Instance?,
}): {
	Frame: Frame,
	Avatar: ImageLabel,
	NameLabel: TextLabel,
	RankLabel: TextLabel,
	VIPBadge: Frame,
	ProgressFill: Frame,
	ProgressText: TextLabel,
}
	local card = Instance.new("Frame")
	card.Name = "ProfileCard"
	card.Size = UDim2.fromOffset(250, 84)
	card.BackgroundColor3 = Theme.Colors.Panel
	card.BackgroundTransparency = 0.07
	applyCorner(card, Theme.CornerRadius)
	hairline(card)
	Theme.ApplyGradient(card, 0.1)
	card.Parent = props.Parent

	local avatarFrame = Instance.new("Frame")
	avatarFrame.Size = UDim2.fromOffset(60, 60)
	avatarFrame.Position = UDim2.fromOffset(12, 12)
	avatarFrame.BackgroundColor3 = Theme.Colors.Well
	applyCorner(avatarFrame, UDim.new(0, 14))
	colorStroke(avatarFrame, Theme.Colors.Accent, 0.55)
	avatarFrame.Parent = card

	local avatar = Instance.new("ImageLabel")
	avatar.Size = UDim2.fromScale(1, 1)
	avatar.BackgroundTransparency = 1
	avatar.ScaleType = Enum.ScaleType.Crop
	applyCorner(avatar, UDim.new(0, 14))
	avatar.Parent = avatarFrame

	local vipBadge = Instance.new("Frame")
	vipBadge.Name = "VIPBadge"
	vipBadge.Size = UDim2.fromOffset(22, 22)
	vipBadge.AnchorPoint = Vector2.new(1, 0)
	vipBadge.Position = UDim2.new(1, 5, 0, -5)
	vipBadge.BackgroundColor3 = Theme.Colors.VIPGold
	vipBadge.Visible = false
	applyCorner(vipBadge, Theme.CornerRadiusPill)
	colorStroke(vipBadge, Theme.Colors.Navy, 0, 2)
	vipBadge.Parent = avatarFrame
	local vipEmoji = Instance.new("TextLabel")
	vipEmoji.BackgroundTransparency = 1
	vipEmoji.Size = UDim2.fromScale(1, 1)
	vipEmoji.Text = "👑"
	vipEmoji.TextSize = 12
	vipEmoji.Parent = vipBadge

	local nameLabel = Components.Label({
		Text = "Player",
		Size = UDim2.new(1, -92, 0, 20),
		Position = UDim2.fromOffset(82, 11),
		TextSize = 14,
		Color = Theme.Colors.TextBright,
		Parent = card,
	})

	local rankLabel = Components.Label({
		Text = "Ascension 0",
		Size = UDim2.new(1, -92, 0, 14),
		Position = UDim2.fromOffset(82, 32),
		TextSize = 10,
		Bold = false,
		Color = Theme.Colors.Purple,
		Parent = card,
	})

	local _, fill, text = Components.ProgressBar({
		Size = UDim2.new(1, -96, 0, 14),
		Position = UDim2.fromOffset(82, 54),
		Color = Theme.Colors.Purple,
		Parent = card,
	})

	return {
		Frame = card,
		Avatar = avatar,
		NameLabel = nameLabel,
		RankLabel = rankLabel,
		VIPBadge = vipBadge,
		ProgressFill = fill,
		ProgressText = text,
	}
end

return Components
