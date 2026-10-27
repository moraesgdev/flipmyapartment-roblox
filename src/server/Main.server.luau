--!strict
-- Server composition root (docs/15 §1): validates config + catalogs (fails
-- startup loudly when invalid), applies the scene lighting, then constructs
-- the services with explicit dependencies and opens the remote gateway.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local FurnitureCatalog = require(Shared:WaitForChild("FurnitureCatalog"))
local CustomerProfiles = require(Shared:WaitForChild("CustomerProfiles"))
local DataValidator = require(Shared:WaitForChild("DataValidator"))
local RarityMath = require(Shared:WaitForChild("Domain"):WaitForChild("RarityMath"))

local errors = DataValidator.validateAll(GameConfig, FurnitureCatalog.list, CustomerProfiles.list)
if #errors > 0 then
	error(`[Boot] Data validation failed ({#errors}):\n  ` .. table.concat(errors, "\n  "))
end

print(
	`[Boot] Data valid: config v{GameConfig.schemaVersion}, {#FurnitureCatalog.list} furniture, {#CustomerProfiles.list} customers`
)

-- Scene look (bloom, color correction, atmosphere) comes from GameConfig.
local LightingSetup = require(Shared:WaitForChild("Visual"):WaitForChild("LightingSetup"))
LightingSetup.apply(game:GetService("Lighting"))

local Services = script.Parent:WaitForChild("Services")
local Network = script.Parent:WaitForChild("Network")
local DataService = require(Services:WaitForChild("DataService"))
local RollService = require(Services:WaitForChild("RollService"))
local ApartmentService = require(Services:WaitForChild("ApartmentService"))
local ApartmentWorld = require(script.Parent:WaitForChild("World"):WaitForChild("ApartmentWorld"))
local CommandRouter = require(Network:WaitForChild("CommandRouter"))
local RemoteGateway = require(Network:WaitForChild("RemoteGateway"))

local isStudio = RunService:IsStudio()

-- Diagnostics never include user ids or profile contents (docs/01 §8).
local function log(message: string)
	if isStudio or GameConfig.debug.serverDebugLog then
		print(message)
	end
end

-- Server-only randomness; seeded from engine entropy, never from a client.
local random = Random.new()
local rng: RarityMath.Rng = {
	nextNumber = function()
		return random:NextNumber()
	end,
	nextInteger = function(min: number, max: number)
		return random:NextInteger(min, max)
	end,
}

local data = DataService.new({
	rng = rng,
	-- Pre-F6 ephemeral profiles only: Studio QA starts with one full pity window.
	startCoins = if isStudio then GameConfig.debug.studioEphemeralStartCoins else GameConfig.currency.startCoins,
	log = log,
})
local roll = RollService.new({
	data = data,
	rng = rng,
	clock = os.clock,
	newUid = function()
		return HttpService:GenerateGUID(false)
	end,
})
local apartment = ApartmentService.new({ data = data })
local router = CommandRouter.new({ data = data, roll = roll, apartment = apartment, clock = os.clock, log = log })
RemoteGateway.start({
	data = data,
	apartment = apartment,
	world = ApartmentWorld.new(),
	router = router,
	log = log,
})

print("[Boot] Gameplay services ready (F4: roll, inventory, apartment placement; EPHEMERAL profiles)")
