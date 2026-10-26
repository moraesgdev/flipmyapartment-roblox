--!strict
-- Six buyer personalities, one per style; The Magnate is the rare Luxury buyer.
-- Authored text is transcribed from data/customer-profiles.seed.json; budgets
-- and patience are resolved from GameConfig.customers.settingsById.

local GameConfig = require("./GameConfig")
local Types = require("./Types")

type CustomerRecord = Types.CustomerRecord
type CustomerProfile = Types.CustomerProfile

local RECORDS: { CustomerRecord } = {
	{
		id = "curator",
		name = "Olivia, the Curator",
		preferredStyle = "Modern",
		rare = false,
		dialogue = "I love clean lines. Surprise me with something intentional.",
	},
	{
		id = "streamer",
		name = "Kai, the Streamer",
		preferredStyle = "Gamer",
		rare = false,
		dialogue = "If it looks like a streaming setup, I am interested.",
	},
	{
		id = "artisan",
		name = "Bento, the Artisan",
		preferredStyle = "Rustic",
		rare = false,
		dialogue = "Real warmth and rustic textures make a place feel alive.",
	},
	{
		id = "architect",
		name = "Nina, the Architect",
		preferredStyle = "Minimalist",
		rare = false,
		dialogue = "Less noise, more balance. Every item needs a purpose.",
	},
	{
		id = "homebody",
		name = "Lia, the Homebody",
		preferredStyle = "Cozy",
		rare = false,
		dialogue = "Make me feel at home the second I walk in.",
	},
	{
		id = "magnate",
		name = "The Magnate",
		preferredStyle = "Luxury",
		rare = true,
		dialogue = "Show me an exceptional apartment and I will pay accordingly.",
	},
}

local list: { CustomerProfile } = {}
local byId: { [string]: CustomerProfile } = {}

for _, record in RECORDS do
	if byId[record.id] ~= nil then
		error(`CustomerProfiles: duplicate id "{record.id}"`)
	end
	local settings = GameConfig.customers.settingsById[record.id]
	if settings == nil then
		error(`CustomerProfiles: no GameConfig.customers.settingsById entry for "{record.id}"`)
	end
	local profile: CustomerProfile = table.freeze({
		id = record.id,
		name = record.name,
		preferredStyle = record.preferredStyle,
		rare = record.rare,
		dialogue = record.dialogue,
		budgetMin = settings.budgetMin,
		budgetMax = settings.budgetMax,
		patience = settings.patience,
	})
	table.insert(list, profile)
	byId[record.id] = profile
end

local CustomerProfiles = {}

CustomerProfiles.list = table.freeze(list)

function CustomerProfiles.get(id: string): CustomerProfile?
	return byId[id]
end

return table.freeze(CustomerProfiles)
