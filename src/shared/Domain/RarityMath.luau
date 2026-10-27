--!strict
-- Pure roll math (docs/02 §2): luck-weighted rarity odds, pity and cooldown.
-- Shared so the client can display the exact published odds; only the server
-- ever draws outcomes, with an injected RNG (never a client seed).

local GameConfig = require("../GameConfig")
local Types = require("../Types")

type Rarity = Types.Rarity

-- Injected randomness: server wraps Random.new(), tests use a seeded PRNG.
export type Rng = {
	-- Uniform in [0, 1).
	nextNumber: () -> number,
	-- Uniform integer in [min, max].
	nextInteger: (min: number, max: number) -> number,
}

local ORDER: { Rarity } = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }

local RarityMath = {}
table.freeze(ORDER)
RarityMath.ORDER = ORDER

-- Unnormalized luck-adjusted weights:
-- weight(r, L) = base(r) * (1 + bonus * L) ^ (rank(r) * exponentStep).
function RarityMath.weights(luckLevel: number): { [Rarity]: number }
	local rarity = GameConfig.rarity
	local factor = 1 + rarity.luckBonusPerLevel * luckLevel
	local weights: { [Rarity]: number } = {}
	for _, name: Rarity in ORDER do
		weights[name] = rarity.weights[name] * factor ^ (rarity.tierRank[name] * rarity.luckTierExponentStep)
	end
	return weights
end

-- Normalized odds over all five tiers (sum to 1). Level 0 equals the base rates.
function RarityMath.probabilities(luckLevel: number): { [Rarity]: number }
	local weights = RarityMath.weights(luckLevel)
	local total = 0
	for _, name: Rarity in ORDER do
		total += weights[name]
	end
	local probabilities: { [Rarity]: number } = {}
	for _, name: Rarity in ORDER do
		probabilities[name] = weights[name] / total
	end
	return probabilities
end

-- The roll that would complete pityThreshold consecutive non-Epic+ rolls is
-- restricted to the pity-eligible tiers.
function RarityMath.isPityRoll(nonEpicStreak: number): boolean
	return nonEpicStreak >= GameConfig.rarity.pityThreshold - 1
end

-- Rolls until Epic+ is guaranteed, counting the guaranteed roll itself.
function RarityMath.epicGuaranteeIn(nonEpicStreak: number): number
	return GameConfig.rarity.pityThreshold - nonEpicStreak
end

function RarityMath.isPityEligible(rarity: Rarity): boolean
	return table.find(GameConfig.rarity.pityEligible, rarity) ~= nil
end

-- Draws one rarity. On a pity roll only pity-eligible tiers are candidates,
-- keeping their relative luck-adjusted weights. Returns (rarity, pityApplied).
function RarityMath.drawRarity(rng: Rng, luckLevel: number, nonEpicStreak: number): (Rarity, boolean)
	local pityApplied = RarityMath.isPityRoll(nonEpicStreak)
	local weights = RarityMath.weights(luckLevel)
	local candidates: { Rarity } = if pityApplied then GameConfig.rarity.pityEligible else ORDER
	local total = 0
	for _, name: Rarity in candidates do
		total += weights[name]
	end
	local target = rng.nextNumber() * total
	local cumulative = 0
	for _, name: Rarity in candidates do
		cumulative += weights[name]
		if target < cumulative then
			return name, pityApplied
		end
	end
	-- Floating-point edge (target == total): the last candidate.
	return candidates[#candidates], pityApplied
end

-- Streak after a successful roll: reset on Epic+, otherwise +1 (bounded).
function RarityMath.nextPityStreak(nonEpicStreak: number, rarity: Rarity): number
	if RarityMath.isPityEligible(rarity) then
		return 0
	end
	return math.min(nonEpicStreak + 1, GameConfig.rarity.pityThreshold - 1)
end

-- cooldown = max(minCooldown, baseCooldown - reductionPerLevel * level).
function RarityMath.rollCooldownSeconds(rollSpeedLevel: number): number
	local rolling = GameConfig.rolling
	return math.max(
		rolling.minCooldownSeconds,
		rolling.baseCooldownSeconds - rolling.cooldownReductionPerSpeedLevelSeconds * rollSpeedLevel
	)
end

return table.freeze(RarityMath)
