--!strict
-- Immutable furniture catalog (6 styles x 5 categories = 30 items).
-- Authored metadata is transcribed from data/furniture-catalog.seed.json;
-- baseValue is resolved from GameConfig and never duplicated here.

local GameConfig = require("./GameConfig")
local Types = require("./Types")

type FurnitureRecord = Types.FurnitureRecord
type FurnitureDefinition = Types.FurnitureDefinition
type Rarity = Types.Rarity

local RECORDS: { FurnitureRecord } = {
	{
		id = "modern_sofa",
		name = "Linear Sofa",
		style = "Modern",
		category = "Sofa",
		rarity = "Common",
		builderId = "modern_sofa",
		visualBrief = "low modular silhouette, metal feet and split cushions",
	},
	{
		id = "modern_bed",
		name = "Platform Bed",
		style = "Modern",
		category = "Bed",
		rarity = "Uncommon",
		builderId = "modern_bed",
		visualBrief = "floating bed frame, layered pillows and narrow base",
	},
	{
		id = "modern_table",
		name = "Glassline Table",
		style = "Modern",
		category = "Table",
		rarity = "Rare",
		builderId = "modern_table",
		visualBrief = "angled tubular base and translucent inset",
	},
	{
		id = "modern_lamp",
		name = "Arc Lamp",
		style = "Modern",
		category = "Lamp",
		rarity = "Common",
		builderId = "modern_lamp",
		visualBrief = "curved arm and dome shade",
	},
	{
		id = "modern_decor",
		name = "Mono Sculpture",
		style = "Modern",
		category = "Decor",
		rarity = "Epic",
		builderId = "modern_decor",
		visualBrief = "asymmetric intersecting rings and pedestal",
	},
	{
		id = "gamer_sofa",
		name = "Pixel Sofa",
		style = "Gamer",
		category = "Sofa",
		rarity = "Common",
		builderId = "gamer_sofa",
		visualBrief = "angular seat, segmented armrests, seam pattern",
	},
	{
		id = "gamer_bed",
		name = "RGB Pod Bed",
		style = "Gamer",
		category = "Bed",
		rarity = "Rare",
		builderId = "gamer_bed",
		visualBrief = "headboard frame, illuminated edges, stacked pillows",
	},
	{
		id = "gamer_table",
		name = "Console Desk",
		style = "Gamer",
		category = "Table",
		rarity = "Common",
		builderId = "gamer_table",
		visualBrief = "tapered tabletop, monitor support and cable channel",
	},
	{
		id = "gamer_lamp",
		name = "Pulse Lamp",
		style = "Gamer",
		category = "Lamp",
		rarity = "Epic",
		builderId = "gamer_lamp",
		visualBrief = "hexagonal tower with subtle Neon accents",
	},
	{
		id = "gamer_decor",
		name = "Holo Totem",
		style = "Gamer",
		category = "Decor",
		rarity = "Legendary",
		builderId = "gamer_decor",
		visualBrief = "layered futuristic pedestal with a hovering element",
	},
	{
		id = "rustic_sofa",
		name = "Timber Sofa",
		style = "Rustic",
		category = "Sofa",
		rarity = "Uncommon",
		builderId = "rustic_sofa",
		visualBrief = "wood frame, softened seat cushions",
	},
	{
		id = "rustic_bed",
		name = "Cabin Bed",
		style = "Rustic",
		category = "Bed",
		rarity = "Common",
		builderId = "rustic_bed",
		visualBrief = "plank headboard and fabric cover",
	},
	{
		id = "rustic_table",
		name = "Farmhouse Table",
		style = "Rustic",
		category = "Table",
		rarity = "Uncommon",
		builderId = "rustic_table",
		visualBrief = "cross braces, thick top and beveled edge",
	},
	{
		id = "rustic_lamp",
		name = "Lantern Lamp",
		style = "Rustic",
		category = "Lamp",
		rarity = "Common",
		builderId = "rustic_lamp",
		visualBrief = "wooden base, cage frame and warm diffuser",
	},
	{
		id = "rustic_decor",
		name = "Carved Totem",
		style = "Rustic",
		category = "Decor",
		rarity = "Rare",
		builderId = "rustic_decor",
		visualBrief = "hand-carved stepped silhouette",
	},
	{
		id = "minimalist_sofa",
		name = "Forma Sofa",
		style = "Minimalist",
		category = "Sofa",
		rarity = "Common",
		builderId = "minimalist_sofa",
		visualBrief = "single continuous soft silhouette",
	},
	{
		id = "minimalist_bed",
		name = "Zen Bed",
		style = "Minimalist",
		category = "Bed",
		rarity = "Uncommon",
		builderId = "minimalist_bed",
		visualBrief = "low bed platform with restrained pillows",
	},
	{
		id = "minimalist_table",
		name = "Slim Table",
		style = "Minimalist",
		category = "Table",
		rarity = "Common",
		builderId = "minimalist_table",
		visualBrief = "thin top with four rounded legs",
	},
	{
		id = "minimalist_lamp",
		name = "Halo Lamp",
		style = "Minimalist",
		category = "Lamp",
		rarity = "Rare",
		builderId = "minimalist_lamp",
		visualBrief = "thin cantilever and halo ring",
	},
	{
		id = "minimalist_decor",
		name = "Balance Sculpture",
		style = "Minimalist",
		category = "Decor",
		rarity = "Epic",
		builderId = "minimalist_decor",
		visualBrief = "balanced pebbles with restrained detail",
	},
	{
		id = "luxury_sofa",
		name = "Velvet Chester Sofa",
		style = "Luxury",
		category = "Sofa",
		rarity = "Epic",
		builderId = "luxury_sofa",
		visualBrief = "tufted seat, rounded arms, gold trim accents",
	},
	{
		id = "luxury_bed",
		name = "Imperial Bed",
		style = "Luxury",
		category = "Bed",
		rarity = "Legendary",
		builderId = "luxury_bed",
		visualBrief = "tall stepped upholstered headboard and ornate corner details",
	},
	{
		id = "luxury_table",
		name = "Marble Table",
		style = "Luxury",
		category = "Table",
		rarity = "Rare",
		builderId = "luxury_table",
		visualBrief = "marble-like top and elegant pedestal",
	},
	{
		id = "luxury_lamp",
		name = "Crystal Lamp",
		style = "Luxury",
		category = "Lamp",
		rarity = "Epic",
		builderId = "luxury_lamp",
		visualBrief = "layered angular shades and metal stem",
	},
	{
		id = "luxury_decor",
		name = "Gilded Crown",
		style = "Luxury",
		category = "Decor",
		rarity = "Legendary",
		builderId = "luxury_decor",
		visualBrief = "metallic rings and floating centerpiece",
	},
	{
		id = "cozy_sofa",
		name = "Cloud Sofa",
		style = "Cozy",
		category = "Sofa",
		rarity = "Rare",
		builderId = "cozy_sofa",
		visualBrief = "plush bulging cushions and rounded armrests",
	},
	{
		id = "cozy_bed",
		name = "Nest Bed",
		style = "Cozy",
		category = "Bed",
		rarity = "Uncommon",
		builderId = "cozy_bed",
		visualBrief = "quilted blanket folds and thick headboard",
	},
	{
		id = "cozy_table",
		name = "Hearth Table",
		style = "Cozy",
		category = "Table",
		rarity = "Common",
		builderId = "cozy_table",
		visualBrief = "organic rounded top and tapered legs",
	},
	{
		id = "cozy_lamp",
		name = "Warmglow Lamp",
		style = "Cozy",
		category = "Lamp",
		rarity = "Uncommon",
		builderId = "cozy_lamp",
		visualBrief = "fabric cylindrical shade with warm bulb",
	},
	{
		id = "cozy_decor",
		name = "Books and Blanket",
		style = "Cozy",
		category = "Decor",
		rarity = "Common",
		builderId = "cozy_decor",
		visualBrief = "stack of books with folded textile",
	},
}

local list: { FurnitureDefinition } = {}
local byId: { [string]: FurnitureDefinition } = {}
local idsByRarity: { [Rarity]: { string } } = {
	Common = {},
	Uncommon = {},
	Rare = {},
	Epic = {},
	Legendary = {},
}

for _, record in RECORDS do
	if byId[record.id] ~= nil then
		error(`FurnitureCatalog: duplicate id "{record.id}"`)
	end
	local baseValue = GameConfig.furnitureBaseValues[record.id]
	if baseValue == nil then
		-- Fail loudly: a missing price must never fall back to a default.
		error(`FurnitureCatalog: no GameConfig.furnitureBaseValues entry for "{record.id}"`)
	end
	local definition: FurnitureDefinition = table.freeze({
		id = record.id,
		name = record.name,
		style = record.style,
		category = record.category,
		rarity = record.rarity,
		baseValue = baseValue,
		builderId = record.builderId,
		visualBrief = record.visualBrief,
	})
	table.insert(list, definition)
	byId[record.id] = definition
	table.insert(idsByRarity[record.rarity], record.id)
end

for _, ids in idsByRarity do
	table.freeze(ids)
end

local FurnitureCatalog = {}

FurnitureCatalog.list = table.freeze(list)

function FurnitureCatalog.get(id: string): FurnitureDefinition?
	return byId[id]
end

function FurnitureCatalog.idsWithRarity(rarity: Rarity): { string }
	return idsByRarity[rarity]
end

return table.freeze(FurnitureCatalog)
