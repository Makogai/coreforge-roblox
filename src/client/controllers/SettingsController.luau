--!strict
-- SettingsController: Settings modal (design: grouped sections with accent
-- headers -- AUDIO / DISPLAY & GAMEPLAY / SOCIAL -- polished toggle switches,
-- and the promo-code redeem box pinned at the BOTTOM).
-- Persistence is server-side (whitelisted keys only, see PlayerDataService).
-- Toggles with real client-side effects:
--   UIAnimations  -> Theme.AnimationsEnabled (every component reads this)
--   LowGraphics   -> Theme.LowGraphics (skips gradients/glows/pet lights)
--   FloatingNumbers -> MiningController's damage/reward popups
--   ShowOtherPets -> CompanionController renders only YOUR pets when off
--   Notifications -> NotificationController suppresses ambient toasts
--   ShowQuestTracker -> HUD right-side quest tracker visibility

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.config.GameConfig)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)

local SettingsController = {}

local Controllers: any
local toggleSetters: { [string]: (boolean) -> () } = {}

local SECTIONS = {
	{
		Title = "AUDIO",
		Items = {
			{ Key = "Music", Label = "Music" },
			{ Key = "SFX", Label = "Sound Effects" },
		},
	},
	{
		Title = "DISPLAY & GAMEPLAY",
		Items = {
			{ Key = "UIAnimations", Label = "UI Animations" },
			{ Key = "FloatingNumbers", Label = "Floating Damage Numbers" },
			{ Key = "LowGraphics", Label = "Low Graphics Mode" },
			{ Key = "ShowQuestTracker", Label = "Show Quest Tracker" },
		},
	},
	{
		Title = "SOCIAL",
		Items = {
			{ Key = "ShowOtherPets", Label = "Show Other Players' Pets" },
			{ Key = "Notifications", Label = "Notifications" },
			{ Key = "TradesEnabled", Label = "Allow Trade Requests" },
		},
	},
}

local function applyGlobalEffects(settings: any)
	Theme.AnimationsEnabled = settings.UIAnimations ~= false
	Theme.LowGraphics = settings.LowGraphics == true
end

local function refresh()
	local Data = Controllers.DataController
	local settings = Data:Get("Settings") or {}
	applyGlobalEffects(settings)
	for key, setFn in toggleSetters do
		setFn(settings[key] ~= false)
	end
end

local function buildPanel(parent: Instance): Frame
	local panel, content = Components.Panel({
		Title = "Settings",
		Subtitle = Theme.PanelSubtitles.Settings,
		Emoji = Theme.EmojiIcons.Settings,
		Accent = Theme.Colors.Slate,
		Size = UDim2.fromScale(0.42, 0.82),
		Parent = parent,
		OnClose = function()
			Controllers.UIController:ClosePanel("Settings")
		end,
	})

	-- scrollable settings; code box pinned below
	local scrollHolder = Instance.new("Frame")
	scrollHolder.Size = UDim2.new(1, 0, 1, -104)
	scrollHolder.BackgroundTransparency = 1
	scrollHolder.Parent = content
	local scroll = Components.ScrollingList(scrollHolder)

	local order = 0
	for _, section in SECTIONS do
		order += 1
		local header = Instance.new("Frame")
		header.Size = UDim2.new(1, -8, 0, 26)
		header.BackgroundTransparency = 1
		header.LayoutOrder = order
		header.Parent = scroll
		Components.Label({
			Text = section.Title,
			Size = UDim2.fromScale(1, 1),
			TextSize = 10,
			Color = Theme.Colors.Accent,
			Parent = header,
		}).TextYAlignment = Enum.TextYAlignment.Bottom

		for _, item in section.Items do
			if item.Key == "TradesEnabled" and not GameConfig.Flags.TradingEnabled then
				continue -- trading is dormant; hide its opt-out toggle
			end
			order += 1
			local row = Components.Row(scroll, 44)
			row.Size = UDim2.new(1, -8, 0, 44)
			row.LayoutOrder = order
			Components.Label({
				Text = item.Label,
				Size = UDim2.new(0.7, 0, 1, 0),
				Position = UDim2.fromOffset(14, 0),
				TextSize = 12,
				Bold = false,
				Color = Color3.fromRGB(195, 206, 230),
				Parent = row,
			}).TextYAlignment = Enum.TextYAlignment.Center

			local _, setFn = Components.ToggleSwitch({
				Value = true,
				Position = UDim2.new(1, -58, 0.5, -12),
				Parent = row,
				OnToggle = function(newValue)
					local Data = Controllers.DataController
					local current = Data:Get("Settings") or {}
					local preview = table.clone(current)
					preview[item.Key] = newValue
					applyGlobalEffects(preview) -- instant local feedback
					Remotes.GetEvent("UI", "UpdateSetting"):FireServer(item.Key, newValue)
				end,
			})
			toggleSetters[item.Key] = setFn
		end
	end

	-- promo code redeem, pinned at the bottom (design request)
	local codeBox = Instance.new("Frame")
	codeBox.Size = UDim2.new(1, 0, 0, 92)
	codeBox.Position = UDim2.new(0, 0, 1, -94)
	codeBox.BackgroundColor3 = Theme.Colors.Panel
	codeBox.BackgroundTransparency = 0.04
	Components.ApplyCorner(codeBox, UDim.new(0, 14))
	Components.ColorStroke(codeBox, Theme.Colors.Gold, 0.6)
	codeBox.Parent = content

	Components.Label({
		Text = "🎟️ REDEEM CODE",
		Size = UDim2.new(1, -28, 0, 16),
		Position = UDim2.fromOffset(14, 10),
		TextSize = 10,
		Color = Theme.Colors.Gold,
		Parent = codeBox,
	})
	local codeInput = Components.TextInput({
		Placeholder = "Enter code...",
		Size = UDim2.new(1, -136, 0, 38),
		Position = UDim2.fromOffset(14, 38),
		Parent = codeBox,
	})
	Components.Button({
		Text = "REDEEM",
		Variant = "gold",
		Size = UDim2.fromOffset(100, 38),
		Position = UDim2.new(1, -114, 0, 38),
		TextSize = 12,
		Parent = codeBox,
		OnClick = function()
			if #codeInput.Text > 0 then
				Remotes.GetEvent("Codes", "Redeem"):FireServer(codeInput.Text)
				codeInput.Text = ""
			end
		end,
	})

	panel.Visible = false
	return panel
end

function SettingsController:Init(controllers)
	Controllers = controllers
end

function SettingsController:Start()
	Controllers.UIController:RegisterPanel("Settings", buildPanel, {
		Icon = "Settings", Label = "Settings", Placement = "Utility",
		OnOpen = refresh,
	})
	Controllers.DataController.Changed:Connect(function(key: string)
		if key == "Settings" then
			refresh()
		end
	end)
	Controllers.DataController.Loaded:Connect(function()
		applyGlobalEffects(Controllers.DataController:Get("Settings") or {})
	end)

	Remotes.GetEvent("Codes", "RedeemResult").OnClientEvent:Connect(function(ok, message)
		Controllers.NotificationController:Toast(ok and "reward" or "error", tostring(message), true)
	end)
end

return SettingsController
