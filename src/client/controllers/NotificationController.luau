--!strict
-- NotificationController: toast notifications, server messages, and global
-- rare-hatch announcements. Toasts stack bottom-right and self-dismiss.
--
-- The "Notifications" setting only suppresses AMBIENT toasts (quest
-- progress, passive info). Direct feedback from something the player just
-- did (redeeming a code, claiming mail, a purchase, an error) always shows
-- -- pass forceShow=true for those so players never wonder "did that work?".

local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CompanionConfig = require(Shared.config.CompanionConfig)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)

local NotificationController = {}

local Controllers: any
local container: Frame

local KIND_STYLE: { [string]: { Color: Color3, Emoji: string } } = {
	info = { Color = Theme.Colors.Accent, Emoji = "ℹ️" },
	success = { Color = Theme.Colors.Success, Emoji = "✅" },
	error = { Color = Theme.Colors.Danger, Emoji = "⚠️" },
	reward = { Color = Theme.Colors.Warning, Emoji = "🎁" },
}

function NotificationController:Toast(kind: string, message: string, forceShow: boolean?)
	-- The Notifications toggle only mutes ambient "info" toasts. Rewards,
	-- errors, and success feedback are direct responses to something the
	-- player did (redeem a code, claim mail, sell, trade...) and always show
	-- so nothing feels like it silently failed.
	local Data = Controllers.DataController
	local settings = Data:IsLoaded() and (Data:Get("Settings") or {}) or {}
	if settings.Notifications == false and kind == "info" and not forceShow then
		return
	end

	local style = KIND_STYLE[kind] or KIND_STYLE.info
	if Controllers.SoundController then
		local soundKey = if kind == "error" then "Error" elseif kind == "success" then "QuestComplete" else "Notify"
		Controllers.SoundController:Play(soundKey)
	end

	local toast = Instance.new("Frame")
	toast.Size = UDim2.new(1, 0, 0, 0)
	toast.AutomaticSize = Enum.AutomaticSize.Y
	toast.BackgroundColor3 = Theme.Colors.Panel
	toast.BackgroundTransparency = 0.05
	Components.ApplyCorner(toast)
	Components.ApplyStroke(toast, style.Color)
	Theme.ApplyGradient(toast, 0.12)
	toast.Parent = container

	local accent = Instance.new("Frame")
	accent.Size = UDim2.new(0, 4, 1, -12)
	accent.Position = UDim2.fromOffset(6, 6)
	accent.BackgroundColor3 = style.Color
	Components.ApplyCorner(accent, UDim.new(1, 0))
	accent.Parent = toast

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 18)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = toast

	Components.Label({
		Text = `{style.Emoji} {message}`,
		TextSize = Theme.TextSizes.Small,
		Color = Theme.Colors.TextPrimary,
		Parent = toast,
	})

	if Theme.AnimationsEnabled then
		local scale = Instance.new("UIScale")
		scale.Scale = 0.85
		scale.Parent = toast
		TweenService:Create(scale, Theme.TweenPop, { Scale = 1 }):Play()
	end

	task.delay(4, function()
		if not toast.Parent then
			return
		end
		local fade = TweenService:Create(toast, TweenInfo.new(0.3), { BackgroundTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		toast:Destroy()
	end)
end

function NotificationController:Init(controllers)
	Controllers = controllers
end

function NotificationController:Start()
	local gui = Controllers.UIController:GetScreenGui()
	container = Instance.new("Frame")
	container.Name = "Toasts"
	container.AnchorPoint = Vector2.new(1, 1)
	container.Position = UDim2.new(1, -12, 1, -84)
	container.Size = UDim2.fromOffset(280, 400)
	container.BackgroundTransparency = 1
	container.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.Parent = container

	Remotes.GetEvent("UI", "Notify").OnClientEvent:Connect(function(kind, message)
		NotificationController:Toast(tostring(kind), tostring(message))
	end)

	Remotes.GetEvent("UI", "FloatingText").OnClientEvent:Connect(function(worldPos, text, colorName)
		local color = (Theme.Colors :: any)[colorName] or Theme.Colors.TextPrimary
		Controllers.MiningController:ShowFloatingText(worldPos, text, color)
	end)

	-- Server-wide rare hatch shoutouts (always show -- exciting server event)
	Remotes.GetEvent("Companions", "GlobalHatchAnnounce").OnClientEvent:Connect(function(playerName, companionId, rarity)
		local def = CompanionConfig.Companions[companionId]
		local name = def and def.DisplayName or companionId
		NotificationController:Toast("reward", `🌟 {playerName} hatched a {rarity} {name}!`, true)
	end)
end

return NotificationController
