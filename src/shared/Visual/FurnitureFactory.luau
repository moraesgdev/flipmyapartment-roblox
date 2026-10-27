--!strict
-- Maps catalogId -> dedicated builder and produces a furniture Model
-- (docs/04 §6). Output is cosmetic only; no economic value comes from here.

local FurnitureCatalog = require("../FurnitureCatalog")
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

local FurnitureFactory = {}

function FurnitureFactory.build(catalogId: string, options: Primitives.BuildOptions?): Model
	local definition: Types.FurnitureDefinition? = FurnitureCatalog.get(catalogId)
	if definition == nil then
		error(`FurnitureFactory: unknown catalogId "{catalogId}"`)
	end
	local kit = Primitives.newKit(definition, options)
	registry[definition.builderId](kit)
	return kit.finish()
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
