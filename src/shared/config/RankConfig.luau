--!strict
-- RankConfig: the player rank/title ladder. Ranks are DERIVED (never saved):
-- the highest tier whose requirements are ALL met, computed from lifetime
-- stats + achievements. Shown above heads (NametagService), in chat
-- (ChatTagController) and in the Ranks panel (RanksController).
--
-- Helpers here are pure so server (profile) and client (DataController
-- snapshot) evaluate ranks with identical logic.

export type RankRequirements = {
	LifetimeCoins: number?,
	LifetimeEnergy: number?,
	Ascensions: number?,
	HatchCount: number?,
	AchievementCount: number?,
}

export type RankDef = {
	Id: string,
	Title: string,
	Emoji: string,
	Color: Color3,
	Requirements: RankRequirements,
	-- optional pasteable title graphic (rbxassetid://...). When set, the overhead
	-- shows this image INSTEAD of the text pill. Recommended ~300x80 transparent.
	TitleImage: string?,
	-- optional aura VFX template name (e.g. "VFX/EmberAura") -> a ParticleEmitter
	-- or Model under ReplicatedStorage/Assets/VFX. Empty = a procedural
	-- rank-colored particle aura (AuraService). Higher ranks get denser auras.
	Aura: string?,
}

export type RankStats = {
	LifetimeCoins: number,
	LifetimeEnergy: number,
	Ascensions: number,
	HatchCount: number,
	AchievementCount: number,
}

-- Ordered ladder: tier 1 has no requirements (everyone holds it).
-- Requirements are cumulative in spirit -- EvaluateTier walks the array and
-- returns the LAST tier whose requirements are met, so keep them ascending.
local Ranks: { RankDef } = {
	{
		Id = "Drifter", Title = "Drifter", Emoji = "🍃",
		Color = Color3.fromRGB(139, 152, 184),
		Requirements = {},
	},
	{
		Id = "Prospector", Title = "Prospector", Emoji = "⛏️",
		Color = Color3.fromRGB(70, 220, 140),
		Requirements = { LifetimeCoins = 2_500 },
	},
	{
		Id = "Miner", Title = "Miner", Emoji = "🪨",
		Color = Color3.fromRGB(60, 231, 255),
		Requirements = { LifetimeCoins = 25_000, LifetimeEnergy = 10_000 },
	},
	{
		Id = "Forgehand", Title = "Forgehand", Emoji = "🔥",
		Color = Color3.fromRGB(255, 140, 80),
		Requirements = { LifetimeCoins = 150_000, HatchCount = 5 },
	},
	{
		Id = "Islander", Title = "Islander", Emoji = "🏝️",
		Color = Color3.fromRGB(77, 141, 255),
		Requirements = { LifetimeCoins = 750_000, AchievementCount = 3 },
	},
	{
		Id = "Ascendant", Title = "Ascendant", Emoji = "💠",
		Color = Color3.fromRGB(176, 131, 255),
		Requirements = { Ascensions = 1, LifetimeCoins = 2_000_000 },
	},
	{
		Id = "Corebreaker", Title = "Corebreaker", Emoji = "💥",
		Color = Color3.fromRGB(255, 194, 71),
		Requirements = { Ascensions = 3, HatchCount = 25, AchievementCount = 8 },
	},
	{
		Id = "Grandforger", Title = "Grandforger", Emoji = "👑",
		Color = Color3.fromRGB(255, 110, 175),
		Requirements = { Ascensions = 6, LifetimeCoins = 20_000_000 },
	},
	{
		Id = "IsleLegend", Title = "Isle Legend", Emoji = "🌟",
		Color = Color3.fromRGB(255, 80, 95),
		Requirements = { Ascensions = 10, LifetimeCoins = 100_000_000, AchievementCount = 15 },
	},
}

-- ██ PASTE RANK TITLE GRAPHICS HERE (optional) ███████████████████████████████
-- Key = rank Id. When set, the overhead shows this image instead of the text
-- pill. Make a transparent PNG per rank (~300x80), upload, paste the id here.
local TitleImages: { [string]: string } = {
	Drifter = "rbxassetid://109736002993077",
	Prospector = "rbxassetid://129776748890062",
	Miner = "rbxassetid://124476298546736",
	Forgehand = "rbxassetid://93574924552316",
	Islander = "rbxassetid://74922502868256",
	Ascendant = "rbxassetid://72528680949238",
	Corebreaker = "rbxassetid://79516907093760",
	Grandforger = "rbxassetid://113830272434850",
	IsleLegend = "rbxassetid://134627101876977",
}
for _, def in Ranks do
	def.TitleImage = TitleImages[def.Id]
end

-- ██ PASTE RANK AURA VFX HERE (optional) █████████████████████████████████████
-- Key = rank Id. Value = a template name under ReplicatedStorage/Assets/VFX
-- (a ParticleEmitter or a small Model). Leave empty for the built-in procedural
-- rank-colored aura. Ranks tier 1 (Drifter) never show an aura.
local Auras: { [string]: string } = {
	Ascendant = "VFX/AscendantAura",
	-- IsleLegend = "VFX/LegendAura",
}
for _, def in Ranks do
	def.Aura = Auras[def.Id]
end

local RankConfig = {
	Ranks = Ranks,
}

-- Tier index (1-based) for a rank Id, or nil if unknown.
function RankConfig.TierOfId(rankId: string): number?
	for i, def in Ranks do
		if def.Id == rankId then
			return i
		end
	end
	return nil
end

-- Shared name tint used by BOTH the overhead nametag and chat, so a player's
-- name color is consistent everywhere. VIP wins (gold); otherwise rank color.
RankConfig.VipNameColor = Color3.fromRGB(255, 205, 70)
function RankConfig.NameColor(tier: number?, isVip: boolean?): Color3
	if isVip then
		return RankConfig.VipNameColor
	end
	local rank = (type(tier) == "number" and Ranks[tier]) or Ranks[1]
	return rank.Color
end

-- Build RankStats from anything profile-shaped (server profile OR the client
-- DataController snapshot -- both expose the same top-level keys).
function RankConfig.StatsFrom(profileLike: any): RankStats
	local achievements = profileLike.Achievements
	local achievementCount = 0
	if type(achievements) == "table" then
		for _ in achievements do
			achievementCount += 1
		end
	end
	local stats = profileLike.Stats
	return {
		LifetimeCoins = profileLike.LifetimeCoins or 0,
		LifetimeEnergy = profileLike.LifetimeEnergy or 0,
		Ascensions = profileLike.AscensionCount or 0,
		HatchCount = (type(stats) == "table" and stats.HatchCount) or 0,
		AchievementCount = achievementCount,
	}
end

function RankConfig.Meets(req: RankRequirements, stats: RankStats): boolean
	if req.LifetimeCoins and stats.LifetimeCoins < req.LifetimeCoins then
		return false
	end
	if req.LifetimeEnergy and stats.LifetimeEnergy < req.LifetimeEnergy then
		return false
	end
	if req.Ascensions and stats.Ascensions < req.Ascensions then
		return false
	end
	if req.HatchCount and stats.HatchCount < req.HatchCount then
		return false
	end
	if req.AchievementCount and stats.AchievementCount < req.AchievementCount then
		return false
	end
	return true
end

-- Highest tier index whose requirements are met (tier 1 always qualifies).
function RankConfig.EvaluateTier(stats: RankStats): number
	local tier = 1
	for index, def in Ranks do
		if RankConfig.Meets(def.Requirements, stats) then
			tier = index
		else
			break -- ladder is ascending; stop at the first unmet tier
		end
	end
	return tier
end

-- Per-requirement progress rows for the Ranks panel.
function RankConfig.RequirementProgress(def: RankDef, stats: RankStats): { { Label: string, Current: number, Target: number } }
	local rows = {}
	local req = def.Requirements
	if req.LifetimeCoins then
		table.insert(rows, { Label = "Lifetime Coins", Current = stats.LifetimeCoins, Target = req.LifetimeCoins })
	end
	if req.LifetimeEnergy then
		table.insert(rows, { Label = "Lifetime Energy", Current = stats.LifetimeEnergy, Target = req.LifetimeEnergy })
	end
	if req.Ascensions then
		table.insert(rows, { Label = "Ascensions", Current = stats.Ascensions, Target = req.Ascensions })
	end
	if req.HatchCount then
		table.insert(rows, { Label = "Companions Hatched", Current = stats.HatchCount, Target = req.HatchCount })
	end
	if req.AchievementCount then
		table.insert(rows, { Label = "Achievements", Current = stats.AchievementCount, Target = req.AchievementCount })
	end
	return rows
end

return RankConfig
