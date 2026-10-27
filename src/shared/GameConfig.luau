--!strict
-- Canonical runtime tuning source. Transcribed from data/game-config.seed.json
-- (schema v1); tests/seed_parity.spec.luau fails if the two drift apart.
-- Every table is deep-frozen so no module can mutate tuning at runtime.

local Types = require("./Types")

type Rarity = Types.Rarity
type Style = Types.Style
type Category = Types.Category

export type UpgradeCurve = {
	maxLevel: number,
	baseCost: number,
	costMultiplier: number,
}

export type ApartmentTier = {
	tier: number,
	widthStuds: number,
	depthStuds: number,
	unlockCost: number,
}

export type CustomerSettings = {
	budgetMin: number,
	budgetMax: number,
	patience: number,
}

export type RarityEffect = {
	particlesPerSecond: number,
	lightRangeStuds: number,
	lightBrightness: number,
}

export type LightingSettings = {
	brightness: number,
	clockTime: number,
	environmentDiffuseScale: number,
	environmentSpecularScale: number,
	ambient: string,
	outdoorAmbient: string,
	bloomIntensity: number,
	bloomSize: number,
	bloomThreshold: number,
	colorCorrectionContrast: number,
	colorCorrectionSaturation: number,
	colorCorrectionBrightness: number,
	atmosphereDensity: number,
	atmosphereHaze: number,
}

export type GameConfig = {
	schemaVersion: number,
	currency: {
		startCoins: number,
		rollCost: number,
		minCoins: number,
		maxCoins: number,
		integerOnly: boolean,
	},
	rarity: {
		weights: { [Rarity]: number },
		tierRank: { [Rarity]: number },
		luckBonusPerLevel: number,
		pityThreshold: number,
		pityEligible: { Rarity },
		catalogItemWeightDefault: number,
		luckTierExponentStep: number,
		randomUnitEpsilon: number,
	},
	rolling: {
		baseCooldownSeconds: number,
		cooldownReductionPerSpeedLevelSeconds: number,
		minCooldownSeconds: number,
		maxRollsPerAutoLoop: number,
	},
	furnitureBaseValues: { [string]: number },
	placement: {
		studsPerMeter: number,
		gridSizeStuds: number,
		safetyMarginStuds: number,
		maxInventoryItems: number,
		maxPlacementSlotsInitial: number,
		maxPlacementSlots: number,
		maxOccupancyRatio: number,
		maxModelPartsTotalPerApartment: number,
		-- {width, depth, height} in meters
		dimensionMetersByCategory: { [Category]: { number } },
		partBudgetByRarity: { [Rarity]: number },
		apartmentTiers: { ApartmentTier },
	},
	occupancy: {
		minimumFactor: number,
		idealFromRatio: number,
		idealToRatio: number,
		maxRatio: number,
		overcrowdedFactor: number,
	},
	offers: {
		styleBaseMultiplier: number,
		styleAffinityMultiplier: number,
		randomMin: number,
		randomMax: number,
		magnateMultiplier: number,
		customerArrivalIntervalSeconds: number,
		afterDeclineDelaySeconds: number,
		-- NPC walk from the street to the player; the offer clock starts after it.
		buyerWalkInSeconds: number,
		offerExpireSeconds: number,
		maxCounterRatio: number,
		counterAcceptanceSlope: number,
		counterAcceptanceMin: number,
		counterAcceptanceMax: number,
		magnateMeanActivePlaySeconds: number,
	},
	customers: {
		settingsById: { [string]: CustomerSettings },
	},
	upgrades: {
		luck: UpgradeCurve,
		rollSpeed: UpgradeCurve,
		autoRoll: {
			unlockCost: number,
			maxLevel: number,
		},
		placementSlots: {
			maxLevel: number,
			slotsPerLevel: number,
			baseCost: number,
			costMultiplier: number,
		},
	},
	remoteLimits: {
		rollPerSecond: number,
		placePerSecond: number,
		removePerSecond: number,
		listPerSecond: number,
		negotiationPerSecond: number,
		upgradePerSecond: number,
		autoRollTogglePerSecond: number,
		maxStringLength: number,
		maxRequestIdLength: number,
		burstMultiplier: number,
		syncPerSecond: number,
		-- Per-player bounded memory of processed requestIds (replay defense).
		requestIdCacheSize: number,
		-- Client stops waiting for an ack after this; it then SYNCs, never resends.
		clientAckTimeoutSeconds: number,
	},
	visual: {
		colorsByStyle: { [Style]: { string } },
		-- One color language per rarity: labels, particles, lights, reveal UI.
		rarityColors: { [Rarity]: string },
		-- Neon cap per item = rarity cap (+ Gamer style bonus for RGB accents).
		neonMaxPartsByRarity: { [Rarity]: number },
		gamerStyleNeonBonusParts: number,
		rarityEffects: { [Rarity]: RarityEffect },
		legendaryIdleAmplitudeStudsMax: number,
		legendaryIdleHzMax: number,
		-- Gamer RGB: full hue cycles per second, central update rate, HSV tone.
		rgbCycleHz: number,
		rgbUpdateHz: number,
		rgbSaturation: number,
		rgbValue: number,
		metalReflectance: number,
		glassReflectance: number,
		lighting: LightingSettings,
		showroomSpacingStuds: number,
		showroomOriginStuds: { number },
		showroomFloorColor: string,
		showroomPodiumColor: string,
		showroomPodiumHeightStuds: number,
		showroomPodiumMarginStuds: number,
		-- BillboardGui size in studs (width, height) so labels shrink with distance.
		showroomLabelSizeStuds: { number },
		-- Builder QA: measured bounds must be <= nominal * (1 + tolerance) and >= nominal * minFill.
		boundsToleranceRatio: number,
		boundsMinFillRatio: number,
	},
	data: {
		storeName: string,
		profileSchemaVersion: number,
		developerTestStoreName: string,
		retryMaxAttempts: number,
		retryInitialSeconds: number,
		retryMaxSeconds: number,
	},
	-- Apartment shell and plots (F4). Physical sizes in meters scale with
	-- placement.studsPerMeter; the room footprint itself comes from apartmentTiers.
	apartment: {
		wallHeightMeters: number,
		wallThicknessStuds: number,
		-- Doorway kept clear of furniture, measured inward from the front wall.
		entranceWidthMeters: number,
		entranceDepthMeters: number,
		porchDepthStuds: number,
		plotGapStuds: number,
		maxPlots: number,
		floorColor: string,
		wallColor: string,
		trimColor: string,
	},
	debug: {
		showroomEnabled: boolean,
		serverDebugLog: boolean,
		mockDataStoreInStudio: boolean,
		-- Studio-only, pre-F6 ephemeral profiles: enough coins for one full pity
		-- window (50 rolls) during manual QA. Never applies outside Studio.
		studioEphemeralStartCoins: number,
	},
}

local function deepFreeze<T>(value: T): T
	if type(value) == "table" and not table.isfrozen(value :: any) then
		for _, child in value :: any do
			deepFreeze(child)
		end
		table.freeze(value :: any)
	end
	return value
end

local config: GameConfig = {
	schemaVersion = 1,
	currency = {
		startCoins = 250,
		rollCost = 60,
		minCoins = 0,
		maxCoins = 2000000000,
		integerOnly = true,
	},
	rarity = {
		weights = {
			Common = 60,
			Uncommon = 25,
			Rare = 10,
			Epic = 4,
			Legendary = 1,
		},
		tierRank = {
			Common = 0,
			Uncommon = 1,
			Rare = 2,
			Epic = 3,
			Legendary = 4,
		},
		luckBonusPerLevel = 0.1,
		pityThreshold = 50,
		pityEligible = { "Epic", "Legendary" },
		catalogItemWeightDefault = 1,
		luckTierExponentStep = 0.5,
		randomUnitEpsilon = 1e-09,
	},
	rolling = {
		baseCooldownSeconds = 1.5,
		cooldownReductionPerSpeedLevelSeconds = 0.1,
		minCooldownSeconds = 0.5,
		maxRollsPerAutoLoop = 1,
	},
	furnitureBaseValues = {
		modern_sofa = 110,
		modern_bed = 160,
		modern_table = 205,
		modern_lamp = 90,
		modern_decor = 290,
		gamer_sofa = 115,
		gamer_bed = 220,
		gamer_table = 105,
		gamer_lamp = 285,
		gamer_decor = 540,
		rustic_sofa = 145,
		rustic_bed = 120,
		rustic_table = 150,
		rustic_lamp = 85,
		rustic_decor = 225,
		minimalist_sofa = 115,
		minimalist_bed = 160,
		minimalist_table = 105,
		minimalist_lamp = 210,
		minimalist_decor = 295,
		luxury_sofa = 335,
		luxury_bed = 590,
		luxury_table = 315,
		luxury_lamp = 305,
		luxury_decor = 625,
		cozy_sofa = 210,
		cozy_bed = 160,
		cozy_table = 110,
		cozy_lamp = 155,
		cozy_decor = 95,
	},
	placement = {
		studsPerMeter = 5.5,
		gridSizeStuds = 0.5,
		safetyMarginStuds = 0.15,
		maxInventoryItems = 250,
		maxPlacementSlotsInitial = 8,
		maxPlacementSlots = 24,
		maxOccupancyRatio = 0.65,
		maxModelPartsTotalPerApartment = 1600,
		dimensionMetersByCategory = {
			Sofa = { 2.2, 0.9, 0.85 },
			Bed = { 2.0, 1.6, 0.75 },
			Table = { 1.4, 0.8, 0.75 },
			Lamp = { 0.45, 0.45, 1.65 },
			Decor = { 0.65, 0.65, 0.85 },
		},
		partBudgetByRarity = {
			Common = 40,
			Uncommon = 45,
			Rare = 55,
			Epic = 65,
			Legendary = 80,
		},
		apartmentTiers = {
			{ tier = 1, widthStuds = 55, depthStuds = 44, unlockCost = 0 },
			{ tier = 2, widthStuds = 77, depthStuds = 55, unlockCost = 3800 },
			{ tier = 3, widthStuds = 99, depthStuds = 66, unlockCost = 11000 },
		},
	},
	occupancy = {
		minimumFactor = 0.55,
		idealFromRatio = 0.12,
		idealToRatio = 0.35,
		maxRatio = 0.65,
		overcrowdedFactor = 0.6,
	},
	offers = {
		styleBaseMultiplier = 0.6,
		styleAffinityMultiplier = 0.8,
		randomMin = 0.9,
		randomMax = 1.1,
		magnateMultiplier = 3.0,
		customerArrivalIntervalSeconds = 15,
		afterDeclineDelaySeconds = 12,
		buyerWalkInSeconds = 9,
		offerExpireSeconds = 30,
		maxCounterRatio = 1.35,
		counterAcceptanceSlope = 2.0,
		counterAcceptanceMin = 0.1,
		counterAcceptanceMax = 1.0,
		magnateMeanActivePlaySeconds = 1800,
	},
	customers = {
		settingsById = {
			curator = { budgetMin = 850, budgetMax = 3200, patience = 2 },
			streamer = { budgetMin = 800, budgetMax = 3000, patience = 3 },
			artisan = { budgetMin = 850, budgetMax = 3200, patience = 2 },
			architect = { budgetMin = 900, budgetMax = 3500, patience = 2 },
			homebody = { budgetMin = 800, budgetMax = 2900, patience = 3 },
			magnate = { budgetMin = 35000, budgetMax = 70000, patience = 1 },
		},
	},
	upgrades = {
		luck = { maxLevel = 15, baseCost = 650, costMultiplier = 1.55 },
		rollSpeed = { maxLevel = 11, baseCost = 450, costMultiplier = 1.45 },
		autoRoll = { unlockCost = 2600, maxLevel = 1 },
		placementSlots = { maxLevel = 8, slotsPerLevel = 2, baseCost = 720, costMultiplier = 1.6 },
	},
	remoteLimits = {
		rollPerSecond = 2,
		placePerSecond = 8,
		removePerSecond = 6,
		listPerSecond = 1,
		negotiationPerSecond = 2,
		upgradePerSecond = 2,
		autoRollTogglePerSecond = 1,
		maxStringLength = 80,
		maxRequestIdLength = 48,
		burstMultiplier = 1.0,
		syncPerSecond = 1,
		requestIdCacheSize = 64,
		clientAckTimeoutSeconds = 8,
	},
	visual = {
		colorsByStyle = {
			Modern = { "#263746", "#D8D8D1", "#A7B9C1", "#C9A079" },
			Gamer = { "#141729", "#3F488B", "#00C9E8", "#BD6BF7" },
			Rustic = { "#6E4931", "#B0845C", "#DEC8A7", "#697C5E" },
			Minimalist = { "#ECE9E1", "#B9B6AC", "#676D68", "#C6B594" },
			Luxury = { "#1C2630", "#E7DDCA", "#C7A66B", "#596170" },
			Cozy = { "#BA7354", "#F1D5BA", "#F5EEE4", "#829A7D" },
		},
		rarityColors = {
			Common = "#C9CED6",
			Uncommon = "#6BD08A",
			Rare = "#4FA3FF",
			Epic = "#B26BFF",
			Legendary = "#FFB13B",
		},
		neonMaxPartsByRarity = {
			Common = 0,
			Uncommon = 0,
			Rare = 0,
			Epic = 4,
			Legendary = 6,
		},
		gamerStyleNeonBonusParts = 3,
		rarityEffects = {
			Common = { particlesPerSecond = 0, lightRangeStuds = 0, lightBrightness = 0 },
			Uncommon = { particlesPerSecond = 0, lightRangeStuds = 0, lightBrightness = 0 },
			Rare = { particlesPerSecond = 2, lightRangeStuds = 0, lightBrightness = 0 },
			Epic = { particlesPerSecond = 4, lightRangeStuds = 6, lightBrightness = 0.8 },
			Legendary = { particlesPerSecond = 8, lightRangeStuds = 12, lightBrightness = 1.2 },
		},
		legendaryIdleAmplitudeStudsMax = 0.15,
		legendaryIdleHzMax = 0.3,
		rgbCycleHz = 0.25,
		rgbUpdateHz = 15,
		rgbSaturation = 0.85,
		rgbValue = 1,
		metalReflectance = 0.15,
		glassReflectance = 0.25,
		lighting = {
			brightness = 2.2,
			clockTime = 14.5,
			environmentDiffuseScale = 1,
			environmentSpecularScale = 1,
			ambient = "#5A5F6E",
			outdoorAmbient = "#8A8FA0",
			bloomIntensity = 0.9,
			bloomSize = 28,
			bloomThreshold = 1.4,
			colorCorrectionContrast = 0.1,
			colorCorrectionSaturation = 0.15,
			colorCorrectionBrightness = 0.02,
			atmosphereDensity = 0.25,
			atmosphereHaze = 1,
		},
		showroomSpacingStuds = 24,
		showroomOriginStuds = { 0, 0, -30 },
		showroomFloorColor = "#2E333B",
		showroomPodiumColor = "#1B1F26",
		showroomPodiumHeightStuds = 0.35,
		showroomPodiumMarginStuds = 0.8,
		showroomLabelSizeStuds = { 10, 3.2 },
		boundsToleranceRatio = 0.1,
		boundsMinFillRatio = 0.6,
	},
	data = {
		storeName = "FlipMyApartment_Player_v1",
		profileSchemaVersion = 1,
		developerTestStoreName = "FlipMyApartment_Dev_v1",
		retryMaxAttempts = 5,
		retryInitialSeconds = 1,
		retryMaxSeconds = 16,
	},
	apartment = {
		wallHeightMeters = 2.7,
		wallThicknessStuds = 1,
		entranceWidthMeters = 1.6,
		entranceDepthMeters = 1.0,
		porchDepthStuds = 14,
		plotGapStuds = 40,
		maxPlots = 12,
		floorColor = "#C8B49A",
		wallColor = "#EDE7DD",
		trimColor = "#2E333B",
	},
	debug = {
		showroomEnabled = false,
		serverDebugLog = false,
		mockDataStoreInStudio = true,
		studioEphemeralStartCoins = 3100,
	},
}

return deepFreeze(config)
