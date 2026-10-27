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

return table.freeze(EconomyService)
