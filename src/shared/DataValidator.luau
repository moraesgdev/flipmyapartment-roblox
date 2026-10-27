--!strict
-- Pure, side-effect-free validation of GameConfig + catalogs.
-- Inputs are passed in (not required) so tests can feed tampered data.
-- Returns a list of human-readable violations; empty means valid.

local GameConfig = require("./GameConfig")
local Types = require("./Types")

type GameConfig = GameConfig.GameConfig
type FurnitureDefinition = Types.FurnitureDefinition
type CustomerProfile = Types.CustomerProfile

local STYLES = { "Modern", "Gamer", "Rustic", "Minimalist", "Luxury", "Cozy" }
local CATEGORIES = { "Sofa", "Bed", "Table", "Lamp", "Decor" }
local RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }
local UPGRADE_IDS = { "luck", "rollSpeed", "autoRoll", "placementSlots" }
local EXPECTED_CATALOG_SIZE = #STYLES * #CATEGORIES
local EXPECTED_CUSTOMER_COUNT = #STYLES
local MAGNATE_ID = "magnate"
local WEIGHT_TOTAL = 100
local FLOAT_TOLERANCE = 1e-9

local DataValidator = {}

DataValidator.STYLES = table.freeze(STYLES)
DataValidator.CATEGORIES = table.freeze(CATEGORIES)
DataValidator.RARITIES = table.freeze(RARITIES)

local function isFiniteNumber(value: unknown): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isNonNegative(value: unknown): boolean
	return isFiniteNumber(value) and (value :: number) >= 0
end

local function isPositive(value: unknown): boolean
	return isFiniteNumber(value) and (value :: number) > 0
end

local function isNonNegativeInteger(value: unknown): boolean
	return isFiniteNumber(value) and (value :: number) >= 0 and (value :: number) % 1 == 0
end

local function isPositiveInteger(value: unknown): boolean
	return isNonNegativeInteger(value) and (value :: number) > 0
end

local function countKeys(map: { [any]: any }): number
	local count = 0
	for _ in map do
		count += 1
	end
	return count
end

function DataValidator.validateConfig(config: GameConfig): { string }
	local errors: { string } = {}
	local function check(condition: boolean, message: string)
		if not condition then
			table.insert(errors, message)
		end
	end

	check(isPositiveInteger(config.schemaVersion), "schemaVersion must be a positive integer")
	check(
		config.data.profileSchemaVersion == config.schemaVersion,
		"data.profileSchemaVersion must equal schemaVersion"
	)

	-- currency
	local currency = config.currency
	check(isPositiveInteger(currency.rollCost), "currency.rollCost must be a positive integer")
	check(isNonNegativeInteger(currency.startCoins), "currency.startCoins must be a non-negative integer")
	check(currency.minCoins == 0, "currency.minCoins must be 0 (no negative balances)")
	check(currency.startCoins >= currency.rollCost, "currency.startCoins must afford at least one roll")
	check(currency.maxCoins > currency.startCoins, "currency.maxCoins must exceed startCoins")

	-- rarity
	local rarity = config.rarity
	local weightSum = 0
	for rank, name in RARITIES do
		local weight = rarity.weights[name :: any]
		check(isPositive(weight), `rarity.weights.{name} must be positive`)
		if isFiniteNumber(weight) then
			weightSum += weight
		end
		check(rarity.tierRank[name :: any] == rank - 1, `rarity.tierRank.{name} must be {rank - 1}`)
	end
	check(countKeys(rarity.weights) == #RARITIES, "rarity.weights must contain exactly the five rarities")
	check(math.abs(weightSum - WEIGHT_TOTAL) < FLOAT_TOLERANCE, `rarity.weights must sum to {WEIGHT_TOTAL}`)
	check(isPositive(rarity.luckBonusPerLevel), "rarity.luckBonusPerLevel must be positive")
	check(isPositive(rarity.luckTierExponentStep), "rarity.luckTierExponentStep must be positive")
	check(isPositiveInteger(rarity.pityThreshold), "rarity.pityThreshold must be a positive integer")
	check(
		#rarity.pityEligible > 0 and table.find(rarity.pityEligible, "Common") == nil,
		"rarity.pityEligible must be non-empty and exclude Common"
	)
	check(
		isPositive(rarity.randomUnitEpsilon) and rarity.randomUnitEpsilon < 0.01,
		"rarity.randomUnitEpsilon must be in (0, 0.01)"
	)

	-- rolling
	local rolling = config.rolling
	check(isPositive(rolling.minCooldownSeconds), "rolling.minCooldownSeconds must be positive")
	check(
		rolling.baseCooldownSeconds >= rolling.minCooldownSeconds,
		"rolling.baseCooldownSeconds must be >= minCooldownSeconds"
	)
	check(
		rolling.baseCooldownSeconds - config.upgrades.rollSpeed.maxLevel * rolling.cooldownReductionPerSpeedLevelSeconds
			<= rolling.minCooldownSeconds + FLOAT_TOLERANCE,
		"rollSpeed max level must reach rolling.minCooldownSeconds"
	)
	check(
		rolling.baseCooldownSeconds
				- (config.upgrades.rollSpeed.maxLevel - 1) * rolling.cooldownReductionPerSpeedLevelSeconds
			> rolling.minCooldownSeconds + FLOAT_TOLERANCE,
		"rollSpeed max level must not sell levels past rolling.minCooldownSeconds"
	)

	-- base values
	for id, value in config.furnitureBaseValues do
		check(isPositiveInteger(value), `furnitureBaseValues.{id} must be a positive integer`)
	end

	-- placement
	local placement = config.placement
	check(isPositive(placement.studsPerMeter), "placement.studsPerMeter must be positive")
	check(isPositive(placement.gridSizeStuds), "placement.gridSizeStuds must be positive")
	check(
		placement.maxPlacementSlotsInitial
				+ config.upgrades.placementSlots.slotsPerLevel * config.upgrades.placementSlots.maxLevel
			<= placement.maxPlacementSlots,
		"placement slot progression must stay within placement.maxPlacementSlots"
	)
	check(
		placement.maxOccupancyRatio == config.occupancy.maxRatio,
		"placement.maxOccupancyRatio must equal occupancy.maxRatio"
	)
	for _, category in CATEGORIES do
		local dims = placement.dimensionMetersByCategory[category :: any]
		check(
			dims ~= nil and #dims == 3 and isPositive(dims[1]) and isPositive(dims[2]) and isPositive(dims[3]),
			`placement.dimensionMetersByCategory.{category} must be three positive meters`
		)
	end
	local previousBudget = 0
	for _, name in RARITIES do
		local budget = placement.partBudgetByRarity[name :: any]
		check(
			isPositiveInteger(budget) and budget > previousBudget,
			`placement.partBudgetByRarity.{name} must be a positive integer above the lower tier`
		)
		previousBudget = if isFiniteNumber(budget) then budget else previousBudget
	end
	for index, tier in placement.apartmentTiers do
		check(tier.tier == index, `apartmentTiers[{index}].tier must be {index}`)
		check(
			isPositive(tier.widthStuds) and (tier.widthStuds / placement.gridSizeStuds) % 1 == 0,
			`apartmentTiers[{index}].widthStuds must align to the grid`
		)
		check(
			isPositive(tier.depthStuds) and (tier.depthStuds / placement.gridSizeStuds) % 1 == 0,
			`apartmentTiers[{index}].depthStuds must align to the grid`
		)
		check(isNonNegativeInteger(tier.unlockCost), `apartmentTiers[{index}].unlockCost must be an integer >= 0`)
		if index == 1 then
			check(tier.unlockCost == 0, "apartmentTiers[1].unlockCost must be 0")
		end
	end
	check(#placement.apartmentTiers > 0, "placement.apartmentTiers must not be empty")

	-- occupancy curve breakpoints
	local occupancy = config.occupancy
	check(
		0 < occupancy.idealFromRatio
			and occupancy.idealFromRatio < occupancy.idealToRatio
			and occupancy.idealToRatio < occupancy.maxRatio
			and occupancy.maxRatio <= 1,
		"occupancy breakpoints must be strictly increasing within (0, 1]"
	)
	check(occupancy.minimumFactor > 0 and occupancy.minimumFactor <= 1, "occupancy.minimumFactor must be in (0, 1]")
	check(
		occupancy.overcrowdedFactor > 0 and occupancy.overcrowdedFactor <= 1,
		"occupancy.overcrowdedFactor must be in (0, 1]"
	)

	-- offers
	local offers = config.offers
	check(
		0 < offers.randomMin and offers.randomMin <= offers.randomMax,
		"offers.randomMin must be positive and <= randomMax"
	)
	check(isPositive(offers.buyerWalkInSeconds), "offers.buyerWalkInSeconds must be positive")
	check(offers.magnateMultiplier >= 1, "offers.magnateMultiplier must be >= 1")
	check(offers.maxCounterRatio >= 1, "offers.maxCounterRatio must be >= 1")
	check(isPositive(offers.magnateMeanActivePlaySeconds), "offers.magnateMeanActivePlaySeconds must be positive")
	check(
		0 <= offers.counterAcceptanceMin and offers.counterAcceptanceMin <= offers.counterAcceptanceMax,
		"offers counter acceptance bounds must be ordered"
	)

	-- customer settings
	for id, settings in config.customers.settingsById do
		check(
			isPositiveInteger(settings.budgetMin) and settings.budgetMin <= settings.budgetMax,
			`customers.settingsById.{id} budget must be positive and ordered`
		)
		check(isPositiveInteger(settings.patience), `customers.settingsById.{id}.patience must be a positive integer`)
	end

	-- upgrades
	check(countKeys(config.upgrades) == #UPGRADE_IDS, "upgrades must contain exactly four upgrade types")
	for _, id in UPGRADE_IDS do
		check((config.upgrades :: any)[id] ~= nil, `upgrades.{id} must exist`)
	end
	check(config.upgrades.autoRoll.maxLevel == 1, "upgrades.autoRoll.maxLevel must be 1 (unlock only)")

	-- remote limits
	for key, value in config.remoteLimits do
		check(isPositive(value), `remoteLimits.{key} must be positive`)
	end

	-- visual
	for _, style in STYLES do
		local colors = config.visual.colorsByStyle[style :: any]
		local valid = colors ~= nil and #colors == 4
		if valid then
			for _, hex in colors do
				valid = valid and string.match(hex, "^#%x%x%x%x%x%x$") ~= nil
			end
		end
		check(valid, `visual.colorsByStyle.{style} must have four #RRGGBB colors`)
	end
	local visual = config.visual
	check(
		isPositive(visual.boundsToleranceRatio) and visual.boundsToleranceRatio < 1,
		"visual.boundsToleranceRatio must be in (0, 1)"
	)
	check(
		isPositive(visual.boundsMinFillRatio) and visual.boundsMinFillRatio <= 1,
		"visual.boundsMinFillRatio must be in (0, 1]"
	)
	check(isPositive(visual.showroomSpacingStuds), "visual.showroomSpacingStuds must be positive")
	local origin = visual.showroomOriginStuds
	check(
		#origin == 3 and isFiniteNumber(origin[1]) and isFiniteNumber(origin[2]) and isFiniteNumber(origin[3]),
		"visual.showroomOriginStuds must be three finite numbers"
	)
	local function isHex(value: unknown): boolean
		return type(value) == "string" and string.match(value, "^#%x%x%x%x%x%x$") ~= nil
	end
	local function isRatio(value: unknown): boolean
		return isFiniteNumber(value) and (value :: number) >= 0 and (value :: number) <= 1
	end
	check(isHex(visual.showroomFloorColor), "visual.showroomFloorColor must be #RRGGBB")
	check(isHex(visual.showroomPodiumColor), "visual.showroomPodiumColor must be #RRGGBB")
	check(isPositive(visual.showroomPodiumHeightStuds), "visual.showroomPodiumHeightStuds must be positive")
	check(isNonNegative(visual.showroomPodiumMarginStuds), "visual.showroomPodiumMarginStuds must be >= 0")
	local labelSize = visual.showroomLabelSizeStuds
	check(
		#labelSize == 2
			and isPositive(labelSize[1])
			and isPositive(labelSize[2])
			and labelSize[1] < visual.showroomSpacingStuds,
		"visual.showroomLabelSizeStuds must be two positive numbers narrower than the spacing"
	)

	-- Rarity language: every tier has a color, a Neon cap and an effect row;
	-- caps and effect strength never decrease as rarity rises.
	local previousNeon, previousParticles, previousRange = 0, 0, 0
	for _, name in RARITIES do
		local key = name :: any
		check(isHex(visual.rarityColors[key]), `visual.rarityColors.{name} must be #RRGGBB`)
		local neon = visual.neonMaxPartsByRarity[key]
		check(
			isNonNegativeInteger(neon) and neon >= previousNeon,
			`visual.neonMaxPartsByRarity.{name} must be an integer >= the lower tier`
		)
		previousNeon = if isFiniteNumber(neon) then neon else previousNeon
		local effect = visual.rarityEffects[key]
		if effect == nil then
			table.insert(errors, `visual.rarityEffects.{name} missing`)
		else
			check(
				isNonNegative(effect.particlesPerSecond) and effect.particlesPerSecond >= previousParticles,
				`visual.rarityEffects.{name}.particlesPerSecond must be >= the lower tier`
			)
			check(
				isNonNegative(effect.lightRangeStuds) and effect.lightRangeStuds >= previousRange,
				`visual.rarityEffects.{name}.lightRangeStuds must be >= the lower tier`
			)
			check(isNonNegative(effect.lightBrightness), `visual.rarityEffects.{name}.lightBrightness must be >= 0`)
			previousParticles = if isFiniteNumber(effect.particlesPerSecond)
				then effect.particlesPerSecond
				else previousParticles
			previousRange = if isFiniteNumber(effect.lightRangeStuds) then effect.lightRangeStuds else previousRange
		end
	end
	check(
		isNonNegativeInteger(visual.gamerStyleNeonBonusParts),
		"visual.gamerStyleNeonBonusParts must be a non-negative integer"
	)
	check(isPositive(visual.legendaryIdleHzMax), "visual.legendaryIdleHzMax must be positive")
	check(isNonNegative(visual.legendaryIdleAmplitudeStudsMax), "visual.legendaryIdleAmplitudeStudsMax must be >= 0")
	check(isPositive(visual.rgbCycleHz), "visual.rgbCycleHz must be positive")
	check(isPositive(visual.rgbUpdateHz), "visual.rgbUpdateHz must be positive")
	check(isRatio(visual.rgbSaturation) and isRatio(visual.rgbValue), "visual.rgbSaturation/rgbValue must be in [0, 1]")
	check(
		isRatio(visual.metalReflectance) and isRatio(visual.glassReflectance),
		"visual.metalReflectance/glassReflectance must be in [0, 1]"
	)

	local lighting = visual.lighting
	check(isHex(lighting.ambient) and isHex(lighting.outdoorAmbient), "visual.lighting ambient colors must be #RRGGBB")
	check(
		isFiniteNumber(lighting.clockTime) and lighting.clockTime >= 0 and lighting.clockTime < 24,
		"visual.lighting.clockTime must be in [0, 24)"
	)
	for _, key in
		{
			"brightness",
			"environmentDiffuseScale",
			"environmentSpecularScale",
			"bloomIntensity",
			"bloomSize",
			"bloomThreshold",
			"atmosphereDensity",
			"atmosphereHaze",
		}
	do
		check(isNonNegative((lighting :: any)[key]), `visual.lighting.{key} must be a finite number >= 0`)
	end
	for _, key in { "colorCorrectionContrast", "colorCorrectionSaturation", "colorCorrectionBrightness" } do
		local value = (lighting :: any)[key]
		check(isFiniteNumber(value) and math.abs(value) <= 1, `visual.lighting.{key} must be in [-1, 1]`)
	end

	-- data / debug
	check(
		config.data.storeName ~= config.data.developerTestStoreName,
		"data.storeName and developerTestStoreName must differ"
	)
	check(not config.debug.showroomEnabled, "debug.showroomEnabled must be false in committed config")
	check(
		isPositiveInteger(config.remoteLimits.requestIdCacheSize),
		"remoteLimits.requestIdCacheSize must be a positive integer"
	)
	check(
		isPositiveInteger(config.remoteLimits.maxRequestIdLength),
		"remoteLimits.maxRequestIdLength must be a positive integer"
	)
	local apartment = config.apartment
	for _, key in
		{ "wallHeightMeters", "wallThicknessStuds", "entranceWidthMeters", "entranceDepthMeters", "porchDepthStuds" }
	do
		check(isPositive((apartment :: any)[key]), `apartment.{key} must be positive`)
	end
	check(isNonNegative(apartment.plotGapStuds), "apartment.plotGapStuds must be >= 0")
	check(isPositiveInteger(apartment.maxPlots), "apartment.maxPlots must be a positive integer")
	for _, key in { "floorColor", "wallColor", "trimColor" } do
		local value = (apartment :: any)[key]
		check(
			type(value) == "string" and string.match(value, "^#%x%x%x%x%x%x$") ~= nil,
			`apartment.{key} must be #RRGGBB`
		)
	end
	local smallestTier = placement.apartmentTiers[1]
	if smallestTier then
		check(
			apartment.entranceWidthMeters * placement.studsPerMeter < smallestTier.widthStuds,
			"apartment entrance must be narrower than the smallest tier"
		)
	end

	local studioCoins = config.debug.studioEphemeralStartCoins
	check(
		isNonNegativeInteger(studioCoins) and studioCoins >= currency.startCoins and studioCoins <= currency.maxCoins,
		"debug.studioEphemeralStartCoins must be an integer between startCoins and maxCoins"
	)

	return errors
end

function DataValidator.validateCatalog(config: GameConfig, catalog: { FurnitureDefinition }): { string }
	local errors: { string } = {}
	local function check(condition: boolean, message: string)
		if not condition then
			table.insert(errors, message)
		end
	end

	check(
		#catalog == EXPECTED_CATALOG_SIZE,
		`catalog must contain exactly {EXPECTED_CATALOG_SIZE} items, got {#catalog}`
	)

	local seenIds: { [string]: boolean } = {}
	local seenPairs: { [string]: boolean } = {}
	local rarityCounts: { [string]: number } = {}
	for _, item in catalog do
		check(not seenIds[item.id], `duplicate furniture id "{item.id}"`)
		seenIds[item.id] = true

		local pair = `{item.style}/{item.category}`
		check(not seenPairs[pair], `duplicate style/category pair {pair}`)
		seenPairs[pair] = true

		check(table.find(STYLES, item.style) ~= nil, `"{item.id}" has unknown style {item.style}`)
		check(table.find(CATEGORIES, item.category) ~= nil, `"{item.id}" has unknown category {item.category}`)
		check(table.find(RARITIES, item.rarity) ~= nil, `"{item.id}" has unknown rarity {item.rarity}`)
		rarityCounts[item.rarity] = (rarityCounts[item.rarity] or 0) + 1

		check(item.builderId == item.id, `"{item.id}" must have a dedicated builderId equal to its id`)
		check(#item.visualBrief >= 20, `"{item.id}" visualBrief is too short`)
		check(#item.name > 0, `"{item.id}" must have a name`)
		check(
			config.furnitureBaseValues[item.id] ~= nil and item.baseValue == config.furnitureBaseValues[item.id],
			`"{item.id}" baseValue must resolve from GameConfig.furnitureBaseValues`
		)
	end

	for _, style in STYLES do
		for _, category in CATEGORIES do
			check(seenPairs[`{style}/{category}`] == true, `missing style/category pair {style}/{category}`)
		end
	end
	for _, name in RARITIES do
		check((rarityCounts[name] or 0) > 0, `rarity {name} has no catalog item`)
	end
	for id in config.furnitureBaseValues do
		check(seenIds[id] == true, `GameConfig.furnitureBaseValues has orphan key "{id}"`)
	end

	return errors
end

function DataValidator.validateCustomers(config: GameConfig, customers: { CustomerProfile }): { string }
	local errors: { string } = {}
	local function check(condition: boolean, message: string)
		if not condition then
			table.insert(errors, message)
		end
	end

	check(
		#customers == EXPECTED_CUSTOMER_COUNT,
		`exactly {EXPECTED_CUSTOMER_COUNT} customer profiles required, got {#customers}`
	)

	local seenIds: { [string]: boolean } = {}
	local seenStyles: { [string]: boolean } = {}
	local rareIds: { string } = {}
	for _, customer in customers do
		check(not seenIds[customer.id], `duplicate customer id "{customer.id}"`)
		seenIds[customer.id] = true
		check(not seenStyles[customer.preferredStyle], `duplicate preferred style {customer.preferredStyle}`)
		seenStyles[customer.preferredStyle] = true
		check(#string.gsub(customer.dialogue, "%s", "") > 10, `"{customer.id}" needs authored dialogue`)
		if customer.rare then
			table.insert(rareIds, customer.id)
		end

		local settings = config.customers.settingsById[customer.id]
		check(
			settings ~= nil
				and customer.budgetMin == settings.budgetMin
				and customer.budgetMax == settings.budgetMax
				and customer.patience == settings.patience,
			`"{customer.id}" numbers must resolve from GameConfig.customers.settingsById`
		)
	end

	for _, style in STYLES do
		check(seenStyles[style] == true, `no customer prefers {style}`)
	end
	check(#rareIds == 1 and rareIds[1] == MAGNATE_ID, `exactly one rare customer ("{MAGNATE_ID}") required`)
	for id in config.customers.settingsById do
		check(seenIds[id] == true, `GameConfig.customers.settingsById has orphan key "{id}"`)
	end

	return errors
end

function DataValidator.validateAll(
	config: GameConfig,
	catalog: { FurnitureDefinition },
	customers: { CustomerProfile }
): { string }
	local errors = DataValidator.validateConfig(config)
	for _, extra in
		{ DataValidator.validateCatalog(config, catalog), DataValidator.validateCustomers(config, customers) }
	do
		table.move(extra, 1, #extra, #errors + 1, errors)
	end
	return errors
end

return table.freeze(DataValidator)
