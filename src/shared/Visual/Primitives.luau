--!strict
-- Shared construction kit for the 30 furniture builders (docs/04 §3).
-- Builders work in a local frame: origin at the floor-contact center, +Y up,
-- +Z front, X = width, Z = depth. Parts are positioned by CFrame only (no
-- PivotTo/GetPivot) so models build identically in Roblox and in Lune tests.
-- Purely cosmetic: nothing here is trusted for economy decisions.

local GameConfig = require("../GameConfig")
local Types = require("../Types")

type FurnitureDefinition = Types.FurnitureDefinition

export type Axis = "X" | "Y" | "Z"

export type Colors = {
	body: Color3,
	secondary: Color3,
	highlight: Color3,
	contrast: Color3,
}

export type BuildOptions = {
	-- Attach rarity sparkles/lights. Off for previews, thumbnails and tests.
	effectsEnabled: boolean?,
}

export type Kit = {
	definition: FurnitureDefinition,
	model: Model,
	root: Part,
	colors: Colors,
	effectsEnabled: boolean,
	-- Nominal category size in studs (width X, depth Z, height Y).
	W: number,
	D: number,
	H: number,

	box: (
		name: string,
		size: Vector3,
		position: Vector3,
		color: Color3,
		material: Enum.Material,
		rotation: CFrame?
	) -> Part,
	cyl: (
		name: string,
		length: number,
		diameter: number,
		position: Vector3,
		axis: Axis,
		color: Color3,
		material: Enum.Material
	) -> Part,
	ball: (name: string, diameter: number, position: Vector3, color: Color3, material: Enum.Material) -> Part,
	ellipsoid: (
		name: string,
		size: Vector3,
		position: Vector3,
		color: Color3,
		material: Enum.Material,
		rotation: CFrame?
	) -> Part,
	wedge: (
		name: string,
		size: Vector3,
		position: Vector3,
		color: Color3,
		material: Enum.Material,
		rotation: CFrame?
	) -> WedgePart,
	rod: (name: string, from: Vector3, to: Vector3, diameter: number, color: Color3, material: Enum.Material) -> Part,
	beam: (
		name: string,
		from: Vector3,
		to: Vector3,
		thickness: Vector3,
		color: Color3,
		material: Enum.Material
	) -> Part,
	cushion: (name: string, size: Vector3, position: Vector3, color: Color3) -> Part,
	ring: (
		name: string,
		center: CFrame,
		radius: number,
		thickness: number,
		segments: number,
		color: Color3,
		material: Enum.Material
	) -> { Part },
	neon: (name: string, size: Vector3, position: Vector3, color: Color3, shape: Enum.PartType?) -> Part,
	-- Neon accent whose hue cycles at runtime (RarityVfx); phase in [0, 1).
	rgb: (
		name: string,
		size: Vector3,
		position: Vector3,
		phase: number,
		shape: Enum.PartType?,
		rotation: CFrame?
	) -> Part,
	-- Legendary only: tag the one isolated part RarityVfx floats.
	idle: (part: BasePart) -> (),
	darken: (color: Color3, amount: number) -> Color3,
	lighten: (color: Color3, amount: number) -> Color3,
	finish: () -> Model,
}

local ROOT_SIZE = 0.2
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
-- The invisible effect volume hugs the visible geometry, slightly inset.
local EFFECT_VOLUME_FILL = 0.9
local EFFECT_VOLUME_MIN_SIZE = 0.2

-- Attribute and part names shared with ModelInspector / RarityVfx.
local Primitives = {}
Primitives.ATTR_CATALOG_ID = "catalogId"
Primitives.ATTR_IDLE_PART = "IdleAnimated"
Primitives.ATTR_RGB = "RgbCycle"
Primitives.ATTR_RGB_PHASE = "RgbPhase"
Primitives.ATTR_EFFECT_VOLUME = "EffectVolume"
Primitives.ROOT_NAME = "Root"
Primitives.EFFECT_VOLUME_NAME = "RarityAura"

function Primitives.colorsForStyle(style: Types.Style): Colors
	local swatches = GameConfig.visual.colorsByStyle[style]
	return {
		body = Color3.fromHex(swatches[1]),
		secondary = Color3.fromHex(swatches[2]),
		highlight = Color3.fromHex(swatches[3]),
		contrast = Color3.fromHex(swatches[4]),
	}
end

-- Every builder (the Lua Part builders and the Blender meshes in
-- assets/FurnitureMeshes.rbxm) is authored at this scale. kit.finish() scales
-- the result to GameConfig.placement.studsPerMeter, so the game scale is
-- tuned in config without re-authoring or re-importing anything (ADR-0009).
Primitives.AUTHORED_STUDS_PER_METER = 3

function Primitives.scaleFactor(): number
	return GameConfig.placement.studsPerMeter / Primitives.AUTHORED_STUDS_PER_METER
end

-- Nominal category size in studs at `studsPerMeter` (default: the game scale).
function Primitives.nominalSize(category: Types.Category, studsPerMeter: number?): Vector3
	local meters = GameConfig.placement.dimensionMetersByCategory[category]
	local scale = studsPerMeter or GameConfig.placement.studsPerMeter
	-- Seed order is {width, depth, height}; Roblox Vector3 is (X, Y, Z).
	return Vector3.new(meters[1] * scale, meters[3] * scale, meters[2] * scale)
end

-- Moves a model built at the local origin to `target` (no PivotTo, so it
-- also runs under Lune). Use only on freshly built models.
function Primitives.placeModel(model: Model, target: CFrame)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CFrame = target * descendant.CFrame
		end
	end
end

-- Uniformly scales every part except the Root about the model origin.
function Primitives.scaleParts(model: Model, factor: number)
	if factor == 1 then
		return
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant ~= model.PrimaryPart then
			local cframe = descendant.CFrame
			descendant.Size *= factor
			descendant.CFrame = cframe + cframe.Position * (factor - 1)
		end
	end
end

-- Neon parts an item may use: rarity cap plus the Gamer style RGB allowance.
function Primitives.neonCap(definition: FurnitureDefinition): number
	local visual = GameConfig.visual
	local bonus = if definition.style == "Gamer" then visual.gamerStyleNeonBonusParts else 0
	return visual.neonMaxPartsByRarity[definition.rarity] + bonus
end

export type Bounds = {
	min: Vector3,
	max: Vector3,
	-- Names of parts whose CFrame produced NaN/inf corners (excluded from bounds).
	nonFinite: { string },
}

-- Visible-geometry bounds from part corners (works in Lune, unlike
-- GetBoundingBox). Skips the Root and the invisible rarity effect volume.
function Primitives.measureBounds(model: Model): Bounds
	local minCorner = Vector3.new(math.huge, math.huge, math.huge)
	local maxCorner = Vector3.new(-math.huge, -math.huge, -math.huge)
	local nonFinite = {}
	for _, descendant in model:GetDescendants() do
		if
			not descendant:IsA("BasePart")
			or descendant == model.PrimaryPart
			or descendant:GetAttribute(Primitives.ATTR_EFFECT_VOLUME) == true
		then
			continue
		end
		local part = descendant :: BasePart
		local half = part.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local corner = part.CFrame * Vector3.new(sx * half.X, sy * half.Y, sz * half.Z)
					-- NaN compares false everywhere and would silently vanish from Min/Max.
					if corner.X ~= corner.X or corner.Y ~= corner.Y or corner.Z ~= corner.Z then
						table.insert(nonFinite, part.Name)
						continue
					end
					minCorner = minCorner:Min(corner)
					maxCorner = maxCorner:Max(corner)
				end
			end
		end
	end
	return { min = minCorner, max = maxCorner, nonFinite = nonFinite }
end

local AXIS_ROTATION: { [Axis]: CFrame } = {
	X = CFrame.new(),
	Y = CFrame.Angles(0, 0, math.rad(90)),
	Z = CFrame.Angles(0, math.rad(90), 0),
}

function Primitives.newKit(definition: FurnitureDefinition, options: BuildOptions?): Kit
	local model = Instance.new("Model")
	model.Name = definition.id

	local root = Instance.new("Part")
	root.Name = Primitives.ROOT_NAME
	root.Size = Vector3.new(ROOT_SIZE, ROOT_SIZE, ROOT_SIZE)
	root.CFrame = CFrame.new()
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false
	root.Parent = model
	model.PrimaryPart = root

	-- Builders work in authored units; kit.finish() scales to the game scale.
	local nominal = Primitives.nominalSize(definition.category, Primitives.AUTHORED_STUDS_PER_METER)
	local neonCount = 0
	local neonCap = Primitives.neonCap(definition)
	local visual = GameConfig.visual

	local function configure(part: BasePart, name: string, color: Color3, material: Enum.Material)
		part.Name = name
		part.Color = color
		part.Material = material
		if material == Enum.Material.Metal then
			part.Reflectance = visual.metalReflectance
		elseif material == Enum.Material.Glass then
			part.Reflectance = visual.glassReflectance
		end
		part.Anchored = true
		part.CanTouch = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = model
	end

	local kit = {} :: Kit
	kit.definition = definition
	kit.model = model
	kit.root = root
	kit.colors = Primitives.colorsForStyle(definition.style)
	kit.effectsEnabled = options ~= nil and options.effectsEnabled == true
	kit.W = nominal.X
	kit.D = nominal.Z
	kit.H = nominal.Y

	function kit.box(name, size, position, color, material, rotation)
		local part = Instance.new("Part")
		part.Size = size
		part.CFrame = CFrame.new(position) * (rotation or CFrame.new())
		configure(part, name, color, material)
		return part
	end

	-- Roblox cylinders run along the part's X axis; `axis` re-orients it.
	function kit.cyl(name, length, diameter, position, axis, color, material)
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(length, diameter, diameter)
		part.CFrame = CFrame.new(position) * AXIS_ROTATION[axis]
		configure(part, name, color, material)
		return part
	end

	function kit.ball(name, diameter, position, color, material)
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(diameter, diameter, diameter)
		part.CFrame = CFrame.new(position)
		configure(part, name, color, material)
		return part
	end

	-- Non-uniform sphere via a procedural SpecialMesh (no asset id).
	function kit.ellipsoid(name, size, position, color, material, rotation)
		local part = kit.box(name, size, position, color, material, rotation)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
		return part
	end

	function kit.wedge(name, size, position, color, material, rotation)
		local part = Instance.new("WedgePart")
		part.Size = size
		part.CFrame = CFrame.new(position) * (rotation or CFrame.new())
		configure(part, name, color, material)
		return part
	end

	-- CFrame at the span midpoint looking from -> to. lookAt is degenerate
	-- (NaN) when the span is parallel to its default up vector, so near-vertical
	-- spans use +X as up instead.
	local function spanFrame(from: Vector3, to: Vector3): CFrame
		local direction = (to - from).Unit
		local up = if math.abs(direction.Y) > 0.99 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0)
		return CFrame.lookAt((from + to) / 2, to, up)
	end

	-- Cylinder spanning two points (tubes, angled legs, arcs).
	function kit.rod(name, from, to, diameter, color, material)
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new((to - from).Magnitude, diameter, diameter)
		part.CFrame = spanFrame(from, to) * CFrame.Angles(0, math.rad(90), 0)
		configure(part, name, color, material)
		return part
	end

	-- Box spanning two points; `thickness` uses X and Y, Z is the span length.
	function kit.beam(name, from, to, thickness, color, material)
		local part = Instance.new("Part")
		part.Size = Vector3.new(thickness.X, thickness.Y, (to - from).Magnitude)
		part.CFrame = spanFrame(from, to)
		configure(part, name, color, material)
		return part
	end

	-- Soft seat cushion: box body plus a rounded front bolster (2 parts).
	function kit.cushion(name, size, position, color)
		local radius = size.Y / 2
		local body = kit.box(
			name,
			Vector3.new(size.X, size.Y, size.Z - radius),
			position - Vector3.new(0, 0, radius / 2),
			color,
			Enum.Material.Fabric
		)
		kit.cyl(
			name .. "Edge",
			size.X,
			size.Y,
			position + Vector3.new(0, 0, size.Z / 2 - radius),
			"X",
			color,
			Enum.Material.Fabric
		)
		return body
	end

	-- Ring of box segments in the center frame's XY plane.
	function kit.ring(name, center, radius, thickness, segments, color, material)
		local parts = {}
		local segmentLength = 2 * math.pi * radius / segments * 1.08
		for index = 1, segments do
			local angle = (index - 1) / segments * 2 * math.pi
			local part = Instance.new("Part")
			part.Size = Vector3.new(thickness, segmentLength, thickness)
			part.CFrame = center * CFrame.Angles(0, 0, angle) * CFrame.new(radius, 0, 0)
			configure(part, name, color, material)
			table.insert(parts, part)
		end
		return parts
	end

	function kit.neon(name, size, position, color, shape)
		neonCount += 1
		if neonCount > neonCap then
			error(`{definition.id}: Neon accent {neonCount} exceeds cap {neonCap} for {definition.rarity}`)
		end
		local part = Instance.new("Part")
		part.Shape = shape or Enum.PartType.Block
		part.Size = size
		part.CFrame = CFrame.new(position)
		configure(part, name, color, Enum.Material.Neon)
		part.CanCollide = false
		part.CastShadow = false
		return part
	end

	function kit.rgb(name, size, position, phase, shape, rotation)
		local part =
			kit.neon(name, size, position, Color3.fromHSV(phase % 1, visual.rgbSaturation, visual.rgbValue), shape)
		part.CFrame = CFrame.new(position) * (rotation or CFrame.new())
		part:SetAttribute(Primitives.ATTR_RGB, true)
		part:SetAttribute(Primitives.ATTR_RGB_PHASE, phase % 1)
		return part
	end

	-- The idle part is tagged even with effects off so QA can verify it is
	-- isolated; RarityVfx animates it at runtime.
	function kit.idle(part)
		if definition.rarity ~= "Legendary" then
			error(`{definition.id}: idle animation used on {definition.rarity} item`)
		end
		part:SetAttribute(Primitives.ATTR_IDLE_PART, true)
		part.CanCollide = false
	end

	function kit.darken(color, amount)
		return color:Lerp(BLACK, amount)
	end

	function kit.lighten(color, amount)
		return color:Lerp(WHITE, amount)
	end

	-- Rarity aura: an invisible volume hugging the geometry that carries the
	-- rarity-colored sparkles and light. Always created for tiers with effects
	-- (stable part counts); emitters/lights only when effects are enabled.
	local function addRarityAura()
		local effect = visual.rarityEffects[definition.rarity]
		if effect.particlesPerSecond <= 0 and effect.lightRangeStuds <= 0 then
			return
		end
		local bounds = Primitives.measureBounds(model)
		local size = (bounds.max - bounds.min) * EFFECT_VOLUME_FILL
		local aura = Instance.new("Part")
		aura.Name = Primitives.EFFECT_VOLUME_NAME
		aura.Size = size:Max(Vector3.new(EFFECT_VOLUME_MIN_SIZE, EFFECT_VOLUME_MIN_SIZE, EFFECT_VOLUME_MIN_SIZE))
		aura.CFrame = CFrame.new((bounds.min + bounds.max) / 2)
		aura.Transparency = 1
		aura.Anchored = true
		aura.CanCollide = false
		aura.CanQuery = false
		aura.CanTouch = false
		aura.CastShadow = false
		aura:SetAttribute(Primitives.ATTR_EFFECT_VOLUME, true)
		aura.Parent = model
		if not kit.effectsEnabled then
			return
		end

		local rarityColor = Color3.fromHex(visual.rarityColors[definition.rarity])
		if effect.particlesPerSecond > 0 then
			local emitter = Instance.new("ParticleEmitter")
			emitter.Name = "RaritySparkles"
			emitter.Rate = effect.particlesPerSecond
			emitter.Color = ColorSequence.new(rarityColor)
			emitter.LightEmission = 1
			emitter.LightInfluence = 0
			emitter.Lifetime = NumberRange.new(1.4, 2.4)
			emitter.Speed = NumberRange.new(0.3, 0.9)
			emitter.Rotation = NumberRange.new(0, 360)
			emitter.RotSpeed = NumberRange.new(-90, 90)
			emitter.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.3, 0.22),
				NumberSequenceKeypoint.new(1, 0),
			})
			emitter.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.1),
				NumberSequenceKeypoint.new(1, 1),
			})
			emitter.Shape = Enum.ParticleEmitterShape.Box
			emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
			emitter.EmissionDirection = Enum.NormalId.Top
			emitter.Parent = aura
		end
		if effect.lightRangeStuds > 0 then
			local light = Instance.new("PointLight")
			light.Name = "RarityLight"
			light.Range = effect.lightRangeStuds
			light.Brightness = effect.lightBrightness
			light.Color = rarityColor
			light.Parent = aura
		end
	end

	function kit.finish()
		Primitives.scaleParts(model, Primitives.scaleFactor())
		addRarityAura()
		model:SetAttribute(Primitives.ATTR_CATALOG_ID, definition.id)
		model:SetAttribute("rarity", definition.rarity)
		model:SetAttribute("style", definition.style)
		model:SetAttribute("category", definition.category)
		return model
	end

	return kit
end

return table.freeze(Primitives)
