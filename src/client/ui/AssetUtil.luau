--!strict
-- AssetUtil: resolve UI asset ids and apply image backgrounds/icons with fallbacks.

export type ImageSpec = { Id: string }?

local AssetUtil = {}

function AssetUtil.ResolveId(spec: ImageSpec): string?
	if spec and spec.Id and spec.Id ~= "" and spec.Id ~= "rbxassetid://0" then
		return spec.Id
	end
	return nil
end

function AssetUtil.ClearAssetBackground(target: GuiObject)
	local existing = target:FindFirstChild("AssetBackground")
	if existing then
		existing:Destroy()
	end
end

function AssetUtil.ApplyBackground(
	target: GuiObject,
	spec: ImageSpec,
	fallbackColor: Color3,
	fallbackTransparency: number?,
	sliceCenter: Rect?
): ImageLabel?
	AssetUtil.ClearAssetBackground(target)
	local id = AssetUtil.ResolveId(spec)
	if not id then
		if target:IsA("Frame") then
			local frame = target :: Frame
			frame.BackgroundColor3 = fallbackColor
			frame.BackgroundTransparency = fallbackTransparency or 0.07
		elseif target:IsA("TextButton") then
			local button = target :: TextButton
			button.BackgroundColor3 = fallbackColor
			button.BackgroundTransparency = fallbackTransparency or 0.07
		end
		return nil
	end
	local bg = Instance.new("ImageLabel")
	bg.Name = "AssetBackground"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundTransparency = 1
	bg.Image = id
	bg.ScaleType = Enum.ScaleType.Stretch
	bg.ZIndex = 0
	if sliceCenter then
		bg.ScaleType = Enum.ScaleType.Slice
		bg.SliceCenter = sliceCenter
	end
	bg.Parent = target
	if target:IsA("Frame") then
		local frame = target :: Frame
		frame.BackgroundTransparency = 1
	elseif target:IsA("TextButton") then
		local button = target :: TextButton
		button.BackgroundTransparency = 1
	end
	return bg
end

function AssetUtil.ApplyNineSlice(
	target: GuiObject,
	spec: ImageSpec,
	fallbackColor: Color3,
	sliceCenter: Rect
): ImageLabel?
	return AssetUtil.ApplyBackground(target, spec, fallbackColor, 0.04, sliceCenter)
end

function AssetUtil.ApplyOverlay(target: GuiObject, spec: ImageSpec, transparency: number?): ImageLabel?
	local id = AssetUtil.ResolveId(spec)
	if not id then
		return nil
	end
	local overlay = Instance.new("ImageLabel")
	overlay.Name = "AssetOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundTransparency = 1
	overlay.Image = id
	overlay.ImageTransparency = transparency or 0.15
	overlay.ScaleType = Enum.ScaleType.Stretch
	overlay.ZIndex = 1
	overlay.Parent = target
	return overlay
end

function AssetUtil.ApplyIcon(props: {
	Parent: Instance,
	IconSpec: ImageSpec,
	Emoji: string,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	ZIndex: number?,
}): GuiObject
	local id = AssetUtil.ResolveId(props.IconSpec)
	if id then
		local image = Instance.new("ImageLabel")
		image.Name = "Icon"
		image.BackgroundTransparency = 1
		image.Size = props.Size
		image.Position = props.Position or UDim2.fromScale(0.5, 0.5)
		image.AnchorPoint = props.AnchorPoint or Vector2.new(0.5, 0.5)
		image.Image = id
		image.ScaleType = Enum.ScaleType.Fit
		image.ZIndex = props.ZIndex or 2
		image.Parent = props.Parent
		return image
	end
	local glyph = Instance.new("TextLabel")
	glyph.Name = "IconGlyph"
	glyph.BackgroundTransparency = 1
	glyph.Size = props.Size
	glyph.Position = props.Position or UDim2.fromScale(0.5, 0.5)
	glyph.AnchorPoint = props.AnchorPoint or Vector2.new(0.5, 0.5)
	glyph.Font = Enum.Font.GothamBold
	glyph.Text = props.Emoji
	glyph.TextScaled = true
	glyph.ZIndex = props.ZIndex or 2
	glyph.Parent = props.Parent
	return glyph
end

return AssetUtil
