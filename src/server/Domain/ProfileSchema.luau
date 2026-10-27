--!strict
-- Player profile schema v1 (docs/05 §2-3, docs/11 §5): defaults, deep copy and
-- invariant validation. Pure: no DataStore, no Instances, injected RNG.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FurnitureCatalog = require(Shared:WaitForChild("FurnitureCatalog"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local OccupancyGrid = require(Shared:WaitForChild("Domain"):WaitForChild("OccupancyGrid"))
local RarityMath = require(Shared:WaitForChild("Domain"):WaitForChild("RarityMath"))
local Types = require(Shared:WaitForChild("Types"))

type PlayerProfileData = Types.PlayerProfileData

local ProfileSchema = {}

local function isInteger(value: unknown): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and math.abs(value) ~= math.huge
end

local function isIntegerInRange(value: unknown, min: number, max: number): boolean
	return isInteger(value) and (value :: number) >= min and (value :: number) <= max
end

-- Exponential interarrival for the Magnate (docs/02 §6), U clamped to (0, 1).
function ProfileSchema.drawMagnateSeconds(rng: RarityMath.Rng): number
	local epsilon = GameConfig.rarity.randomUnitEpsilon
	local unit = math.clamp(rng.nextNumber(), epsilon, 1 - epsilon)
	return -GameConfig.offers.magnateMeanActivePlaySeconds * math.log(unit)
end

function ProfileSchema.new(rng: RarityMath.Rng, startCoins: number): PlayerProfileData
	return {
		schemaVersion = GameConfig.data.profileSchemaVersion,
		coins = startCoins,
		inventory = {},
		placed = {},
		pityNonEpicStreak = 0,
		upgrades = { luck = 0, rollSpeed = 0, autoRoll = 0, placementSlots = 0 },
		apartmentTier = 1,
		magnate = {
			remainingActiveSeconds = ProfileSchema.drawMagnateSeconds(rng),
			pendingVisit = false,
		},
		revision = 0,
	}
end

function ProfileSchema.copy(data: PlayerProfileData): PlayerProfileData
	local inventory = table.create(#data.inventory)
	for index, item in data.inventory do
		inventory[index] = { uid = item.uid, catalogId = item.catalogId }
	end
	local placed = table.create(#data.placed)
	for index, item in data.placed do
		placed[index] = {
			uid = item.uid,
			catalogId = item.catalogId,
			cellX = item.cellX,
			cellZ = item.cellZ,
			quarterTurns = item.quarterTurns,
		}
	end
	return {
		schemaVersion = data.schemaVersion,
		coins = data.coins,
		inventory = inventory,
		placed = placed,
		pityNonEpicStreak = data.pityNonEpicStreak,
		upgrades = {
			luck = data.upgrades.luck,
			rollSpeed = data.upgrades.rollSpeed,
			autoRoll = data.upgrades.autoRoll,
			placementSlots = data.upgrades.placementSlots,
		},
		apartmentTier = data.apartmentTier,
		magnate = {
			remainingActiveSeconds = data.magnate.remainingActiveSeconds,
			pendingVisit = data.magnate.pendingVisit,
		},
		revision = data.revision,
	}
end

-- Version-ordered upgrade steps: MIGRATIONS[n] turns a vN table into v(n+1).
-- Empty while only v1 exists; a new schema version adds one step here and a
-- golden test with a saved vN fixture (docs/05 §4).
local MIGRATIONS: { [number]: (raw: { [string]: any }) -> { [string]: any } } = {}

-- Turns a saved table into a current-version profile, or returns an error.
-- Never repairs silently: a table that fails validation is refused.
function ProfileSchema.migrate(raw: { [string]: any }): (PlayerProfileData?, string?)
	local version = raw.schemaVersion
	if type(version) ~= "number" or version < 1 or version % 1 ~= 0 then
		return nil, "missing or invalid schemaVersion"
	end
	local target = GameConfig.data.profileSchemaVersion
	if version > target then
		-- Written by a newer server build; never downgrade (data loss).
		return nil, `profile schemaVersion {version} is newer than {target}`
	end
	local current = raw
	while current.schemaVersion < target do
		local step = MIGRATIONS[current.schemaVersion]
		if step == nil then
			return nil, `no migration from schemaVersion {current.schemaVersion}`
		end
		current = step(current)
	end
	local ok, copied = pcall(ProfileSchema.copy, current :: any)
	if not ok then
		return nil, "profile shape is malformed"
	end
	local errors = ProfileSchema.validate(copied)
	if #errors > 0 then
		return nil, table.concat(errors, "; ")
	end
	return copied, nil
end

-- Returns every violated invariant (empty = valid). Never repairs silently.
function ProfileSchema.validate(data: PlayerProfileData): { string }
	local errors: { string } = {}
	local function check(condition: boolean, message: string)
		if not condition then
			table.insert(errors, message)
		end
	end

	check(data.schemaVersion == GameConfig.data.profileSchemaVersion, "unsupported schemaVersion")
	check(
		isIntegerInRange(data.coins, GameConfig.currency.minCoins, GameConfig.currency.maxCoins),
		"coins out of range"
	)
	check(
		isIntegerInRange(data.pityNonEpicStreak, 0, GameConfig.rarity.pityThreshold - 1),
		"pityNonEpicStreak out of range"
	)
	check(isInteger(data.revision) and data.revision >= 0, "revision must be a non-negative integer")

	local seenUids: { [string]: boolean } = {}
	local function checkItem(uid: unknown, catalogId: unknown, where: string)
		if type(uid) ~= "string" or #uid == 0 then
			table.insert(errors, `{where}: uid must be a non-empty string`)
			return
		end
		check(not seenUids[uid], `{where}: duplicate uid {uid}`)
		seenUids[uid] = true
		check(type(catalogId) == "string" and FurnitureCatalog.get(catalogId) ~= nil, `{where}: unknown catalogId`)
	end

	check(#data.inventory <= GameConfig.placement.maxInventoryItems, "inventory exceeds maxInventoryItems")
	for _, item in data.inventory do
		checkItem(item.uid, item.catalogId, "inventory")
	end
	check(#data.placed <= GameConfig.placement.maxPlacementSlots, "placed exceeds maxPlacementSlots")
	for _, item in data.placed do
		checkItem(item.uid, item.catalogId, "placed")
		check(isInteger(item.cellX) and isInteger(item.cellZ), "placed: cells must be integers")
		check(isIntegerInRange(item.quarterTurns, 0, 3), "placed: quarterTurns must be 0..3")
	end
	-- Geometry: every placed item fits the room, avoids the doorway and never
	-- overlaps another (a corrupted or forged save is rejected, not repaired).
	local room = OccupancyGrid.room(data.apartmentTier)
	if room then
		local occupancy: OccupancyGrid.Occupancy = {}
		for _, item in data.placed do
			if type(item.catalogId) == "string" and FurnitureCatalog.get(item.catalogId) then
				local code =
					OccupancyGrid.check(room, occupancy, item.catalogId, item.cellX, item.cellZ, item.quarterTurns)
				check(code == "OK", `placed: {item.uid} has an illegal position ({code})`)
				if code == "OK" then
					local more = OccupancyGrid.occupancy({ item })
					for key, uid in more do
						occupancy[key] = uid
					end
				end
			end
		end
	end

	local upgrades = GameConfig.upgrades
	check(isIntegerInRange(data.upgrades.luck, 0, upgrades.luck.maxLevel), "upgrades.luck out of range")
	check(isIntegerInRange(data.upgrades.rollSpeed, 0, upgrades.rollSpeed.maxLevel), "upgrades.rollSpeed out of range")
	check(isIntegerInRange(data.upgrades.autoRoll, 0, upgrades.autoRoll.maxLevel), "upgrades.autoRoll out of range")
	check(
		isIntegerInRange(data.upgrades.placementSlots, 0, upgrades.placementSlots.maxLevel),
		"upgrades.placementSlots out of range"
	)
	check(
		isIntegerInRange(data.apartmentTier, 1, #GameConfig.placement.apartmentTiers),
		"apartmentTier is not a configured tier"
	)
	local remaining = data.magnate.remainingActiveSeconds
	check(
		type(remaining) == "number" and remaining == remaining and remaining >= 0 and remaining ~= math.huge,
		"magnate.remainingActiveSeconds must be finite and >= 0"
	)
	check(type(data.magnate.pendingVisit) == "boolean", "magnate.pendingVisit must be boolean")
	return errors
end

return table.freeze(ProfileSchema)
