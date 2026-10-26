--!strict
-- Server-authoritative roll (docs/02 §2, docs/15 §4). All preconditions are
-- checked before anything changes; debit + item grant + pity update commit in
-- one DataService mutation. A failed roll never debits, never touches pity and
-- never issues a UID. RNG, clock and UID generator are injected.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FurnitureCatalog = require(Shared:WaitForChild("FurnitureCatalog"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RarityMath = require(Shared:WaitForChild("Domain"):WaitForChild("RarityMath"))
local Types = require(Shared:WaitForChild("Types"))

local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))

type ResultCode = Types.ResultCode
type RollResult = Types.RollResult

local UID_ATTEMPTS = 4

export type RollOutcome = {
	code: ResultCode,
	result: RollResult?,
}

export type RollServiceDeps = {
	data: DataService.DataService,
	rng: RarityMath.Rng,
	-- Monotonic seconds.
	clock: () -> number,
	newUid: () -> string,
}

export type RollService = {
	tryRoll: (session: DataService.Session) -> RollOutcome,
}

local RollService = {}

local function ownedUids(session: DataService.Session): { [string]: boolean }
	local owned = {}
	for _, item in session.data.inventory do
		owned[item.uid] = true
	end
	for _, item in session.data.placed do
		owned[item.uid] = true
	end
	return owned
end

function RollService.new(deps: RollServiceDeps): RollService
	local service = {} :: RollService

	function service.tryRoll(session)
		if session.state ~= "READY" then
			return { code = "PROFILE_NOT_READY" }
		end
		local now = deps.clock()
		if now < session.rollCooldownEndsAt then
			return { code = "COOLDOWN" }
		end
		local data = session.data
		local cost = GameConfig.currency.rollCost
		if not EconomyService.canAfford(data, cost) then
			return { code = "INSUFFICIENT_FUNDS" }
		end
		if #data.inventory >= GameConfig.placement.maxInventoryItems then
			return { code = "INVENTORY_FULL" }
		end

		local rarity: Types.Rarity, pityApplied =
			RarityMath.drawRarity(deps.rng, data.upgrades.luck, data.pityNonEpicStreak)
		local candidates = FurnitureCatalog.idsWithRarity(rarity)
		local catalogId = candidates[deps.rng.nextInteger(1, #candidates)]

		local owned = ownedUids(session)
		local uid: string? = nil
		for _ = 1, UID_ATTEMPTS do
			local candidate = deps.newUid()
			if not owned[candidate] then
				uid = candidate
				break
			end
		end
		if uid == nil then
			return { code = "SERVER_ERROR" }
		end
		local item = { uid = uid, catalogId = catalogId }

		local code: ResultCode = deps.data.mutate(session, function(draft)
			local debited: boolean, debitCode: ResultCode = EconomyService.debit(draft, cost)
			if not debited then
				return debitCode
			end
			table.insert(draft.inventory, { uid = item.uid, catalogId = item.catalogId })
			draft.pityNonEpicStreak = RarityMath.nextPityStreak(draft.pityNonEpicStreak, rarity)
			return "OK"
		end)
		if code ~= "OK" then
			return { code = code }
		end

		session.rollCooldownEndsAt = now + RarityMath.rollCooldownSeconds(session.data.upgrades.rollSpeed)
		return {
			code = "OK",
			result = { item = item, rarity = rarity, pityApplied = pityApplied },
		}
	end

	return service
end

return table.freeze(RollService)
