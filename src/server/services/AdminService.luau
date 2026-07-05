--!strict
-- AdminService: owner/whitelist-only debug + event tools. Every command is
-- re-validated server-side (isAdmin) -- non-admin chat is ignored entirely.
--
-- HOW TO USE:
--   1. Paste your Roblox UserId into ADMIN_IDS below. (The game creator is
--      always an admin automatically, so in your own place it just works.)
--   2. In-game, type in chat:
--        /give <currency> <amount> [player]   e.g.  /give Gems 500
--        /givepet <PetId> [player]            e.g.  /givepet AuroraFox
--        /givepass <PassKey> [player]         e.g.  /givepass VIP
--        /setasc <n> [player]                 e.g.  /setasc 25
--        /adminhelp
--      Omit [player] to target yourself; otherwise pass a name / partial name.
--   Currencies: Coins, Gems (=FC), Energy, CoreShards, EventTokens.
--   Pass keys:  VIP, AutoSell, DoubleEnergy, DoubleCoins, ExtraCompanionSlots,
--               FastHatch, TripleHatch.
--
-- This is the hook for future "admin abuse" events too: call the same granting
-- services from a server-validated path.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CurrencyConfig = require(Shared.config.CurrencyConfig)

local AdminService = {}
local Services: any

-- ██ PASTE YOUR ADMIN USERIDS HERE ██
local ADMIN_IDS: { [number]: boolean } = {
	-- [123456789] = true,
}

local function isAdmin(player: Player): boolean
	if ADMIN_IDS[player.UserId] then
		return true
	end
	-- the game's creator is always an admin (user-owned places)
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then
		return true
	end
	return false
end

local function resolveTarget(sender: Player, name: string?): Player?
	if not name or name == "" then
		return sender
	end
	local q = name:gsub("^@", ""):lower()
	for _, p in Players:GetPlayers() do
		local pn, dn = p.Name:lower(), p.DisplayName:lower()
		if pn == q or dn == q or pn:sub(1, #q) == q then
			return p
		end
	end
	return nil
end

local function notify(player: Player, kind: string, msg: string)
	Services.NotifyService:Notify(player, kind, msg)
end

local function handle(sender: Player, parts: { string })
	local cmd = parts[1]:lower()
	if cmd == "/adminhelp" then
		notify(sender, "info", "/give <cur> <amt> | /givepet <id> | /givepass <key> | /setasc <n> [player]")
	elseif cmd == "/give" then
		local currency = parts[2]
		local amount = tonumber(parts[3])
		local target = resolveTarget(sender, parts[4])
		if not currency or not CurrencyConfig[currency] or not amount or not target then
			notify(sender, "error", "Usage: /give <Currency> <amount> [player]")
			return
		end
		Services.PlayerDataService:AddCurrency(target, currency, math.floor(amount))
		notify(sender, "reward", `Gave {math.floor(amount)} {currency} to {target.DisplayName}.`)
	elseif cmd == "/givepet" then
		local petId = parts[2]
		local target = resolveTarget(sender, parts[3])
		if not petId or not target then
			notify(sender, "error", "Usage: /givepet <PetId> [player]")
			return
		end
		if Services.CompanionService:GivePet(target, petId) then
			notify(sender, "reward", `Gave pet {petId} to {target.DisplayName}.`)
		else
			notify(sender, "error", `Unknown pet id: {petId}`)
		end
	elseif cmd == "/givepass" then
		local passKey = parts[2]
		local target = resolveTarget(sender, parts[3])
		if not passKey or not target then
			notify(sender, "error", "Usage: /givepass <PassKey> [player]")
			return
		end
		if Services.MonetizationService:GrantPassFlag(target, passKey) then
			notify(sender, "reward", `Gave pass {passKey} to {target.DisplayName}.`)
		else
			notify(sender, "error", `Unknown pass: {passKey}`)
		end
	elseif cmd == "/setasc" then
		local n = tonumber(parts[2])
		local target = resolveTarget(sender, parts[3])
		if not n or not target then
			notify(sender, "error", "Usage: /setasc <n> [player]")
			return
		end
		local amount = math.max(0, math.floor(n))
		Services.PlayerDataService:Update(target, function(p)
			p.AscensionCount = amount
		end, { "AscensionCount" })
		target:SetAttribute("Ascensions", amount) -- immediate nametag refresh
		notify(sender, "reward", `Set {target.DisplayName} ascensions to {amount}.`)
	end
end

local function hookPlayer(player: Player)
	player.Chatted:Connect(function(message)
		if message:sub(1, 1) ~= "/" or not isAdmin(player) then
			return
		end
		local parts = {}
		for token in message:gmatch("%S+") do
			table.insert(parts, token)
		end
		if #parts > 0 then
			local ok = pcall(handle, player, parts)
			if not ok then
				notify(player, "error", "Admin command failed (check args).")
			end
		end
	end)
end

function AdminService:Init(services)
	Services = services
end

function AdminService:Start()
	Players.PlayerAdded:Connect(hookPlayer)
	for _, player in Players:GetPlayers() do
		hookPlayer(player)
	end
end

return AdminService
