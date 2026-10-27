--!strict
-- Server composition root (docs/15 §1): validates config + catalogs (fails
-- startup loudly when invalid), applies the scene lighting, then constructs
-- the services with explicit dependencies and opens the remote gateway.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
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
local CustomerService = require(Services:WaitForChild("CustomerService"))
local UpgradeService = require(Services:WaitForChild("UpgradeService"))
local ApartmentWorld = require(script.Parent:WaitForChild("World"):WaitForChild("ApartmentWorld"))
local BuyerNpcs = require(script.Parent:WaitForChild("World"):WaitForChild("BuyerNpcs"))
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

-- Profiles: pinned ProfileStore (ADR-0003). Studio always uses the Mock store,
-- so test sessions never touch live player data and are labelled ephemeral.
local ProfileStore = require(script.Parent.Parent:WaitForChild("Packages"):WaitForChild("ProfileStore"))
local ProfileRepository = require(script.Parent:WaitForChild("Persistence"):WaitForChild("ProfileRepository"))
local playerStore = ProfileStore.New(GameConfig.data.storeName)
local repository = if isStudio
	then ProfileRepository.profileStore(playerStore.Mock, false)
	else ProfileRepository.profileStore(playerStore, true)

local data = DataService.new({
	rng = rng,
	repository = repository,
	onSessionLost = function(userId: number)
		local player = Players:GetPlayerByUserId(userId)
		if player then
			player:Kick("Your profile was opened on another server. Please rejoin.")
		end
	end,
	-- Studio Mock profiles start with one full pity window for QA.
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
-- Push target for server-initiated changes (buyer arrives, offer expires).
local pushSnapshot: (userId: number) -> () = function(_userId: number) end
local customers = CustomerService.new({
	data = data,
	rng = rng,
	clock = os.clock,
	newId = function()
		return HttpService:GenerateGUID(false)
	end,
	onChanged = function(userId: number)
		pushSnapshot(userId)
	end,
})
local upgrades = UpgradeService.new({ data = data, roll = roll, clock = os.clock })
local router = CommandRouter.new({
	data = data,
	roll = roll,
	apartment = apartment,
	customers = customers,
	upgrades = upgrades,
	clock = os.clock,
	log = log,
})
local world = ApartmentWorld.new()
local serverMessage = RemoteGateway.start({
	data = data,
	apartment = apartment,
	customers = customers,
	world = world,
	router = router,
	log = log,
})

print("[Boot] Gameplay services ready (F6: roll, placement, buyers, sales and upgrades; profiles via ProfileStore)")

pushSnapshot = function(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	local push = router.snapshotFor(userId)
	if player and push then
		serverMessage:FireClient(player, push)
	end
end

-- Auto-roll: server-driven rolls for opted-in players (stops itself when
-- broke or full). Each attempt pushes a snapshot so the HUD stays exact.
local AUTO_ROLL_TICK_SECONDS = 0.1
task.spawn(function()
	while true do
		task.wait(AUTO_ROLL_TICK_SECONDS)
		for _, player in Players:GetPlayers() do
			local session = data.get(player.UserId)
			if session and upgrades.autoRollTick(session) then
				pushSnapshot(player.UserId)
			end
		end
	end
end)

-- Buyer avatars mirror offers; friends are fetched once per join.
local npcs = BuyerNpcs.new({
	spawnCFrame = world.spawnCFrame,
	offerView = customers.offerView,
	log = log,
})
Players.PlayerAdded:Connect(npcs.loadFriends)
for _, player in Players:GetPlayers() do
	npcs.loadFriends(player)
end
Players.PlayerRemoving:Connect(function(player: Player)
	npcs.forget(player.UserId)
end)

-- Buyer clock: one coarse server tick for all sessions (no per-player loops).
local TICK_SECONDS = 0.5
task.spawn(function()
	local last = os.clock()
	while true do
		task.wait(TICK_SECONDS)
		local now = os.clock()
		customers.tick(now - last)
		for _, player in Players:GetPlayers() do
			local session = data.get(player.UserId)
			if session and session.state == "READY" and session.plotIndex > 0 then
				npcs.sync(session)
			end
		end
		last = now
	end
end)
