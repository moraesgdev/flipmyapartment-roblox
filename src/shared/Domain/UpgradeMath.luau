--!strict
-- Upgrade and apartment-tier prices (docs/02 §8). Shared so the client can
-- show the same price the server charges; the server never trusts it.
--
--   nextCost(level n) = ceil(baseCost * costMultiplier^n), nil at maxLevel
--   autoRoll: one unlock price, level 0/1

local GameConfig = require("../GameConfig")
local Types = require("../Types")

local UpgradeMath = {}

function UpgradeMath.maxLevel(id: Types.UpgradeId): number
	local upgrades = GameConfig.upgrades
	if id == "autoRoll" then
		return upgrades.autoRoll.maxLevel
	elseif id == "placementSlots" then
		return upgrades.placementSlots.maxLevel
	end
	return upgrades[id].maxLevel
end

-- Price of the next level, or nil when already at maxLevel.
function UpgradeMath.nextCost(id: Types.UpgradeId, level: number): number?
	if level >= UpgradeMath.maxLevel(id) then
		return nil
	end
	local upgrades = GameConfig.upgrades
	if id == "autoRoll" then
		return upgrades.autoRoll.unlockCost
	end
	local curve = if id == "placementSlots" then upgrades.placementSlots else upgrades[id]
	return math.ceil(curve.baseCost * curve.costMultiplier ^ level)
end

function UpgradeMath.isUpgradeId(value: unknown): boolean
	return value == "luck" or value == "rollSpeed" or value == "autoRoll" or value == "placementSlots"
end

-- Unlock price of `tier`, or nil when the tier does not exist.
function UpgradeMath.tierCost(tier: number): number?
	for _, entry in GameConfig.placement.apartmentTiers do
		if entry.tier == tier then
			return entry.unlockCost
		end
	end
	return nil
end

return table.freeze(UpgradeMath)
