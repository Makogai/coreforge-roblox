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
local UserInputService = game:GetService("UserInputService")
local GameConfig = require(Shared.config.GameConfig)
local Remotes = require(Shared.modules.Remotes)

local Theme = require(script.Parent.Parent.ui.Theme)
local Components = require(script.Parent.Parent.ui.Components)

local SettingsController = {}

local Controllers: any
local toggleSetters: { [string]: (boolean) -> () } = {}
local sliderSetters: { [string]: (number) -> () } = {}

local SECTIONS = {
	{
		Title = "AUDIO",
		Items = {
			{ Key = "Music", Label = "Music" },
			{ Key = "MusicVolume", Label = "Music Volume", Kind = "Slider" },
			{ Key = "SFX", Label = "Sound Effects" },
			{ Key = "SFXVolume", Label = "SFX Volume", Kind = "Slider" },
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
	if Controllers.MusicController then
		Controllers.MusicController:SetEnabled(settings.Music ~= false)
		if Controllers.MusicController.SetVolume then
			Controllers.MusicController:SetVolume(if type(settings.MusicVolume) == "number" then settings.MusicVolume else 1)
		end
	end
	if Controllers.SoundController then
		if Controllers.SoundController.SetSfxEnabled then
			Controllers.SoundController:SetSfxEnabled(settings.SFX ~= false)
		else
			Controllers.SoundController:SetEnabled(settings.SFX ~= false)
		end
		if Controllers.SoundController.SetSfxVolume then
			Controllers.SoundController:SetSfxVolume(if type(settings.SFXVolume) == "number" then settings.SFXVolume else 1)
		end
	end
end

local function refresh()
	local Data = Controllers.DataController
	local settings = Data:Get("Settings") or {}
	applyGlobalEffects(settings)
	for key, setFn in toggleSetters do
		setFn(settings[key] ~= false)
	end
	for key, setFn in sliderSetters do
		local value = settings[key]
		setFn(if type(value) == "number" then value else 1)
	end
end

local function buildVolumeSlider(parent: Instance, key: string, value: number, onChanged: (number) -> ())
	local track = Instance.new("TextButton")
	track.AnchorPoint = Vector2.new(1, 0.5)
	track.Position = UDim2.new(1, -14, 0.5, 0)
	track.Size = UDim2.fromOffset(132, 18)
	track.Text = ""
	track.AutoButtonColor = false
	track.BackgroundColor3 = Theme.Colors.Raised
	Components.ApplyCorner(track, UDim.new(1, 0))
	Components.Outline(track, 2)
	track.Parent = parent

	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Theme.Colors.Accent
	fill.Size = UDim2.fromScale(math.clamp(value, 0, 1), 1)
	fill.Parent = track
	Components.ApplyCorner(fill, UDim.new(1, 0))

	local label = Components.Label({
		Text = `{math.floor(math.clamp(value, 0, 1) * 100)}%`,
		Size = UDim2.fromScale(1, 1),
		TextSize = 10,
		Color = Color3.new(1, 1, 1),
		XAlign = Enum.TextXAlignment.Center,
		Parent = track,
	})
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.ZIndex = track.ZIndex + 2

	local dragging = false
	local current = math.clamp(value, 0, 1)
	local function setValue(v: number, fire: boolean)
		current = math.clamp(v, 0, 1)
		fill.Size = UDim2.fromScale(current, 1)
		label.Text = `{math.floor(current * 100)}%`
		if fire then
			onChanged(current)
		end
	end
	local function updateFromX(x: number)
		local rel = (x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1)
		setValue(rel, true)
	end

	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			updateFromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			updateFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)

	sliderSetters[key] = function(v: number)
		setValue(v, false)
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

			if item.Kind == "Slider" then
				local settings = Controllers.DataController:Get("Settings") or {}
				local initial = settings[item.Key]
				buildVolumeSlider(row, item.Key, if type(initial) == "number" then initial else 1, function(newValue)
					local current = Controllers.DataController:Get("Settings") or {}
					local preview = table.clone(current)
					preview[item.Key] = newValue
					applyGlobalEffects(preview)
					Remotes.GetEvent("UI", "UpdateSetting"):FireServer(item.Key, newValue)
				end)
				continue
			end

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
