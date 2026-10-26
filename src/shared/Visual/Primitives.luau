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
	-- Attach Legendary light/particles. Off for previews, thumbnails and tests.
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
	legendaryEffects: (emitterPart: BasePart, idlePart: BasePart?) -> (),
	darken: (color: Color3, amount: number) -> Color3,
	lighten: (color: Color3, amount: number) -> Color3,
	finish: () -> Model,
}

local ROOT_SIZE = 0.2
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local NEON_ALLOWED: { [string]: boolean } = { Epic = true, Legendary = true }

-- Attribute names shared with ModelInspector / RarityVfx.
local Primitives = {}
Primitives.ATTR_CATALOG_ID = "catalogId"
Primitives.ATTR_IDLE_PART = "IdleAnimated"
Primitives.ROOT_NAME = "Root"

function Primitives.colorsForStyle(style: Types.Style): Colors
	local swatches = GameConfig.visual.colorsByStyle[style]
	return {
		body = Color3.fromHex(swatches[1]),
		secondary = Color3.fromHex(swatches[2]),
		highlight = Color3.fromHex(swatches[3]),
		contrast = Color3.fromHex(swatches[4]),
	}
end

function Primitives.nominalSize(category: Types.Category): Vector3
	local meters = GameConfig.placement.dimensionMetersByCategory[category]
	local scale = GameConfig.placement.studsPerMeter
	-- Seed order is {width, depth, height}; Roblox Vector3 is (X, Y, Z).
	return Vector3.new(meters[1] * scale, meters[3] * scale, meters[2] * scale)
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

	local nominal = Primitives.nominalSize(definition.category)
	local neonCount = 0
	local neonCap = if NEON_ALLOWED[definition.rarity] then GameConfig.visual.epicNeonMaxAccentParts else 0

	local function configure(part: BasePart, name: string, color: Color3, material: Enum.Material)
		part.Name = name
		part.Color = color
		part.Material = material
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

	-- Legendary only. The idle part is tagged even with effects off so QA can
	-- verify it is isolated; RarityVfx animates it at runtime.
	function kit.legendaryEffects(emitterPart, idlePart)
		if definition.rarity ~= "Legendary" then
			error(`{definition.id}: legendaryEffects used on {definition.rarity} item`)
		end
		if idlePart then
			idlePart:SetAttribute(Primitives.ATTR_IDLE_PART, true)
			idlePart.CanCollide = false
		end
		if not kit.effectsEnabled then
			return
		end
		local visual = GameConfig.visual
		local light = Instance.new("PointLight")
		light.Range = visual.legendaryPointLightRangeStudsMax
		light.Brightness = visual.legendaryPointLightBrightnessMax
		light.Color = kit.colors.highlight
		light.Parent = emitterPart

		local emitter = Instance.new("ParticleEmitter")
		emitter.Rate = visual.legendaryParticlesPerSecondMax
		emitter.Lifetime = NumberRange.new(1.2, 2)
		emitter.Speed = NumberRange.new(0.4, 0.8)
		emitter.Size = NumberSequence.new(0.12)
		emitter.Color = ColorSequence.new(kit.colors.highlight)
		emitter.LightEmission = 0.6
		emitter.Parent = emitterPart
	end

	function kit.darken(color, amount)
		return color:Lerp(BLACK, amount)
	end

	function kit.lighten(color, amount)
		return color:Lerp(WHITE, amount)
	end

	function kit.finish()
		model:SetAttribute(Primitives.ATTR_CATALOG_ID, definition.id)
		model:SetAttribute("rarity", definition.rarity)
		model:SetAttribute("style", definition.style)
		model:SetAttribute("category", definition.category)
		return model
	end

	return kit
end

return table.freeze(Primitives)
