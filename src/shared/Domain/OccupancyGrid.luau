--!strict
-- Integer floor grid for apartment placement (docs/02 §4, docs/15 §5). Pure:
-- the server is the authority; the client reuses it only to tint the preview.
--
-- Room cells: x in [0, widthCells) along world X, z in [0, depthCells) along
-- world Z; the front wall (with the door) is at z = depthCells. A placement's
-- (cellX, cellZ) is the min corner of its rotated footprint. The doorway strip
-- in front of the door is reserved and never counts as usable floor.

local FurnitureCatalog = require("../FurnitureCatalog")
local GameConfig = require("../GameConfig")
local Types = require("../Types")

type PlacedItem = Types.PlacedItem
type ResultCode = Types.ResultCode

export type Room = {
	tier: number,
	widthCells: number,
	depthCells: number,
	-- Reserved doorway cells: x in [entranceX0, entranceX1), z >= entranceZ0.
	entranceX0: number,
	entranceX1: number,
	entranceZ0: number,
	usableCells: number,
}

-- cell key -> occupying item uid
export type Occupancy = { [number]: string }

-- Cells along X per key row; far larger than any configured room.
local KEY_STRIDE = 65536

local OccupancyGrid = {}

local function isInteger(value: unknown): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and math.abs(value) < KEY_STRIDE
end

function OccupancyGrid.key(x: number, z: number): number
	return z * KEY_STRIDE + x
end

function OccupancyGrid.room(tier: number): Room?
	local placement = GameConfig.placement
	local tierConfig = placement.apartmentTiers[tier]
	if tierConfig == nil then
		return nil
	end
	local grid = placement.gridSizeStuds
	local widthCells = math.floor(tierConfig.widthStuds / grid + 0.5)
	local depthCells = math.floor(tierConfig.depthStuds / grid + 0.5)
	local scale = placement.studsPerMeter
	local entranceW = math.ceil(GameConfig.apartment.entranceWidthMeters * scale / grid)
	local entranceD = math.ceil(GameConfig.apartment.entranceDepthMeters * scale / grid)
	local entranceX0 = math.floor((widthCells - entranceW) / 2)
	return {
		tier = tier,
		widthCells = widthCells,
		depthCells = depthCells,
		entranceX0 = entranceX0,
		entranceX1 = entranceX0 + entranceW,
		entranceZ0 = depthCells - entranceD,
		usableCells = widthCells * depthCells - entranceW * entranceD,
	}
end

-- Rotated footprint in cells: nominal size + safety margin on each side,
-- rounded up; odd quarter turns swap width and depth.
function OccupancyGrid.footprint(category: Types.Category, quarterTurns: number): (number, number)
	local placement = GameConfig.placement
	local meters = placement.dimensionMetersByCategory[category]
	local grid = placement.gridSizeStuds
	local margin = placement.safetyMarginStuds * 2
	local w = math.ceil((meters[1] * placement.studsPerMeter + margin) / grid)
	local d = math.ceil((meters[2] * placement.studsPerMeter + margin) / grid)
	if quarterTurns % 2 == 1 then
		return d, w
	end
	return w, d
end

function OccupancyGrid.isReserved(room: Room, x: number, z: number): boolean
	return x >= room.entranceX0 and x < room.entranceX1 and z >= room.entranceZ0
end

-- Occupied cells of every placed item, optionally ignoring one uid.
function OccupancyGrid.occupancy(placed: { PlacedItem }, exceptUid: string?): (Occupancy, number)
	local cells: Occupancy = {}
	local count = 0
	for _, item in placed do
		if item.uid == exceptUid then
			continue
		end
		local definition = FurnitureCatalog.get(item.catalogId)
		if definition == nil then
			continue
		end
		local w, d = OccupancyGrid.footprint(definition.category, item.quarterTurns)
		for x = item.cellX, item.cellX + w - 1 do
			for z = item.cellZ, item.cellZ + d - 1 do
				cells[OccupancyGrid.key(x, z)] = item.uid
				count += 1
			end
		end
	end
	return cells, count
end

-- Validates one placement against the room and current occupancy. Returns
-- "OK" and the number of cells it would cover, or a stable failure code.
function OccupancyGrid.check(
	room: Room,
	occupancy: Occupancy,
	catalogId: string,
	cellX: unknown,
	cellZ: unknown,
	quarterTurns: unknown
): (ResultCode, number)
	local definition = FurnitureCatalog.get(catalogId)
	if definition == nil then
		return "INVALID_PAYLOAD", 0
	end
	if not (isInteger(cellX) and isInteger(cellZ) and isInteger(quarterTurns)) then
		return "INVALID_POSITION", 0
	end
	local x0, z0, turns = cellX :: number, cellZ :: number, quarterTurns :: number
	if turns < 0 or turns > 3 then
		return "INVALID_POSITION", 0
	end
	local w, d = OccupancyGrid.footprint(definition.category, turns)
	if x0 < 0 or z0 < 0 or x0 + w > room.widthCells or z0 + d > room.depthCells then
		return "INVALID_POSITION", 0
	end
	for x = x0, x0 + w - 1 do
		for z = z0, z0 + d - 1 do
			if OccupancyGrid.isReserved(room, x, z) then
				return "INVALID_POSITION", 0
			end
			if occupancy[OccupancyGrid.key(x, z)] ~= nil then
				return "OCCUPIED", 0
			end
		end
	end
	return "OK", w * d
end

function OccupancyGrid.occupancyRatio(room: Room, occupiedCells: number): number
	return occupiedCells / room.usableCells
end

-- Simultaneously placed items: initial slots + upgrades, capped.
function OccupancyGrid.placementCapacity(slotsLevel: number): number
	local placement = GameConfig.placement
	return math.min(
		placement.maxPlacementSlots,
		placement.maxPlacementSlotsInitial + GameConfig.upgrades.placementSlots.slotsPerLevel * slotsLevel
	)
end

-- Footprint center in studs relative to the room corner (cell 0,0), and the
-- yaw for the quarter turns. The server builds world CFrames from this only.
function OccupancyGrid.localCenter(catalogId: string, cellX: number, cellZ: number, quarterTurns: number): Vector3
	local definition = FurnitureCatalog.get(catalogId)
	assert(definition, `OccupancyGrid: unknown catalogId {catalogId}`)
	local w, d = OccupancyGrid.footprint(definition.category, quarterTurns)
	local grid = GameConfig.placement.gridSizeStuds
	return Vector3.new((cellX + w / 2) * grid, 0, (cellZ + d / 2) * grid)
end

function OccupancyGrid.yaw(quarterTurns: number): number
	return quarterTurns * math.pi / 2
end

return table.freeze(OccupancyGrid)
