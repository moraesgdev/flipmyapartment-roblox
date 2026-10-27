--!strict
-- Maps catalogId -> dedicated builder and produces a furniture Model
-- (docs/04 §6). Output is cosmetic only; no economic value comes from here.

local FurnitureCatalog = require("../FurnitureCatalog")
local MeshAssembler = require("./MeshAssembler")
local Primitives = require("./Primitives")
local Types = require("../Types")

type Kit = Primitives.Kit
type Builder = (kit: Kit) -> ()

local styleModules: { { [string]: Builder } } = {
	require("./Builders/Modern"),
	require("./Builders/Gamer"),
	require("./Builders/Rustic"),
	require("./Builders/Minimalist"),
	require("./Builders/Luxury"),
	require("./Builders/Cozy"),
}

local registry: { [string]: Builder } = {}
for _, builders in styleModules do
	for builderId, builder in builders do
		if registry[builderId] ~= nil then
			error(`FurnitureFactory: duplicate builder "{builderId}"`)
		end
		registry[builderId] = builder
	end
end

-- Fail at require time if the registry and catalog disagree.
for _, definition in FurnitureCatalog.list do
	if registry[definition.builderId] == nil then
		error(`FurnitureFactory: no builder registered for "{definition.builderId}"`)
	end
end
for builderId in registry do
	if FurnitureCatalog.get(builderId) == nil then
		error(`FurnitureFactory: builder "{builderId}" has no catalog entry`)
	end
end

local MESH_LIBRARY_NAME = "FurnitureMeshes"

-- Blender meshes (ADR-0008) are preferred; the Part builders remain the
-- fallback when the library or an item's template is missing or invalid.
local meshLibraryOverride: Instance? = nil
local hasOverride = false
local meshIssues: { [string]: string } = {}

local FurnitureFactory = {}
FurnitureFactory.SOURCE_ATTRIBUTE = "builtFrom"

-- Tests (and tools) inject a library explicitly; nil restores auto-discovery
-- of ReplicatedStorage.FurnitureMeshes.
function FurnitureFactory.setMeshLibrary(library: Instance?)
	meshLibraryOverride = library
	hasOverride = library ~= nil
	table.clear(meshIssues)
end

local function meshLibrary(): Instance?
	if hasOverride then
		return meshLibraryOverride
	end
	return game:GetService("ReplicatedStorage"):FindFirstChild(MESH_LIBRARY_NAME)
end

-- Reasons a mesh template was rejected (catalogId -> reason), for QA.
function FurnitureFactory.meshIssues(): { [string]: string }
	return table.clone(meshIssues)
end

function FurnitureFactory.build(catalogId: string, options: Primitives.BuildOptions?): Model
	local definition: Types.FurnitureDefinition? = FurnitureCatalog.get(catalogId)
	if definition == nil then
		error(`FurnitureFactory: unknown catalogId "{catalogId}"`)
	end
	local library = meshLibrary()
	local template = if library then library:FindFirstChild(catalogId) else nil
	if template and meshIssues[catalogId] == nil then
		local kit = Primitives.newKit(definition, options)
		local problem = MeshAssembler.assemble(kit, template)
		if problem == nil then
			local model = kit.finish()
			model:SetAttribute(FurnitureFactory.SOURCE_ATTRIBUTE, "mesh")
			return model
		end
		-- Remember once; never crash a reveal over a bad asset.
		meshIssues[catalogId] = problem
		kit.model:Destroy()
	end
	local kit = Primitives.newKit(definition, options)
	registry[definition.builderId](kit)
	local model = kit.finish()
	model:SetAttribute(FurnitureFactory.SOURCE_ATTRIBUTE, "parts")
	return model
end

function FurnitureFactory.registeredIds(): { string }
	local ids = {}
	for builderId in registry do
		table.insert(ids, builderId)
	end
	table.sort(ids)
	return ids
end

return table.freeze(FurnitureFactory)
