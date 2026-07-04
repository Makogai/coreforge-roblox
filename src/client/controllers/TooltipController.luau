--!strict
-- TooltipController: single global floating tooltip. Any controller can call
-- TooltipController:Attach(guiObject, textFn) to get hover (desktop) and
-- tap-to-toggle (mobile) tooltip behavior for free.

local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)

local TooltipController = {}

local Controllers: any
local tooltipGui: Frame
local tooltipLabel: TextLabel
local visible = false

local function positionNear(target: GuiObject)
	local absPos = target.AbsolutePosition
	local absSize = target.AbsoluteSize
	tooltipGui.Position = UDim2.fromOffset(absPos.X + absSize.X / 2, absPos.Y - 8)
end

function TooltipController:Show(text: string, target: GuiObject)
	tooltipLabel.Text = text
	positionNear(target)
	tooltipGui.Visible = true
	visible = true
end

function TooltipController:Hide()
	tooltipGui.Visible = false
	visible = false
end

-- Attach hover (PC) + tap-to-toggle (mobile) tooltip behavior to any GuiObject.
-- textFn is called fresh each time so callers can show live/updating info.
function TooltipController:Attach(target: GuiObject, textFn: () -> string)
	target.MouseEnter:Connect(function()
		if not UserInputService.TouchEnabled or UserInputService.MouseEnabled then
			TooltipController:Show(textFn(), target)
		end
	end)
	target.MouseLeave:Connect(function()
		TooltipController:Hide()
	end)
	if target:IsA("GuiButton") then
		target.Activated:Connect(function()
			if UserInputService.TouchEnabled then
				if visible then
					TooltipController:Hide()
				else
					TooltipController:Show(textFn(), target)
					task.delay(2.5, function()
						if tooltipLabel.Text == textFn() then
							TooltipController:Hide()
						end
					end)
				end
			end
		end)
	end
end

function TooltipController:Init(controllers)
	Controllers = controllers
end

function TooltipController:Start()
	local gui = Controllers.UIController:GetScreenGui()

	tooltipGui = Instance.new("Frame")
	tooltipGui.Name = "Tooltip"
	tooltipGui.AnchorPoint = Vector2.new(0.5, 1)
	tooltipGui.AutomaticSize = Enum.AutomaticSize.XY
	tooltipGui.Size = UDim2.fromOffset(0, 0)
	tooltipGui.BackgroundColor3 = Theme.Colors.Backdrop
	tooltipGui.BackgroundTransparency = 0.05
	tooltipGui.Visible = false
	tooltipGui.ZIndex = 100
	Components.ApplyCorner(tooltipGui, Theme.CornerRadiusSmall)
	Components.ApplyStroke(tooltipGui, Theme.Colors.Accent)
	tooltipGui.Parent = gui

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = tooltipGui

	tooltipLabel = Components.Label({
		Text = "",
		TextSize = Theme.TextSizes.Small,
		Parent = tooltipGui,
	})
	tooltipLabel.ZIndex = 101
end

return TooltipController
