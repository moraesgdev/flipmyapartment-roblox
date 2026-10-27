--!strict
-- World layout of apartment plots (pure). Plots sit side by side along +X,
-- each sized for the largest tier so upgrades never move a neighbour. The
-- room corner (cell 0,0) is fixed per plot; bigger tiers grow toward +X/+Z.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

local FLOOR_TOP = 1
-- Plots start this far from the world origin (spawn) along +Z.
local PLOTS_START_Z = 30

local ApartmentLayout = {}
ApartmentLayout.FLOOR_TOP = FLOOR_TOP

local function largestTier(): (number, number)
	local width, depth = 0, 0
	for _, tier in GameConfig.placement.apartmentTiers do
		width = math.max(width, tier.widthStuds)
		depth = math.max(depth, tier.depthStuds)
	end
	return width, depth
end

-- Plot footprint (room area for the largest tier plus walls and porch).
function ApartmentLayout.plotSize(): Vector3
	local width, depth = largestTier()
	local apartment = GameConfig.apartment
	local wall = apartment.wallThicknessStuds
	return Vector3.new(width + 2 * wall, FLOOR_TOP, depth + 2 * wall + apartment.porchDepthStuds)
end

-- World position of the room corner (cell 0,0) at floor-top height.
function ApartmentLayout.roomCorner(plotIndex: number): Vector3
	local plot = ApartmentLayout.plotSize()
	local stride = plot.X + GameConfig.apartment.plotGapStuds
	local wall = GameConfig.apartment.wallThicknessStuds
	return Vector3.new((plotIndex - 1) * stride + wall, FLOOR_TOP, PLOTS_START_Z + wall)
end

-- Center of the whole plot base slab.
function ApartmentLayout.plotCenter(plotIndex: number): Vector3
	local plot = ApartmentLayout.plotSize()
	local wall = GameConfig.apartment.wallThicknessStuds
	local corner = ApartmentLayout.roomCorner(plotIndex)
	return Vector3.new(corner.X - wall + plot.X / 2, FLOOR_TOP / 2, corner.Z - wall + plot.Z / 2)
end

return table.freeze(ApartmentLayout)
