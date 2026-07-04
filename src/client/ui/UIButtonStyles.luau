--!strict
-- UIButtonStyles: image-backed buttons with normal/hover/pressed fallbacks.

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
local UIAssets = require(script.Parent.UIAssets)
local AssetUtil = require(script.Parent.AssetUtil)

export type StyleSpec = {
	Normal: { Id: string }?,
	Hover: { Id: string }?,
	Pressed: { Id: string }?,
	Disabled: { Id: string }?,
	FallbackColor: Color3,
	FallbackTextColor: Color3?,
	SliceCenter: Rect?,
}

local UIButtonStyles = {}

local PRESETS: { [string]: StyleSpec } = {
	GoldAction = {
		Normal = UIAssets.Frames.ActionButtonGold,
		Hover = UIAssets.Frames.ActionButtonGoldHover,
		FallbackColor = Theme.Colors.Gold,
		FallbackTextColor = Theme.Colors.TextOnGold,
		SliceCenter = Theme.Simulator.NineSliceCenter,
	},
	CyanAction = {
		Normal = UIAssets.Frames.ActionButtonGold,
		FallbackColor = Theme.Colors.Accent,
		FallbackTextColor = Theme.Colors.TextOnAccent,
		SliceCenter = Theme.Simulator.NineSliceCenter,
	},
	Ghost = {
		Normal = UIAssets.Frames.ListRow,
		FallbackColor = Theme.Colors.Raised,
		FallbackTextColor = Theme.Colors.TextSoft,
		SliceCenter = Theme.Simulator.NineSliceCenter,
	},
	Utility = {
		Normal = UIAssets.Frames.UtilityButton,
		Hover = UIAssets.Frames.UtilityButtonHover,
		FallbackColor = Theme.Colors.Panel,
		FallbackTextColor = Theme.Colors.TextBright,
	},
	NavSelected = {
		Normal = UIAssets.Frames.SideMenuSelected,
		FallbackColor = Theme.Colors.Accent,
		FallbackTextColor = Theme.Colors.TextOnAccent,
		SliceCenter = Theme.Simulator.NineSliceCenter,
	},
	Plus = {
		Normal = UIAssets.Frames.UtilityButton,
		Hover = UIAssets.Frames.UtilityButtonHover,
		FallbackColor = Theme.Colors.Raised,
		FallbackTextColor = Theme.Colors.Accent,
	},
}

function UIButtonStyles.GetPreset(name: string): StyleSpec?
	return PRESETS[name]
end

local function applyCorner(instance: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
end

function UIButtonStyles.Create(props: {
	Text: string?,
	Size: UDim2,
	Position: UDim2?,
	Parent: Instance?,
	Style: StyleSpec | string,
	TextSize: number?,
	OnClick: (() -> ())?,
}): TextButton
	local style: StyleSpec
	if typeof(props.Style) == "string" then
		style = PRESETS[props.Style :: string] or PRESETS.Ghost
	else
		style = props.Style :: StyleSpec
	end

	local button = Instance.new("TextButton")
	button.Size = props.Size
	button.Position = props.Position or UDim2.new()
	button.BackgroundColor3 = style.FallbackColor
	button.BackgroundTransparency = 0.05
	button.Font = Theme.Font
	button.Text = props.Text or ""
	button.TextSize = props.TextSize or Theme.TextSizes.Small
	button.TextColor3 = style.FallbackTextColor or Theme.Colors.TextPrimary
	button.AutoButtonColor = false
	applyCorner(button, 12)
	button.Parent = props.Parent

	AssetUtil.ApplyNineSlice(button, style.Normal, style.FallbackColor, style.SliceCenter or Theme.Simulator.NineSliceCenter)

	button.MouseEnter:Connect(function()
		if style.Hover then
			AssetUtil.ClearAssetBackground(button)
			AssetUtil.ApplyNineSlice(button, style.Hover, Theme.Lighten(style.FallbackColor, 0.08), style.SliceCenter or Theme.Simulator.NineSliceCenter)
		elseif Theme.AnimationsEnabled then
			TweenService:Create(button, Theme.TweenFast, { BackgroundTransparency = 0 }):Play()
		end
	end)
	button.MouseLeave:Connect(function()
		AssetUtil.ClearAssetBackground(button)
		AssetUtil.ApplyNineSlice(button, style.Normal, style.FallbackColor, style.SliceCenter or Theme.Simulator.NineSliceCenter)
	end)

	if props.OnClick then
		button.Activated:Connect(function()
			if Theme.AnimationsEnabled then
				local scale = button:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
				scale.Parent = button
				scale.Scale = 0.92
				TweenService:Create(scale, Theme.TweenFast, { Scale = 1 }):Play()
			end
			props.OnClick()
		end)
	end

	return button
end

return UIButtonStyles
