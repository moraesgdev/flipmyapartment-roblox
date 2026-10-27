--!strict
-- Client transport: sends commands with a fresh requestId and the last known
-- state revision, routes server messages into ClientState and reports acks.
-- One in-flight request per command. A timeout never resends the command; it
-- requests a SYNC instead (docs/03 §5: an RPC timeout is not a failure).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local NetworkProtocol = require(Shared:WaitForChild("NetworkProtocol"))
local Types = require(Shared:WaitForChild("Types"))

local ClientState = require(script.Parent:WaitForChild("ClientState"))

type CommandName = Types.CommandName
type ServerAck = Types.ServerAck

export type ClientNet = {
	-- Returns false when the same command is still awaiting its ack.
	send: (command: CommandName, payload: { [string]: unknown }?) -> boolean,
	isPending: (command: CommandName) -> boolean,
	onAck: (listener: (ack: ServerAck) -> ()) -> (),
	onTimeout: (listener: (command: CommandName) -> ()) -> (),
}

local ClientNet = {}

function ClientNet.new(state: ClientState.ClientState): ClientNet
	local remotes = ReplicatedStorage:WaitForChild(NetworkProtocol.REMOTE_FOLDER_NAME)
	local commandRemote = remotes:WaitForChild(NetworkProtocol.COMMAND_REMOTE_NAME) :: RemoteEvent
	local serverMessage = remotes:WaitForChild(NetworkProtocol.SERVER_MESSAGE_REMOTE_NAME) :: RemoteEvent

	local pendingByCommand: { [string]: string } = {}
	local ackListeners: { (ack: ServerAck) -> () } = {}
	local timeoutListeners: { (command: CommandName) -> () } = {}
	local net = {} :: ClientNet

	function net.isPending(command)
		return pendingByCommand[command] ~= nil
	end

	function net.send(command, payload)
		if pendingByCommand[command] ~= nil then
			return false
		end
		local requestId = HttpService:GenerateGUID(false)
		pendingByCommand[command] = requestId
		commandRemote:FireServer({
			requestId = requestId,
			command = command,
			stateRevision = state.revision(),
			payload = payload or {},
		})
		task.delay(GameConfig.remoteLimits.clientAckTimeoutSeconds, function()
			if pendingByCommand[command] == requestId then
				pendingByCommand[command] = nil
				for _, listener in timeoutListeners do
					task.spawn(listener, command)
				end
				if command ~= "SYNC" then
					net.send("SYNC")
				end
			end
		end)
		return true
	end

	function net.onAck(listener)
		table.insert(ackListeners, listener)
	end

	function net.onTimeout(listener)
		table.insert(timeoutListeners, listener)
	end

	serverMessage.OnClientEvent:Connect(function(message: Types.ServerMessage)
		if type(message) ~= "table" then
			return
		end
		if message.kind == "snapshot" then
			state.applySnapshot(message.snapshot)
			return
		end
		if message.kind ~= "ack" then
			return
		end
		if pendingByCommand[message.command] == message.requestId then
			pendingByCommand[message.command] = nil
		end
		local inSync = true
		if message.snapshot then
			state.applySnapshot(message.snapshot)
		else
			if message.roll then
				state.addItem(message.roll.item)
			end
			if message.summary then
				inSync = state.applySummary(message.summary)
			end
		end
		for _, listener in ackListeners do
			task.spawn(listener, message)
		end
		if not inSync then
			net.send("SYNC")
		end
	end)

	-- Ask for the full state once listeners are attached (the join push may
	-- have fired before this script connected).
	net.send("SYNC")
	return net
end

return table.freeze(ClientNet)
