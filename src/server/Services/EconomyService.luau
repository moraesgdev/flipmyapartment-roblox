--!strict
-- The only module that changes coin balances (docs/01 §3). Operates on a
-- DataService mutation draft, so a failed precondition never leaves a partial
-- write: the whole draft is discarded. Never accepts a client amount.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Types"))

type PlayerProfileData = Types.PlayerProfileData
type ResultCode = Types.ResultCode

local EconomyService = {}

local function isPositiveInteger(amount: number): boolean
	return amount == amount and amount > 0 and amount % 1 == 0 and amount ~= math.huge
end

function EconomyService.canAfford(data: PlayerProfileData, amount: number): boolean
	return isPositiveInteger(amount) and data.coins >= amount
end

-- Debits `amount` from the draft. Returns ok, or a stable failure code.
function EconomyService.debit(draft: PlayerProfileData, amount: number): (boolean, ResultCode)
	if not isPositiveInteger(amount) then
		return false, "INVALID_AMOUNT"
	end
	if draft.coins < amount then
		return false, "INSUFFICIENT_FUNDS"
	end
	draft.coins -= amount
	return true, "OK"
end

-- Credits `amount`, capped at currency.maxCoins (never overflows).
function EconomyService.credit(draft: PlayerProfileData, amount: number): (boolean, ResultCode)
	if not isPositiveInteger(amount) then
		return false, "INVALID_AMOUNT"
	end
	draft.coins = math.min(draft.coins + amount, GameConfig.currency.maxCoins)
	return true, "OK"
end

-- Atomic sale settlement on a mutation draft: every listed UID must still be
-- placed (otherwise STALE_STATE and nothing changes); they are consumed and
-- `amount` is credited once. Unplaced inventory is untouched.
function EconomyService.settleSale(draft: PlayerProfileData, listedUids: { string }, amount: number): ResultCode
	if not isPositiveInteger(amount) then
		return "INVALID_AMOUNT"
	end
	local listed: { [string]: boolean } = {}
	for _, uid in listedUids do
		listed[uid] = true
	end
	local remaining = {}
	local consumed = 0
	for _, item in draft.placed do
		if listed[item.uid] then
			consumed += 1
		else
			table.insert(remaining, item)
		end
	end
	if consumed ~= #listedUids then
		return "STALE_STATE"
	end
	draft.placed = remaining
	local credited = EconomyService.credit(draft, amount)
	if not credited then
		return "INVALID_AMOUNT"
	end
	return "OK"
end

return table.freeze(EconomyService)
