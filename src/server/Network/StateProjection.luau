--!strict
-- Sanitized client views of a session (docs/11 §6). Copies plain values only:
-- no session object, RNG state, internal flags or other players' data.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local OccupancyGrid = require(Shared:WaitForChild("Domain"):WaitForChild("OccupancyGrid"))
local RarityMath = require(Shared:WaitForChild("Domain"):WaitForChild("RarityMath"))
local Types = require(Shared:WaitForChild("Types"))

local ApartmentLayout = require(script.Parent.Parent:WaitForChild("Domain"):WaitForChild("ApartmentLayout"))
local DataService = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("DataService"))

type ClientSnapshot = Types.ClientSnapshot
type StateSummary = Types.StateSummary

local StateProjection = {}

local function cooldownRemaining(session: DataService.Session, now: number): number
	return math.max(0, session.rollCooldownEndsAt - now)
end

function StateProjection.apartment(session: DataService.Session): Types.ApartmentView
	local data = session.data
	local room = OccupancyGrid.room(data.apartmentTier)
	assert(room, "StateProjection: profile has an unknown apartment tier")
	local corner = if session.plotIndex > 0 then ApartmentLayout.roomCorner(session.plotIndex) else Vector3.new(0, 0, 0)
	local _, occupied = OccupancyGrid.occupancy(data.placed)
	return {
		state = session.apartmentState,
		tier = data.apartmentTier,
		plotIndex = session.plotIndex,
		originX = corner.X,
		originY = corner.Y,
		originZ = corner.Z,
		widthCells = room.widthCells,
		depthCells = room.depthCells,
		placementCapacity = OccupancyGrid.placementCapacity(data.upgrades.placementSlots),
		occupancyRatio = OccupancyGrid.occupancyRatio(room, occupied),
		maxOccupancyRatio = GameConfig.placement.maxOccupancyRatio,
	}
end

function StateProjection.snapshot(session: DataService.Session, now: number, offer: Types.OfferView?): ClientSnapshot
	local data = session.data
	local inventory = table.create(#data.inventory)
	for index, item in data.inventory do
		inventory[index] = { uid = item.uid, catalogId = item.catalogId }
	end
	local placed = table.create(#data.placed)
	for index, item in data.placed do
		placed[index] = {
			uid = item.uid,
			catalogId = item.catalogId,
			cellX = item.cellX,
			cellZ = item.cellZ,
			quarterTurns = item.quarterTurns,
		}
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
		placed = placed,
		upgrades = table.clone(data.upgrades),
		autoRollEnabled = session.autoRollEnabled,
		apartment = StateProjection.apartment(session),
		offer = offer,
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
