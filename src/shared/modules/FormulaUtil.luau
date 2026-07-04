--!strict
-- FormulaUtil: every progression formula in one place.
-- Services call these; BalanceConfig/UpgradeConfig supply the constants.

local FormulaUtil = {}

-- Upgrade cost for the NEXT level given current level (0-indexed):
-- cost = baseCost * growth^currentLevel
function FormulaUtil.UpgradeCost(baseCost: number, growth: number, currentLevel: number): number
	return math.floor(baseCost * growth ^ currentLevel)
end

-- Upgrade value at a level.
function FormulaUtil.UpgradeValue(baseValue: number, perLevel: number, level: number, mode: string): number
	if mode == "mult" then
		return baseValue * perLevel ^ level
	end
	return baseValue + perLevel * level
end

-- Ascension shard reward from lifetime coins earned during the current run.
function FormulaUtil.AscensionShards(runLifetimeCoins: number, divisor: number, exponent: number, minShards: number): number
	local shards = math.floor((runLifetimeCoins / divisor) ^ exponent)
	return math.max(shards, minShards)
end

-- Weighted random pick. Entries: { { Weight = number, ... } }.
-- weightMultiplier(entry) can scale weights (luck boosts). Returns the entry.
function FormulaUtil.PickWeighted<T>(entries: { T & { Weight: number } }, rng: Random, weightMultiplier: ((T) -> number)?): T
	local total = 0
	local weights = table.create(#entries)
	for i, entry in entries do
		local w = entry.Weight
		if weightMultiplier then
			w *= weightMultiplier(entry)
		end
		weights[i] = w
		total += w
	end
	local roll = rng:NextNumber() * total
	local acc = 0
	for i, entry in entries do
		acc += weights[i]
		if roll <= acc then
			return entry
		end
	end
	return entries[#entries] -- float safety fallback
end

-- Compose additive bonuses into a multiplier: {0.1, 0.25} -> 1.35
function FormulaUtil.ComposeAdditive(bonuses: { number }): number
	local total = 1
	for _, b in bonuses do
		total += b
	end
	return total
end

-- Compose independent multipliers: {1.35, 2, 1.2} -> 3.24
function FormulaUtil.ComposeMultiplicative(mults: { number }): number
	local total = 1
	for _, m in mults do
		total *= m
	end
	return total
end

return FormulaUtil
