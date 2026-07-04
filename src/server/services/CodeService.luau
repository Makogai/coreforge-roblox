--!strict
-- CodeService: promo code redemption. Case-insensitive, once per player,
-- server-validated (active flag + expiry), rewards via QuestService.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CodesConfig = require(Shared.config.CodesConfig)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)

local CodeService = {}
local Services: any
local limiter = RateLimiter.new()
local resultRemote: RemoteEvent

function CodeService:Redeem(player: Player, input: any)
	if type(input) ~= "string" or #input == 0 or #input > 30 then
		return
	end
	if not limiter:Allow(player.UserId, "GiftAction") then
		return
	end
	local profile = Services.PlayerDataService:Get(player)
	if not profile then
		return
	end
	local code = input:upper():gsub("%s+", "")
	local def = CodesConfig.Codes[code]
	if not def or not def.Active then
		resultRemote:FireClient(player, false, "Invalid code!")
		return
	end
	if def.ExpiresUnix and os.time() > def.ExpiresUnix then
		resultRemote:FireClient(player, false, "That code has expired!")
		return
	end
	if profile.RedeemedCodes[code] then
		resultRemote:FireClient(player, false, "Code already redeemed!")
		return
	end
	Services.PlayerDataService:Update(player, function(p)
		p.RedeemedCodes[code] = true
	end, { "RedeemedCodes" })
	Services.QuestService:GrantReward(player, def.Reward)
	resultRemote:FireClient(player, true, `Code {code} redeemed!`)
end

function CodeService:Init(services)
	Services = services
	resultRemote = Remotes.GetEvent("Codes", "RedeemResult")
end

function CodeService:Start()
	Remotes.GetEvent("Codes", "Redeem").OnServerEvent:Connect(function(player, input)
		CodeService:Redeem(player, input)
	end)
end

return CodeService
