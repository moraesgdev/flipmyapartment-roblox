--!strict
-- Roblox binding for the command pipeline: creates the remotes, routes
-- OnServerEvent through CommandRouter and manages join/leave. All decisions
-- live in CommandRouter and the services; this file only moves messages.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetworkProtocol = require(Shared:WaitForChild("NetworkProtocol"))

local DataService = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("DataService"))
local CommandRouter = require(script.Parent:WaitForChild("CommandRouter"))

export type RemoteGatewayDeps = {
	data: DataService.DataService,
	router: CommandRouter.CommandRouter,
	log: (message: string) -> (),
}

local RemoteGateway = {}

function RemoteGateway.start(deps: RemoteGatewayDeps)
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
		if player.Parent == Players then
			serverMessage:FireClient(player, reply)
		end
	end)

	local function onPlayerAdded(player: Player)
		local session, code = deps.data.load(player.UserId)
		if session == nil then
			deps.log(`[Gateway] profile load failed ({code}); gameplay blocked for this player`)
			return
		end
		local push = deps.router.snapshotFor(player.UserId)
		if push then
			serverMessage:FireClient(player, push)
		end
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		deps.router.forget(player.UserId)
		deps.data.release(player.UserId)
	end)

	-- Remotes become visible only once handlers are attached.
	folder.Parent = ReplicatedStorage
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return table.freeze(RemoteGateway)
