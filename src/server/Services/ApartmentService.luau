--!strict
-- Authoritative apartment placement (docs/01 §3, docs/15 §5). Owns plot
-- assignment and the move of a furniture UID between inventory and placed.
-- Every check runs before the mutation; the UID move commits in one
-- DataService transaction, so a UID is never in both lists or lost. Client
-- coordinates are integers on the server's grid; no CFrame is ever accepted.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local OccupancyGrid = require(Shared:WaitForChild("Domain"):WaitForChild("OccupancyGrid"))
local Types = require(Shared:WaitForChild("Types"))

local DataService = require(script.Parent:WaitForChild("DataService"))

type ResultCode = Types.ResultCode
type Session = DataService.Session

export type ApartmentService = {
	assignPlot: (session: Session) -> boolean,
	releasePlot: (session: Session) -> (),
	tryPlace: (session: Session, payload: { [string]: unknown }) -> ResultCode,
	tryRemove: (session: Session, payload: { [string]: unknown }) -> ResultCode,
}

export type ApartmentServiceDeps = {
	data: DataService.DataService,
}

local ApartmentService = {}

local function inventoryIndex(list: { Types.InventoryItem }, uid: string): number?
	for index, item in list do
		if item.uid == uid then
			return index
		end
	end
	return nil
end

local function placedIndex(list: { Types.PlacedItem }, uid: string): number?
	for index, item in list do
		if item.uid == uid then
			return index
		end
	end
	return nil
end

function ApartmentService.new(deps: ApartmentServiceDeps): ApartmentService
	local plotOwners: { [number]: number } = {}
	local service = {} :: ApartmentService

	function service.assignPlot(session)
		if session.plotIndex > 0 then
			return true
		end
		for index = 1, GameConfig.apartment.maxPlots do
			if plotOwners[index] == nil then
				plotOwners[index] = session.userId
				session.plotIndex = index
				return true
			end
		end
		return false
	end

	function service.releasePlot(session)
		if session.plotIndex > 0 and plotOwners[session.plotIndex] == session.userId then
			plotOwners[session.plotIndex] = nil
		end
		session.plotIndex = 0
	end

	function service.tryPlace(session, payload)
		if session.state ~= "READY" then
			return "PROFILE_NOT_READY"
		end
		if session.plotIndex == 0 then
			return "SERVER_ERROR"
		end
		if session.apartmentState ~= "EDITING" then
			return "STALE_STATE"
		end
		local uid = payload.itemUid :: string
		local data = session.data
		local ownedAt = inventoryIndex(data.inventory, uid)
		if ownedAt == nil then
			return "NOT_OWNER"
		end
		local catalogId = data.inventory[ownedAt].catalogId
		if #data.placed >= OccupancyGrid.placementCapacity(data.upgrades.placementSlots) then
			return "CAP_REACHED"
		end
		local room = OccupancyGrid.room(data.apartmentTier)
		if room == nil then
			return "SERVER_ERROR"
		end
		local occupancy, occupied = OccupancyGrid.occupancy(data.placed)
		local code: ResultCode, cells =
			OccupancyGrid.check(room, occupancy, catalogId, payload.cellX, payload.cellZ, payload.quarterTurns)
		if code ~= "OK" then
			return code
		end
		if OccupancyGrid.occupancyRatio(room, occupied + cells) > GameConfig.placement.maxOccupancyRatio then
			return "INVALID_POSITION"
		end
		local cellX, cellZ = payload.cellX :: number, payload.cellZ :: number
		local quarterTurns = payload.quarterTurns :: number
		return deps.data.mutate(session, function(draft)
			local index = inventoryIndex(draft.inventory, uid)
			if index == nil then
				return "NOT_OWNER"
			end
			table.remove(draft.inventory, index)
			table.insert(draft.placed, {
				uid = uid,
				catalogId = catalogId,
				cellX = cellX,
				cellZ = cellZ,
				quarterTurns = quarterTurns,
			})
			return "OK"
		end)
	end

	function service.tryRemove(session, payload)
		if session.state ~= "READY" then
			return "PROFILE_NOT_READY"
		end
		if session.apartmentState ~= "EDITING" then
			return "STALE_STATE"
		end
		local uid = payload.itemUid :: string
		if placedIndex(session.data.placed, uid) == nil then
			return "NOT_OWNER"
		end
		if #session.data.inventory >= GameConfig.placement.maxInventoryItems then
			return "INVENTORY_FULL"
		end
		return deps.data.mutate(session, function(draft)
			local index = placedIndex(draft.placed, uid)
			if index == nil then
				return "NOT_OWNER"
			end
			local item = table.remove(draft.placed, index) :: Types.PlacedItem
			-- The same UID returns to the inventory (never re-issued).
			table.insert(draft.inventory, { uid = item.uid, catalogId = item.catalogId })
			return "OK"
		end)
	end

	return service
end

return table.freeze(ApartmentService)
