--!strict
-- MailService: global reward mail (MailConfig) + changelog seen-tracking.
-- Claims are validated server-side and granted through QuestService:GrantReward.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MailConfig = require(Shared.config.MailConfig)
local ChangelogConfig = require(Shared.config.ChangelogConfig)
local Remotes = require(Shared.modules.Remotes)
local RateLimiter = require(Shared.modules.RateLimiter)

local MailService = {}
local Services: any
local limiter = RateLimiter.new()

local function findMail(mailId: string)
	for _, mail in MailConfig.Mails do
		if mail.Id == mailId then
			return mail
		end
	end
	return nil
end

function MailService:ClaimMail(player: Player, mailId: any)
	if type(mailId) ~= "string" or not limiter:Allow(player.UserId, "QuestClaim") then
		return
	end
	local profile = Services.PlayerDataService:Get(player)
	local mail = findMail(mailId)
	if not profile or not mail then
		return
	end
	if profile.ClaimedMail[mailId] then
		return -- already claimed
	end
	if mail.ExpiresUnix and os.time() > mail.ExpiresUnix then
		Services.NotifyService:Notify(player, "error", "That mail has expired!")
		return
	end
	Services.PlayerDataService:Update(player, function(p)
		p.ClaimedMail[mailId] = true
	end, { "ClaimedMail" })
	if mail.Reward then
		Services.QuestService:GrantReward(player, mail.Reward)
	end
	Services.NotifyService:Notify(player, "reward", `Mail claimed: {mail.Title}`)
end

function MailService:Init(services)
	Services = services
end

function MailService:Start()
	Remotes.GetEvent("Mail", "ClaimMail").OnServerEvent:Connect(function(player, mailId)
		MailService:ClaimMail(player, mailId)
	end)

	Remotes.GetEvent("Mail", "MarkChangelogSeen").OnServerEvent:Connect(function(player, version)
		if type(version) ~= "string" or #version > 20 then
			return
		end
		-- only accept versions that actually exist in the changelog
		for _, entry in ChangelogConfig.Entries do
			if entry.Version == version then
				Services.PlayerDataService:Update(player, function(p)
					p.LastSeenChangelog = version
				end, { "LastSeenChangelog" })
				return
			end
		end
	end)
end

return MailService
