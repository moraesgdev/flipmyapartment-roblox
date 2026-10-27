--!strict
-- Sanitized client views of a session (docs/11 §6). Copies plain values only:
-- no session object, RNG state, internal flags or other players' data.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RarityMath = require(Shared:WaitForChild("Domain"):WaitForChild("RarityMath"))
local Types = require(Shared:WaitForChild("Types"))

local DataService = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("DataService"))

type ClientSnapshot = Types.ClientSnapshot
type StateSummary = Types.StateSummary

local StateProjection = {}

local function cooldownRemaining(session: DataService.Session, now: number): number
	return math.max(0, session.rollCooldownEndsAt - now)
end

function StateProjection.snapshot(session: DataService.Session, now: number): ClientSnapshot
	local data = session.data
	local inventory = table.create(#data.inventory)
	for index, item in data.inventory do
		inventory[index] = { uid = item.uid, catalogId = item.catalogId }
	end
	return {
		revision = data.revision,
		coins = data.coins,
		inventory = inventory,
		inventoryCap = GameConfig.placement.maxInventoryItems,
		pityNonEpicStreak = data.pityNonEpicStreak,
		epicGuaranteeIn = RarityMath.epicGuaranteeIn(data.pityNonEpicStreak),
		luckLevel = data.upgrades.luck,
		rollCost = GameConfig.currency.rollCost,
		rollCooldownSeconds = RarityMath.rollCooldownSeconds(data.upgrades.rollSpeed),
		cooldownRemaining = cooldownRemaining(session, now),
		ephemeral = session.ephemeral,
	}
end

function StateProjection.summary(session: DataService.Session, now: number): StateSummary
	local data = session.data
	return {
		revision = data.revision,
		coins = data.coins,
		inventoryCount = #data.inventory,
		pityNonEpicStreak = data.pityNonEpicStreak,
		epicGuaranteeIn = RarityMath.epicGuaranteeIn(data.pityNonEpicStreak),
		cooldownRemaining = cooldownRemaining(session, now),
	}
end

return table.freeze(StateProjection)
