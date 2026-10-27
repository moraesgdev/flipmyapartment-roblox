--!strict
-- Roblox binding for the command pipeline: creates the remotes, routes
-- OnServerEvent through CommandRouter and manages join/leave (session, plot,
-- apartment world, spawn). All decisions live in CommandRouter and the
-- services; this file only moves messages and lifecycle events.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetworkProtocol = require(Shared:WaitForChild("NetworkProtocol"))

local Services = script.Parent.Parent:WaitForChild("Services")
local ApartmentService = require(Services:WaitForChild("ApartmentService"))
local CustomerService = require(Services:WaitForChild("CustomerService"))
local DataService = require(Services:WaitForChild("DataService"))
local ApartmentWorld = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("ApartmentWorld"))
local CommandRouter = require(script.Parent:WaitForChild("CommandRouter"))

export type RemoteGatewayDeps = {
	data: DataService.DataService,
	apartment: ApartmentService.ApartmentService,
	customers: CustomerService.CustomerService,
	world: ApartmentWorld.ApartmentWorld,
	router: CommandRouter.CommandRouter,
	log: (message: string) -> (),
}

-- Commands whose success changes the visible apartment.
local WORLD_COMMANDS: { [string]: boolean } =
	{ PLACE = true, REMOVE = true, ACCEPT = true, COUNTER = true, BUY_APARTMENT_TIER = true }

local RemoteGateway = {}

function RemoteGateway.start(deps: RemoteGatewayDeps): RemoteEvent
	local folder = Instance.new("Folder")
	folder.Name = NetworkProtocol.REMOTE_FOLDER_NAME

	local commandRemote = Instance.new("RemoteEvent")
	commandRemote.Name = NetworkProtocol.COMMAND_REMOTE_NAME
	commandRemote.Parent = folder

	local serverMessage = Instance.new("RemoteEvent")
	serverMessage.Name = NetworkProtocol.SERVER_MESSAGE_REMOTE_NAME
	serverMessage.Parent = folder

	commandRemote.OnServerEvent:Connect(function(player: Player, packet: unknown)
		local reply = deps.router.handle(player.UserId, packet)
		if reply.ok and WORLD_COMMANDS[reply.command] then
			local session = deps.data.get(player.UserId)
			if session then
				deps.world.sync(session)
			end
		end
		if player.Parent == Players then
			serverMessage:FireClient(player, reply)
		end
	end)

	local function moveToApartment(player: Player, character: Model)
		-- The Studio showroom review place keeps players at the showroom.
		if Workspace:GetAttribute("ShowroomPreview") == true then
			return
		end
		local session = deps.data.get(player.UserId)
		if session and session.plotIndex > 0 then
			character:PivotTo(deps.world.spawnCFrame(session))
		end
	end

	local function onPlayerAdded(player: Player)
		local session, code = deps.data.load(player.UserId)
		if session == nil then
			deps.log(`[Gateway] profile load failed ({code}); gameplay blocked for this player`)
			return
		end
		deps.customers.track(session)
		if deps.apartment.assignPlot(session) then
			deps.world.sync(session)
		else
			deps.log("[Gateway] no free apartment plot; placement unavailable for this player")
		end
		player.CharacterAdded:Connect(function(character: Model)
			-- Defer so the default spawn finishes before we move the character.
			task.defer(moveToApartment, player, character)
		end)
		if player.Character then
			moveToApartment(player, player.Character)
		end
		local push = deps.router.snapshotFor(player.UserId)
		if push then
			serverMessage:FireClient(player, push)
		end
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		deps.router.forget(player.UserId)
		local session = deps.data.get(player.UserId)
		if session then
			deps.customers.untrack(session)
			deps.world.clear(session)
			deps.apartment.releasePlot(session)
		end
		deps.data.release(player.UserId)
	end)

	-- Remotes become visible only once handlers are attached.
	folder.Parent = ReplicatedStorage
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	return serverMessage
end

return table.freeze(RemoteGateway)
