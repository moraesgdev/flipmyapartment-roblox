--!strict
-- Server-side world view of each player's apartment: the shell (floor,
-- baseboards, walls with a doorway) and the placed furniture. Pure
-- presentation of profile data; it never decides placement legality.
-- Furniture CFrames come only from the server grid (cell + quarter turns).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local OccupancyGrid = require(Shared:WaitForChild("Domain"):WaitForChild("OccupancyGrid"))
local Visual = Shared:WaitForChild("Visual")
local FurnitureFactory = require(Visual:WaitForChild("FurnitureFactory"))
local Primitives = require(Visual:WaitForChild("Primitives"))
local RarityVfx = require(Visual:WaitForChild("RarityVfx"))

local ApartmentLayout = require(script.Parent.Parent:WaitForChild("Domain"):WaitForChild("ApartmentLayout"))
local DataService = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("DataService"))

type Session = DataService.Session

local ROOT_NAME = "Apartments"
local FLOOR_THICKNESS = 0.1
local BASEBOARD_HEIGHT = 0.4
local BASEBOARD_DEPTH = 0.12
local DOOR_HEIGHT_RATIO = 0.78
local SPAWN_HEIGHT = 3

export type ApartmentWorld = {
	sync: (session: Session) -> (),
	clear: (session: Session) -> (),
	spawnCFrame: (session: Session) -> CFrame,
}

type Plot = {
	model: Model,
	tier: number,
	furniture: { [string]: { model: Model, key: string } },
	stopRgb: () -> (),
}

local ApartmentWorld = {}

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	center: Vector3,
	hex: string,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = CFrame.new(center)
	part.Color = Color3.fromHex(hex)
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function buildShell(plotIndex: number, tier: number): Model
	local apartment = GameConfig.apartment
	local room = OccupancyGrid.room(tier)
	assert(room, `ApartmentWorld: unknown tier {tier}`)
	local grid = GameConfig.placement.gridSizeStuds
	local corner = ApartmentLayout.roomCorner(plotIndex)
	local width, depth = room.widthCells * grid, room.depthCells * grid
	local wall = apartment.wallThicknessStuds
	local height = apartment.wallHeightMeters * GameConfig.placement.studsPerMeter
	local floorTop = ApartmentLayout.FLOOR_TOP

	local model = Instance.new("Model")
	model.Name = `Apartment_{plotIndex}`
	model:SetAttribute("PlotIndex", plotIndex)
	local shell = Instance.new("Folder")
	shell.Name = "Shell"
	shell.Parent = model

	local plot = ApartmentLayout.plotSize()
	local slabHeight = floorTop - FLOOR_THICKNESS
	block(
		shell,
		"Base",
		Vector3.new(plot.X, slabHeight, plot.Z),
		Vector3.new(ApartmentLayout.plotCenter(plotIndex).X, slabHeight / 2, ApartmentLayout.plotCenter(plotIndex).Z),
		apartment.trimColor,
		Enum.Material.SmoothPlastic
	)
	block(
		shell,
		"Floor",
		Vector3.new(width, FLOOR_THICKNESS, depth),
		corner + Vector3.new(width / 2, -FLOOR_THICKNESS / 2, depth / 2),
		apartment.floorColor,
		Enum.Material.WoodPlanks
	)
	-- Doorway strip: reserved cells are shown, never placeable.
	local doorX0, doorX1 = room.entranceX0 * grid, room.entranceX1 * grid
	local doorDepth = (room.depthCells - room.entranceZ0) * grid
	block(
		shell,
		"Doorway",
		Vector3.new(doorX1 - doorX0, 0.02, doorDepth),
		corner + Vector3.new((doorX0 + doorX1) / 2, 0.01, depth - doorDepth / 2),
		apartment.trimColor,
		Enum.Material.SmoothPlastic
	)

	local wallY = floorTop + height / 2
	local function wallPart(name: string, size: Vector3, center: Vector3)
		block(shell, name, size, center, apartment.wallColor, Enum.Material.SmoothPlastic)
	end
	wallPart(
		"BackWall",
		Vector3.new(width + 2 * wall, height, wall),
		Vector3.new(corner.X + width / 2, wallY, corner.Z - wall / 2)
	)
	wallPart(
		"LeftWall",
		Vector3.new(wall, height, depth),
		Vector3.new(corner.X - wall / 2, wallY, corner.Z + depth / 2)
	)
	wallPart(
		"RightWall",
		Vector3.new(wall, height, depth),
		Vector3.new(corner.X + width + wall / 2, wallY, corner.Z + depth / 2)
	)
	local frontZ = corner.Z + depth + wall / 2
	local leftWidth = doorX0 + wall
	local rightWidth = width - doorX1 + wall
	wallPart(
		"FrontLeft",
		Vector3.new(leftWidth, height, wall),
		Vector3.new(corner.X - wall + leftWidth / 2, wallY, frontZ)
	)
	wallPart(
		"FrontRight",
		Vector3.new(rightWidth, height, wall),
		Vector3.new(corner.X + doorX1 + rightWidth / 2, wallY, frontZ)
	)
	local doorHeight = height * DOOR_HEIGHT_RATIO
	wallPart(
		"Lintel",
		Vector3.new(doorX1 - doorX0, height - doorHeight, wall),
		Vector3.new(corner.X + (doorX0 + doorX1) / 2, floorTop + doorHeight + (height - doorHeight) / 2, frontZ)
	)

	local baseY = floorTop + BASEBOARD_HEIGHT / 2
	local function baseboard(size: Vector3, center: Vector3)
		block(shell, "Baseboard", size, center, apartment.trimColor, Enum.Material.SmoothPlastic)
	end
	baseboard(
		Vector3.new(width, BASEBOARD_HEIGHT, BASEBOARD_DEPTH),
		Vector3.new(corner.X + width / 2, baseY, corner.Z + BASEBOARD_DEPTH / 2)
	)
	baseboard(
		Vector3.new(BASEBOARD_DEPTH, BASEBOARD_HEIGHT, depth),
		Vector3.new(corner.X + BASEBOARD_DEPTH / 2, baseY, corner.Z + depth / 2)
	)
	baseboard(
		Vector3.new(BASEBOARD_DEPTH, BASEBOARD_HEIGHT, depth),
		Vector3.new(corner.X + width - BASEBOARD_DEPTH / 2, baseY, corner.Z + depth / 2)
	)

	local furniture = Instance.new("Folder")
	furniture.Name = "Furniture"
	furniture.Parent = model
	return model
end

function ApartmentWorld.new(): ApartmentWorld
	local root = Workspace:FindFirstChild(ROOT_NAME)
	if root == nil then
		local folder = Instance.new("Folder")
		folder.Name = ROOT_NAME
		folder.Parent = Workspace
		root = folder
	end
	local plots: { [number]: Plot } = {}
	local world = {} :: ApartmentWorld

	function world.clear(session)
		local plot = plots[session.plotIndex]
		if plot then
			plot.stopRgb()
			plot.model:Destroy()
			plots[session.plotIndex] = nil
		end
	end

	function world.sync(session)
		if session.plotIndex == 0 then
			return
		end
		local tier = session.data.apartmentTier
		local plot: Plot? = plots[session.plotIndex]
		if plot and plot.tier ~= tier then
			world.clear(session)
			plot = nil
		end
		if plot == nil then
			local model = buildShell(session.plotIndex, tier)
			model.Parent = root
			local created: Plot = { model = model, tier = tier, furniture = {}, stopRgb = function() end }
			plots[session.plotIndex] = created
			plot = created
		end
		local current: Plot = plots[session.plotIndex]
		local folder = current.model:FindFirstChild("Furniture") :: Folder
		local corner = ApartmentLayout.roomCorner(session.plotIndex)

		local wanted: { [string]: boolean } = {}
		for _, item in session.data.placed do
			local key = `{item.catalogId}|{item.cellX}|{item.cellZ}|{item.quarterTurns}`
			wanted[item.uid] = true
			local existing = current.furniture[item.uid]
			if existing and existing.key == key then
				continue
			end
			if existing then
				existing.model:Destroy()
			end
			local model = FurnitureFactory.build(item.catalogId, { effectsEnabled = true })
			local center = corner + OccupancyGrid.localCenter(item.catalogId, item.cellX, item.cellZ, item.quarterTurns)
			Primitives.placeModel(model, CFrame.new(center) * CFrame.Angles(0, OccupancyGrid.yaw(item.quarterTurns), 0))
			model:SetAttribute("itemUid", item.uid)
			model.Parent = folder
			RarityVfx.startIdle(model)
			current.furniture[item.uid] = { model = model, key = key }
		end
		for uid, entry in current.furniture do
			if not wanted[uid] then
				entry.model:Destroy()
				current.furniture[uid] = nil
			end
		end
		current.stopRgb()
		current.stopRgb = RarityVfx.startRgbCycle(folder)
	end

	function world.spawnCFrame(session)
		local room = OccupancyGrid.room(session.data.apartmentTier)
		assert(room, "ApartmentWorld: unknown tier")
		local grid = GameConfig.placement.gridSizeStuds
		local corner = ApartmentLayout.roomCorner(session.plotIndex)
		local doorCenter = (room.entranceX0 + room.entranceX1) / 2 * grid
		local porchZ = corner.Z
			+ room.depthCells * grid
			+ GameConfig.apartment.wallThicknessStuds
			+ GameConfig.apartment.porchDepthStuds / 2
		local position = Vector3.new(corner.X + doorCenter, ApartmentLayout.FLOOR_TOP + SPAWN_HEIGHT, porchZ)
		-- Face the door (-Z, into the room).
		return CFrame.lookAt(position, position - Vector3.new(0, 0, 1))
	end

	return world
end

return table.freeze(ApartmentWorld)
