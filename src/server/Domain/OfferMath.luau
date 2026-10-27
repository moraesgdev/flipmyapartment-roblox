--!strict
-- Pure offer and negotiation math (docs/02 §4-§7). Injected RNG; no state.
--
--   styleMultiplier = styleBase + styleAffinity * affinity
--   preSpecial      = floor(sumBase * styleMultiplier * occupancyFactor * U(randomMin, randomMax))
--   withSpecial     = preSpecial * (magnateMultiplier if Magnate else 1)
--   finalOffer      = clamp(floor(withSpecial), 0, budget)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FurnitureCatalog = require(Shared:WaitForChild("FurnitureCatalog"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RarityMath = require(Shared:WaitForChild("Domain"):WaitForChild("RarityMath"))
local Types = require(Shared:WaitForChild("Types"))

type Rng = RarityMath.Rng

local OfferMath = {}

-- Count-based: matching placed units / all placed units (docs/02 §4).
function OfferMath.affinity(placed: { Types.PlacedItem }, style: Types.Style): number
	if #placed == 0 then
		return 0
	end
	local matching = 0
	for _, item in placed do
		local definition = FurnitureCatalog.get(item.catalogId)
		if definition and definition.style == style then
			matching += 1
		end
	end
	return matching / #placed
end

function OfferMath.sumBaseValue(placed: { Types.PlacedItem }): number
	local sum = 0
	for _, item in placed do
		local definition = FurnitureCatalog.get(item.catalogId)
		if definition then
			sum += definition.baseValue
		end
	end
	return sum
end

-- Continuous piecewise occupancy factor; nil above maxRatio (no listing).
function OfferMath.occupancyFactor(ratio: number): number?
	local o = GameConfig.occupancy
	if ratio < o.idealFromRatio then
		return o.minimumFactor + (1 - o.minimumFactor) * (ratio / o.idealFromRatio)
	elseif ratio <= o.idealToRatio then
		return 1
	elseif ratio <= o.maxRatio then
		return 1 - (1 - o.overcrowdedFactor) * ((ratio - o.idealToRatio) / (o.maxRatio - o.idealToRatio))
	end
	return nil
end

function OfferMath.styleMultiplier(affinity: number): number
	local offers = GameConfig.offers
	return offers.styleBaseMultiplier + offers.styleAffinityMultiplier * affinity
end

export type Quote = {
	amount: number,
	preSpecial: number,
	budget: number,
	styleMultiplier: number,
	occupancyFactor: number,
	randomFactor: number,
}

function OfferMath.drawBudget(rng: Rng, profile: Types.CustomerProfile): number
	return rng.nextInteger(profile.budgetMin, profile.budgetMax)
end

-- `randomFactor` is drawn from the injected RNG unless given (golden tests).
function OfferMath.quote(
	rng: Rng,
	sumBase: number,
	affinity: number,
	occupancyFactor: number,
	isMagnate: boolean,
	budget: number,
	randomFactor: number?
): Quote
	local offers = GameConfig.offers
	local factor = randomFactor or (offers.randomMin + (offers.randomMax - offers.randomMin) * rng.nextNumber())
	local styleMultiplier = OfferMath.styleMultiplier(affinity)
	local preSpecial = math.floor(sumBase * styleMultiplier * occupancyFactor * factor)
	local withSpecial = if isMagnate then preSpecial * offers.magnateMultiplier else preSpecial
	return {
		amount = math.clamp(math.floor(withSpecial), 0, budget),
		preSpecial = preSpecial,
		budget = budget,
		styleMultiplier = styleMultiplier,
		occupancyFactor = occupancyFactor,
		randomFactor = factor,
	}
end

-- Highest counter the buyer will consider (never above the budget).
function OfferMath.maxCounter(initial: number, budget: number): number
	return math.min(budget, math.floor(initial * GameConfig.offers.maxCounterRatio))
end

function OfferMath.isValidCounter(initial: number, budget: number, amount: number): boolean
	return amount == amount
		and amount % 1 == 0
		and initial > 0
		and amount >= initial
		and amount <= OfferMath.maxCounter(initial, budget)
end

-- P(accept) = clamp(1 - slope * (amount / initial - 1), min, max).
function OfferMath.counterAcceptance(initial: number, amount: number): number
	local offers = GameConfig.offers
	return math.clamp(
		1 - offers.counterAcceptanceSlope * (amount / initial - 1),
		offers.counterAcceptanceMin,
		offers.counterAcceptanceMax
	)
end

-- Exponential Magnate interarrival in active-play seconds (docs/02 §6).
function OfferMath.drawMagnateDelay(rng: Rng): number
	local epsilon = GameConfig.rarity.randomUnitEpsilon
	local unit = math.clamp(rng.nextNumber(), epsilon, 1 - epsilon)
	return -GameConfig.offers.magnateMeanActivePlaySeconds * math.log(unit)
end

return table.freeze(OfferMath)
