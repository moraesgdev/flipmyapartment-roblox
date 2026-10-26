--!strict
-- Automatic builder QA (docs/04 §6-7, docs/16 §5). Inspects a model built at
-- the local origin, before it is moved. Bounds are computed from part corners
-- so the same check runs in Roblox and in Lune (no GetBoundingBox there).

local GameConfig = require("../GameConfig")
local Primitives = require("./Primitives")
local Types = require("../Types")

type FurnitureDefinition = Types.FurnitureDefinition

export type Report = {
	catalogId: string,
	rarity: string,
	partCount: number,
	partBudget: number,
	neonCount: number,
	rgbCount: number,
	nominal: Vector3,
	measured: Vector3,
	minY: number,
	signature: string,
	errors: { string },
}

local FLOOR_EPSILON = 0.01
local PIVOT_EPSILON = 1e-4

local ALLOWED_MATERIALS: { [Enum.Material]: boolean } = {
	[Enum.Material.SmoothPlastic] = true,
	[Enum.Material.Wood] = true,
	[Enum.Material.WoodPlanks] = true,
	[Enum.Material.Fabric] = true,
	[Enum.Material.Neon] = true,
	[Enum.Material.Glass] = true,
	[Enum.Material.Metal] = true,
}

local FORBIDDEN_CLASSES = { "Script", "LocalScript", "ModuleScript", "MeshPart", "UnionOperation" }

local ModelInspector = {}

local function round(value: number): number
	return math.floor(value * 100 + 0.5) / 100
end

function ModelInspector.inspect(model: Model, definition: FurnitureDefinition): Report
	local errors: { string } = {}
	local function check(condition: boolean, message: string)
		if not condition then
			table.insert(errors, message)
		end
	end

	local nominal = Primitives.nominalSize(definition.category)
	local budget = GameConfig.placement.partBudgetByRarity[definition.rarity]
	local tolerance = GameConfig.visual.boundsToleranceRatio
	local minFill = GameConfig.visual.boundsMinFillRatio

	check(model:GetAttribute(Primitives.ATTR_CATALOG_ID) == definition.id, "catalogId attribute missing or wrong")
	check(model.Name == definition.id, "model name must equal catalogId")

	local root = model.PrimaryPart
	if root == nil then
		table.insert(errors, "PrimaryPart missing")
	else
		check(root.Name == Primitives.ROOT_NAME, "PrimaryPart must be the Root part")
		check(root.Transparency == 1, "Root must be invisible")
		check(not root.CanCollide and not root.CanQuery and not root.CanTouch, "Root must not collide, query or touch")
		check(root.CFrame.Position.Magnitude < PIVOT_EPSILON, "Root (pivot) must sit at the floor-contact origin")
	end

	local partCount, neonCount, idleCount, rgbCount, auraCount = 0, 0, 0, 0, 0
	local sizes: { string } = {}

	for _, descendant in model:GetDescendants() do
		for _, className in FORBIDDEN_CLASSES do
			check(not descendant:IsA(className), `forbidden {className} "{descendant.Name}"`)
		end
		if not descendant:IsA("BasePart") then
			continue
		end
		local part = descendant :: BasePart
		partCount += 1
		check(part.Anchored, `part "{part.Name}" is not anchored`)
		if part == root then
			continue
		end
		if part:GetAttribute(Primitives.ATTR_EFFECT_VOLUME) == true then
			auraCount += 1
			check(
				part.Transparency == 1 and not part.CanCollide and not part.CanQuery and not part.CanTouch,
				"rarity aura must be invisible and non-interactive"
			)
			continue
		end
		check(
			ALLOWED_MATERIALS[part.Material] == true,
			`part "{part.Name}" uses unsupported material {part.Material.Name}`
		)
		if part.Material == Enum.Material.Neon then
			neonCount += 1
		end
		if part:GetAttribute(Primitives.ATTR_RGB) == true then
			rgbCount += 1
			check(part.Material == Enum.Material.Neon, `RGB part "{part.Name}" must be Neon`)
		end
		if part:GetAttribute(Primitives.ATTR_IDLE_PART) == true then
			idleCount += 1
			check(not part.CanCollide, `idle part "{part.Name}" must not collide`)
		end
		table.insert(sizes, `{part.ClassName}:{round(part.Size.X)}x{round(part.Size.Y)}x{round(part.Size.Z)}`)
	end

	check(partCount <= budget, `part count {partCount} exceeds {definition.rarity} budget {budget}`)
	local neonCap = Primitives.neonCap(definition)
	check(neonCount <= neonCap, `Neon parts {neonCount} exceed cap {neonCap} for {definition.rarity}`)
	if definition.rarity == "Legendary" then
		check(idleCount == 1, `Legendary item needs exactly one isolated idle part, found {idleCount}`)
	else
		check(idleCount == 0, "only Legendary items may have an idle part")
	end
	local effect = GameConfig.visual.rarityEffects[definition.rarity]
	local expectedAuras = if effect.particlesPerSecond > 0 or effect.lightRangeStuds > 0 then 1 else 0
	check(auraCount == expectedAuras, `expected {expectedAuras} rarity aura, found {auraCount}`)

	local bounds = Primitives.measureBounds(model)
	for _, name in bounds.nonFinite do
		table.insert(errors, `part "{name}" has a non-finite CFrame`)
	end
	local minCorner, maxCorner = bounds.min, bounds.max
	local measured = maxCorner - minCorner
	check(minCorner.Y >= -FLOOR_EPSILON, `geometry below floor (minY {round(minCorner.Y)})`)
	for _, axis in { "X", "Y", "Z" } do
		local size = (measured :: any)[axis] :: number
		local limit = (nominal :: any)[axis] :: number
		check(
			size <= limit * (1 + tolerance),
			`{axis} extent {round(size)} exceeds nominal {round(limit)} +{tolerance * 100}%`
		)
		check(size >= limit * minFill, `{axis} extent {round(size)} below {minFill * 100}% of nominal {round(limit)}`)
	end
	-- Footprint should be centered on the pivot so grid placement stays honest.
	local centerOffset = (minCorner + maxCorner) / 2
	check(
		math.abs(centerOffset.X) <= nominal.X * tolerance and math.abs(centerOffset.Z) <= nominal.Z * tolerance,
		`footprint center offset ({round(centerOffset.X)}, {round(centerOffset.Z)}) too far from pivot`
	)

	table.sort(sizes)
	return {
		catalogId = definition.id,
		rarity = definition.rarity,
		partCount = partCount,
		partBudget = budget,
		neonCount = neonCount,
		rgbCount = rgbCount,
		nominal = nominal,
		measured = measured,
		minY = minCorner.Y,
		signature = table.concat(sizes, ","),
		errors = errors,
	}
end

local function formatVector(vector: Vector3): string
	return string.format("%.2f x %.2f x %.2f", vector.X, vector.Z, vector.Y)
end

-- One line per item; dimensions printed as W x D x H studs.
function ModelInspector.formatReport(reports: { Report }): string
	local lines = {
		"catalogId | rarity | parts/budget | neon (rgb) | nominal WxDxH | measured WxDxH | minY | status",
	}
	for _, report in reports do
		table.insert(
			lines,
			string.format(
				"%s | %s | %d/%d | %d (%d) | %s | %s | %.2f | %s",
				report.catalogId,
				report.rarity,
				report.partCount,
				report.partBudget,
				report.neonCount,
				report.rgbCount,
				formatVector(report.nominal),
				formatVector(report.measured),
				report.minY,
				if #report.errors == 0 then "PASS" else "FAIL: " .. table.concat(report.errors, "; ")
			)
		)
	end
	return table.concat(lines, "\n")
end

return table.freeze(ModelInspector)
