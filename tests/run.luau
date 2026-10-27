--!strict
-- Deterministic source-level test runner (Lune). Not Roblox runtime evidence.
-- Usage: lune run tests/run.luau

local process = require("@lune/process")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local GameConfig = require("../src/shared/GameConfig")
local FurnitureCatalog = require("../src/shared/FurnitureCatalog")
local CustomerProfiles = require("../src/shared/CustomerProfiles")
local DataValidator = require("../src/shared/DataValidator")
local NetworkProtocol = require("../src/shared/NetworkProtocol")

local passed, failed = 0, 0

local function test(name: string, body: () -> ())
	local ok, err = pcall(body)
	if ok then
		passed += 1
		print(`PASS | {name}`)
	else
		failed += 1
		print(`FAIL | {name}\n       {err}`)
	end
end

local function expect(condition: boolean, message: string)
	if not condition then
		error(message, 2)
	end
end

local function deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value :: any do
		copy[key] = deepCopy(child)
	end
	return copy :: any
end

local function deepEqual(a: any, b: any, path: string): string?
	if type(a) ~= type(b) then
		return `{path}: type {type(a)} ~= {type(b)}`
	end
	if type(a) ~= "table" then
		return if a == b then nil else `{path}: {tostring(a)} ~= {tostring(b)}`
	end
	for key, value in a do
		local diff = deepEqual(value, b[key], `{path}.{key}`)
		if diff then
			return diff
		end
	end
	for key in b do
		if a[key] == nil then
			return `{path}.{key}: missing on left`
		end
	end
	return nil
end

local function expectError(errors: { string }, fragment: string)
	for _, message in errors do
		if string.find(message, fragment, 1, true) then
			return
		end
	end
	error(`expected an error containing "{fragment}", got: {table.concat(errors, " | ")}`, 2)
end

local function readJson(path: string): any
	return serde.decode("json", fs.readFile(path))
end

local configSeed = readJson("data/game-config.seed.json")
local catalogSeed = readJson("data/furniture-catalog.seed.json")
local customerSeed = readJson("data/customer-profiles.seed.json")

-- Seed parity --------------------------------------------------------------

test("GameConfig.luau matches data/game-config.seed.json exactly", function()
	local diff = deepEqual(deepCopy(GameConfig), configSeed, "config")
	expect(diff == nil, diff or "")
end)

test("FurnitureCatalog authored fields match the catalog seed in order", function()
	expect(#FurnitureCatalog.list == #catalogSeed, "row count differs")
	for index, row in catalogSeed do
		local item = FurnitureCatalog.list[index]
		for _, key in { "id", "name", "style", "category", "rarity", "builderId", "visualBrief" } do
			expect((item :: any)[key] == row[key], `row {index} field {key} differs`)
		end
	end
end)

test("CustomerProfiles authored fields match the customer seed in order", function()
	expect(#CustomerProfiles.list == #customerSeed, "row count differs")
	for index, row in customerSeed do
		local profile = CustomerProfiles.list[index]
		for _, key in { "id", "name", "preferredStyle", "rare", "dialogue" } do
			expect((profile :: any)[key] == row[key], `row {index} field {key} differs`)
		end
	end
end)

-- Shipped data is valid ------------------------------------------------------

test("validateAll reports no errors for shipped data", function()
	local errors = DataValidator.validateAll(GameConfig, FurnitureCatalog.list, CustomerProfiles.list)
	expect(#errors == 0, table.concat(errors, " | "))
end)

test("catalog: 30 unique ids and 30 unique style/category pairs", function()
	local ids, pairs_ = {}, {}
	for _, item in FurnitureCatalog.list do
		ids[item.id] = true
		pairs_[`{item.style}/{item.category}`] = true
	end
	local idCount, pairCount = 0, 0
	for _ in ids do
		idCount += 1
	end
	for _ in pairs_ do
		pairCount += 1
	end
	expect(idCount == 30 and pairCount == 30, `ids={idCount} pairs={pairCount}`)
end)

test("catalog: every rarity has at least one item", function()
	for _, rarity in DataValidator.RARITIES do
		expect(#FurnitureCatalog.idsWithRarity(rarity :: any) > 0, `{rarity} empty`)
	end
end)

test("catalog: baseValue resolved from GameConfig for every item", function()
	for _, item in FurnitureCatalog.list do
		expect(item.baseValue == GameConfig.furnitureBaseValues[item.id], item.id)
	end
end)

test("customers: six unique, all styles, only the Magnate is rare", function()
	local styles = {}
	for _, profile in CustomerProfiles.list do
		styles[profile.preferredStyle] = true
		expect(profile.rare == (profile.id == "magnate"), profile.id)
	end
	for _, style in DataValidator.STYLES do
		expect(styles[style] == true, style)
	end
	expect(#CustomerProfiles.list == 6, "count")
end)

test("rarity: baseline weights are 60/25/10/4/1 and sum to 100", function()
	local w = GameConfig.rarity.weights
	expect(w.Common == 60 and w.Uncommon == 25 and w.Rare == 10 and w.Epic == 4 and w.Legendary == 1, "weights")
end)

test("rarity: luck reference curve normalizes and improves Epic+ monotonically", function()
	-- Reference equation from tools/validate_spec.py; the runtime RarityMath lands in F3.
	local function probabilities(level: number): { [string]: number }
		local factor = 1 + GameConfig.rarity.luckBonusPerLevel * level
		local weights, total = {}, 0
		for _, rarity in DataValidator.RARITIES do
			local key = rarity :: any
			local weight = GameConfig.rarity.weights[key]
				* factor ^ (GameConfig.rarity.tierRank[key] * GameConfig.rarity.luckTierExponentStep)
			weights[rarity] = weight
			total += weight
		end
		for rarity, weight in weights do
			weights[rarity] = weight / total
		end
		return weights
	end
	local previous = -1
	for _, level in { 0, 5, GameConfig.upgrades.luck.maxLevel } do
		local p = probabilities(level)
		local sum = 0
		for _, value in p do
			sum += value
		end
		expect(math.abs(sum - 1) < 1e-12, `level {level} sums to {sum}`)
		local epicPlus = p.Epic + p.Legendary
		expect(epicPlus > previous, `level {level} not monotonic`)
		previous = epicPlus
	end
	expect(math.abs(probabilities(0).Common - 0.6) < 1e-12, "level 0 must equal base weights")
end)

test("config tables are frozen at runtime", function()
	local ok = pcall(function()
		(GameConfig.currency :: any).rollCost = 0
	end)
	expect(not ok, "GameConfig.currency was mutable")
	local okCatalog = pcall(function()
		(FurnitureCatalog.list[1] :: any).baseValue = 999999
	end)
	expect(not okCatalog, "catalog row was mutable")
end)

test("protocol: eleven commands (ten + SYNC), seventeen stable result codes", function()
	expect(#NetworkProtocol.COMMANDS == 11, "commands")
	expect(#NetworkProtocol.RESULT_CODES == 17, "result codes")
	expect(NetworkProtocol.isCommand("ROLL") and not NetworkProtocol.isCommand("GIVE_COINS"), "isCommand")
	for _, command in NetworkProtocol.COMMANDS do
		expect(NetworkProtocol.PAYLOAD_KEYS[command] ~= nil, `payload keys for {command}`)
		expect(GameConfig.remoteLimits[NetworkProtocol.RATE_LIMIT_KEYS[command]] ~= nil, `rate limit for {command}`)
	end
end)

-- Negative cases: tampered data must be rejected ------------------------------

test("rejects weights not summing to 100", function()
	local config = deepCopy(GameConfig) :: any
	config.rarity.weights.Common = 61
	expectError(DataValidator.validateConfig(config), "must sum to 100")
end)

test("rejects NaN / infinite numbers", function()
	local config = deepCopy(GameConfig) :: any
	config.rarity.weights.Epic = 0 / 0
	config.placement.studsPerMeter = math.huge
	local errors = DataValidator.validateConfig(config)
	expectError(errors, "rarity.weights.Epic must be positive")
	expectError(errors, "studsPerMeter must be positive")
end)

test("rejects fractional base value", function()
	local config = deepCopy(GameConfig) :: any
	config.furnitureBaseValues.modern_sofa = 110.5
	expectError(DataValidator.validateConfig(config), "furnitureBaseValues.modern_sofa")
end)

test("rejects committed showroom debug flag", function()
	local config = deepCopy(GameConfig) :: any
	config.debug.showroomEnabled = true
	expectError(DataValidator.validateConfig(config), "showroomEnabled")
end)

test("rejects tier misaligned to the grid", function()
	local config = deepCopy(GameConfig) :: any
	config.placement.apartmentTiers[2].widthStuds = 42.25
	expectError(DataValidator.validateConfig(config), "apartmentTiers[2].widthStuds")
end)

test("rejects unordered occupancy breakpoints", function()
	local config = deepCopy(GameConfig) :: any
	config.occupancy.idealToRatio = 0.1
	expectError(DataValidator.validateConfig(config), "strictly increasing")
end)

test("rejects duplicate catalog id and missing pair", function()
	local catalog = deepCopy(FurnitureCatalog.list) :: any
	catalog[2] = deepCopy(catalog[1])
	local errors = DataValidator.validateCatalog(GameConfig, catalog)
	expectError(errors, `duplicate furniture id "modern_sofa"`)
	expectError(errors, "missing style/category pair Modern/Bed")
end)

test("rejects catalog with 29 items and an orphan price key", function()
	local catalog = deepCopy(FurnitureCatalog.list) :: any
	table.remove(catalog)
	local errors = DataValidator.validateCatalog(GameConfig, catalog)
	expectError(errors, "exactly 30 items")
	expectError(errors, `orphan key "cozy_decor"`)
end)

test("rejects a rarity with no catalog item", function()
	local catalog = deepCopy(FurnitureCatalog.list) :: any
	for _, item in catalog do
		if item.rarity == "Legendary" then
			item.rarity = "Epic"
		end
	end
	expectError(DataValidator.validateCatalog(GameConfig, catalog), "rarity Legendary has no catalog item")
end)

test("rejects catalog baseValue not matching GameConfig", function()
	local catalog = deepCopy(FurnitureCatalog.list) :: any
	catalog[1].baseValue = 9999
	expectError(DataValidator.validateCatalog(GameConfig, catalog), "must resolve from GameConfig")
end)

test("rejects second rare customer and duplicated style", function()
	local customers = deepCopy(CustomerProfiles.list) :: any
	customers[1].rare = true
	customers[2].preferredStyle = "Modern"
	local errors = DataValidator.validateCustomers(GameConfig, customers)
	expectError(errors, "exactly one rare customer")
	expectError(errors, "duplicate preferred style Modern")
	expectError(errors, "no customer prefers Gamer")
end)

test("rejects inverted customer budget", function()
	local config = deepCopy(GameConfig) :: any
	config.customers.settingsById.curator.budgetMin = 5000
	expectError(DataValidator.validateConfig(config), "customers.settingsById.curator budget")
end)

-- F2 visual factory ---------------------------------------------------------

require("./visual")(test, expect)

-- F3 roll, inventory and command pipeline -------------------------------------

require("./roll")(test, expect)

-- Blender meshes (ADR-0008) ---------------------------------------------------

require("./meshes")(test, expect)

-- F4 apartment placement ------------------------------------------------------

require("./placement")(test, expect)

-- F5 buyers, offers and sale ---------------------------------------------------

require("./sales")(test, expect)

-- F6 upgrades ------------------------------------------------------------------

require("./upgrades")(test, expect)

-- F6 persistence --------------------------------------------------------------

require("./persistence")(test, expect)

-- Rojo mapping ---------------------------------------------------------------

test("default.project.json maps shared/server/client to the documented services", function()
	local project = readJson("default.project.json")
	local tree = project.tree
	expect(tree["$className"] == "DataModel", "root")
	expect(tree.ReplicatedStorage.Shared["$path"] == "src/shared", "shared")
	expect(tree.ServerScriptService.GameServer["$path"] == "src/server", "server")
	expect(tree.StarterPlayer.StarterPlayerScripts.GameClient["$path"] == "src/client", "client")
end)

test("only showroom.project.json enables the Studio showroom preview", function()
	local main = readJson("default.project.json")
	local mainAttributes = main.tree.Workspace and main.tree.Workspace["$attributes"]
	expect(mainAttributes == nil or mainAttributes.ShowroomPreview == nil, "default project must not enable showroom")
	local showroom = readJson("showroom.project.json")
	expect(showroom.tree.Workspace["$attributes"].ShowroomPreview == true, "showroom project must enable showroom")
end)

print(`\n{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
