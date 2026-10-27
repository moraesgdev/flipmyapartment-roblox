--!strict
-- Assembles a furniture Model from the imported Blender MeshParts
-- (ReplicatedStorage.FurnitureMeshes, ADR-0008). Each MeshPart is a slot:
-- its Color, Material, Reflectance, transparency, RGB phase and idle tag are
-- applied here from MeshSlots + GameConfig, so the imported meshes stay grey
-- and all look tuning stays in config.

local GameConfig = require("../GameConfig")
local MeshSlots = require("./MeshSlots")
local Primitives = require("./Primitives")

type Kit = Primitives.Kit

-- The FBX export faces -Z in Roblox; the game convention is +Z front
-- (measured on the imported assets: front strips at -Z, headboards at +X).
local IMPORT_ROTATION = CFrame.Angles(0, math.pi, 0)
-- Roblox's Fabric texture is a coarse knit that greys and dirties mesh
-- upholstery at furniture scale (owner Studio review, 2026-10-26); the smooth
-- finish matches the approved Blender look. Slot specs keep "Fabric" as intent.
local MATERIAL_OVERRIDES: { [string]: string } = { Fabric = "SmoothPlastic" }
local SWATCHES = { body = true, secondary = true, highlight = true, contrast = true }
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)

local MeshAssembler = {}

local function slotColor(kit: Kit, spec: MeshSlots.SlotSpec): Color3
	local colors = kit.colors :: any
	local base: Color3 = if SWATCHES[spec.color] then colors[spec.color] else Color3.fromHex(spec.color)
	if spec.shade > 0 then
		return base:Lerp(WHITE, spec.shade)
	elseif spec.shade < 0 then
		return base:Lerp(BLACK, -spec.shade)
	end
	return base
end

-- Fills `kit.model` from `template` (a Model of MeshParts named by slot).
-- Returns nil on success, or a reason; on failure the kit must be discarded.
function MeshAssembler.assemble(kit: Kit, template: Instance): string?
	local id = kit.definition.id
	local item = MeshSlots[id]
	if item == nil then
		return `no MeshSlots entry for {id}`
	end

	local parts: { BasePart } = {}
	for _, child in template:GetDescendants() do
		if child:IsA("BasePart") then
			if item.slots[child.Name] == nil then
				return `{id}: unexpected mesh "{child.Name}"`
			end
			table.insert(parts, child)
		end
	end
	for slot in item.slots do
		local found = false
		for _, part in parts do
			if part.Name == slot then
				found = true
				break
			end
		end
		if not found then
			return `{id}: missing mesh for slot "{slot}"`
		end
	end

	-- Normalize to the floor-contact center (imported positions are arbitrary).
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, part in parts do
		local half = part.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local corner = part.CFrame * Vector3.new(sx * half.X, sy * half.Y, sz * half.Z)
					lo = lo:Min(corner)
					hi = hi:Max(corner)
				end
			end
		end
	end
	local pivot = CFrame.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
	local toItem = IMPORT_ROTATION * pivot:Inverse()

	local visual = GameConfig.visual
	for _, source in parts do
		local spec = item.slots[source.Name]
		local part = source:Clone()
		part.CFrame = toItem * source.CFrame
		part.Anchored = true
		part.CanTouch = false
		part.Material = (Enum.Material :: any)[MATERIAL_OVERRIDES[spec.material] or spec.material]
		part.Transparency = spec.transparency
		part.Reflectance = if spec.material == "Metal"
			then visual.metalReflectance
			elseif spec.material == "Glass" then visual.glassReflectance
			else 0
		if spec.rgbPhase ~= nil then
			part.Color = Color3.fromHSV(spec.rgbPhase % 1, visual.rgbSaturation, visual.rgbValue)
			part:SetAttribute(Primitives.ATTR_RGB, true)
			part:SetAttribute(Primitives.ATTR_RGB_PHASE, spec.rgbPhase % 1)
		else
			part.Color = slotColor(kit, spec)
		end
		if spec.material == "Neon" then
			part.CanCollide = false
			part.CastShadow = false
		end
		if item.idleSlot == source.Name then
			part:SetAttribute(Primitives.ATTR_IDLE_PART, true)
			part.CanCollide = false
		end
		part.Parent = kit.model
	end
	return nil
end

return table.freeze(MeshAssembler)
