--!strict
-- TutorialController: top-center banner showing the current tutorial step.
-- Progress/step changes come from the server (UI/TutorialUpdate).

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TutorialConfig = require(Shared.config.TutorialConfig)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)

local TutorialController = {}

local Controllers: any
local banner: Frame?
local bannerText: TextLabel?

local function ensureBanner(): (Frame, TextLabel)
	if banner and bannerText then
		return banner, bannerText
	end
	local gui = Controllers.UIController:GetScreenGui()
	local frame = Instance.new("Frame")
	frame.Name = "TutorialBanner"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, 54)
	frame.Size = UDim2.new(0, 460, 0, 40)
	frame.BackgroundColor3 = Theme.Colors.Panel
	frame.BackgroundTransparency = 0.1
	Components.ApplyCorner(frame)
	Components.ApplyStroke(frame, Theme.Colors.Warning)
	frame.Parent = gui

	local label = Components.Label({
		Text = "",
		Size = UDim2.new(1, -20, 1, 0),
		Position = UDim2.fromOffset(10, 0),
		TextSize = Theme.TextSizes.Small,
		XAlign = Enum.TextXAlignment.Center,
		Parent = frame,
	})
	label.TextYAlignment = Enum.TextYAlignment.Center
	banner, bannerText = frame, label
	return frame, label
end

local function showStep(step: number, completed: boolean)
	local frame, label = ensureBanner()
	if completed then
		frame.Visible = false
		return
	end
	local stepDef = TutorialConfig.Steps[step]
	if stepDef then
		frame.Visible = true
		label.Text = `📘 Tutorial {step}/{#TutorialConfig.Steps}: {stepDef.Text}`
		-- PLACEHOLDER: point a beam/arrow at stepDef.ArrowTarget in the world
	else
		frame.Visible = false
	end
end

function TutorialController:Init(controllers)
	Controllers = controllers
end

function TutorialController:Start()
	Remotes.GetEvent("UI", "TutorialUpdate").OnClientEvent:Connect(showStep)
	Controllers.DataController.Loaded:Connect(function()
		local state = Controllers.DataController:Get("TutorialState")
		if state then
			showStep(state.Step, state.Completed)
		end
	end)
end

return TutorialController
