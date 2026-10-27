--!strict
-- Upgrades, apartment tiers and the auto-roll toggle (docs/02 §8). Prices
-- come from UpgradeMath/GameConfig, never from the client; each purchase is
-- one DataService mutation (debit + level change, or nothing).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Types"))
local UpgradeMath = require(Shared:WaitForChild("Domain"):WaitForChild("UpgradeMath"))

local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local RollService = require(script.Parent:WaitForChild("RollService"))

type ResultCode = Types.ResultCode
type Session = DataService.Session

export type UpgradeServiceDeps = {
	data: DataService.DataService,
	roll: RollService.RollService,
	clock: () -> number,
}

export type UpgradeService = {
	tryBuyUpgrade: (session: Session, payload: { [string]: unknown }) -> ResultCode,
	tryBuyTier: (session: Session, payload: { [string]: unknown }) -> ResultCode,
	trySetAutoRoll: (session: Session, payload: { [string]: unknown }) -> ResultCode,
	-- One auto-roll attempt when the cooldown is over. Returns nil when it did
	-- not try; a failing code (funds, full inventory) also turns auto-roll off.
	autoRollTick: (session: Session) -> RollService.RollOutcome?,
}

local UpgradeService = {}

function UpgradeService.new(deps: UpgradeServiceDeps): UpgradeService
	local service = {} :: UpgradeService

	function service.tryBuyUpgrade(session, payload)
		if session.state ~= "READY" then
			return "PROFILE_NOT_READY"
		end
		local id = payload.upgradeId
		if not UpgradeMath.isUpgradeId(id) then
			return "INVALID_PAYLOAD"
		end
		local upgradeId = id :: Types.UpgradeId
		return deps.data.mutate(session, function(draft)
			local level = draft.upgrades[upgradeId]
			local cost = UpgradeMath.nextCost(upgradeId, level)
			if cost == nil then
				return "CAP_REACHED"
			end
			local debited, code = EconomyService.debit(draft, cost)
			if not debited then
				return code
			end
			draft.upgrades[upgradeId] = level + 1
			return "OK"
		end)
	end

	function service.tryBuyTier(session, payload)
		if session.state ~= "READY" then
			return "PROFILE_NOT_READY"
		end
		-- The room cannot resize under an active listing (ADR-0010).
		if session.apartmentState ~= "EDITING" then
			return "STALE_STATE"
		end
		local tier = payload.tier :: number
		local cost = UpgradeMath.tierCost(tier)
		if cost == nil then
			return "INVALID_PAYLOAD"
		end
		return deps.data.mutate(session, function(draft)
			-- Tiers are bought in order, one step at a time.
			if tier ~= draft.apartmentTier + 1 then
				return if tier <= draft.apartmentTier then "CAP_REACHED" else "INVALID_PAYLOAD"
			end
			local debited, code = EconomyService.debit(draft, cost)
			if not debited then
				return code
			end
			draft.apartmentTier = tier
			return "OK"
		end)
	end

	function service.trySetAutoRoll(session, payload)
		if session.state ~= "READY" then
			return "PROFILE_NOT_READY"
		end
		local enabled = payload.enabled == true
		if enabled and session.data.upgrades.autoRoll < GameConfig.upgrades.autoRoll.maxLevel then
			return "NOT_OWNER"
		end
		session.autoRollEnabled = enabled
		return "OK"
	end

	function service.autoRollTick(session)
		if not session.autoRollEnabled or session.state ~= "READY" then
			return nil
		end
		if deps.clock() < session.rollCooldownEndsAt then
			return nil
		end
		local outcome = deps.roll.tryRoll(session)
		if outcome.code ~= "OK" and outcome.code ~= "COOLDOWN" then
			session.autoRollEnabled = false
		end
		return outcome
	end

	return service
end

return table.freeze(UpgradeService)
