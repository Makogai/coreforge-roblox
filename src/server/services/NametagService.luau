--!strict
-- NametagService: overhead rank banner above every player (VIP crown,
-- Ascension stars) + replicated attributes the client chat tagger reads.
-- Extend RANK_LINE to add more show-off ranks (event winner, top-10, etc).

local Players = game:GetService("Players")

local NametagService = {}
local Services: any

local VIP_COLOR = Color3.fromRGB(255, 200, 60)
local ASC_COLOR = Color3.fromRGB(200, 100, 255)

local function rankText(player: Player): (string, Color3)
	local parts = {}
	if player:GetAttribute("IsVIP") then
		table.insert(parts, "👑 VIP")
	end
	local ascensions = player:GetAttribute("Ascensions")
	if type(ascensions) == "number" and ascensions > 0 then
		table.insert(parts, `✦ {ascensions}`)
	end
	local color = player:GetAttribute("IsVIP") and VIP_COLOR or ASC_COLOR
	return table.concat(parts, "  "), color
end

local function refreshTag(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local text, color = rankText(player)
	local billboard = head:FindFirstChild("RankTag") :: BillboardGui?
	if text == "" then
		if billboard then
			billboard.Enabled = false
		end
		return
	end
	if not billboard then
		billboard = Instance.new("BillboardGui")
		billboard.Name = "RankTag"
		billboard.Size = UDim2.fromOffset(200, 26)
		billboard.StudsOffset = Vector3.new(0, 2.6, 0) -- above the default name
		billboard.MaxDistance = 100
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.GothamBold
		label.TextSize = 16
		label.TextStrokeTransparency = 0.4
		label.Parent = billboard
		billboard.Parent = head
	end
	billboard.Enabled = true
	local label = billboard:FindFirstChild("Label") :: TextLabel
	label.Text = text
	label.TextColor3 = color
end

local function refreshAttributes(player: Player)
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end
	player:SetAttribute("IsVIP", Services.MonetizationService:GetOwnedPasses(player).VIP == true)
	player:SetAttribute("Ascensions", profile.AscensionCount)
	refreshTag(player)
end

function NametagService:Init(services)
	Services = services
end

function NametagService:Start()
	Services.PlayerDataService.ProfileLoaded:Connect(function(player)
		refreshAttributes(player)
		player.CharacterAdded:Connect(function()
			task.wait(0.5)
			refreshTag(player)
		end)
	end)
	-- periodic refresh catches pass purchases and ascensions mid-session
	task.spawn(function()
		while true do
			task.wait(15)
			for _, player in Players:GetPlayers() do
				if Services.PlayerDataService:IsLoaded(player) then
					refreshAttributes(player)
				end
			end
		end
	end)
end

return NametagService
