--!strict
-- Wire contract shared by client and server (docs/03-NETWORK-AND-SECURITY.md).
-- Server-side validation lives in server/Network/ProtocolValidator; this module
-- is the single list of names both sides agree on.

local Types = require("./Types")

type CommandName = Types.CommandName
type ResultCode = Types.ResultCode

local NetworkProtocol = {}

-- Created by the server under ReplicatedStorage.Remotes. Client -> server
-- commands go through COMMAND; server -> client acks and snapshots through
-- SERVER_MESSAGE.
NetworkProtocol.REMOTE_FOLDER_NAME = "Remotes"
NetworkProtocol.COMMAND_REMOTE_NAME = "Command"
NetworkProtocol.SERVER_MESSAGE_REMOTE_NAME = "ServerMessage"

NetworkProtocol.COMMANDS = table.freeze({
	"ROLL",
	"PLACE",
	"REMOVE",
	"LIST",
	"ACCEPT",
	"DECLINE",
	"COUNTER",
	"BUY_UPGRADE",
	"BUY_APARTMENT_TIER",
	"SET_AUTO_ROLL",
	"SYNC",
} :: { CommandName })

NetworkProtocol.RESULT_CODES = table.freeze({
	"OK",
	"PROFILE_NOT_READY",
	"RATE_LIMIT",
	"COOLDOWN",
	"INVALID_PAYLOAD",
	"INVALID_AMOUNT",
	"INSUFFICIENT_FUNDS",
	"INVENTORY_FULL",
	"NOT_OWNER",
	"INVALID_POSITION",
	"OCCUPIED",
	"STALE_STATE",
	"DUPLICATE_REQUEST",
	"LISTING_NOT_READY",
	"OFFER_EXPIRED",
	"CAP_REACHED",
	"SERVER_ERROR",
} :: { ResultCode })

-- Allowed payload keys per command; anything else is rejected, never ignored.
NetworkProtocol.PAYLOAD_KEYS = table.freeze({
	ROLL = table.freeze({}),
	PLACE = table.freeze({ "itemUid", "cellX", "cellZ", "quarterTurns" }),
	REMOVE = table.freeze({ "itemUid" }),
	LIST = table.freeze({}),
	ACCEPT = table.freeze({ "offerId" }),
	DECLINE = table.freeze({ "offerId" }),
	COUNTER = table.freeze({ "offerId", "amount" }),
	BUY_UPGRADE = table.freeze({ "upgradeId" }),
	BUY_APARTMENT_TIER = table.freeze({ "tier" }),
	SET_AUTO_ROLL = table.freeze({ "enabled" }),
	SYNC = table.freeze({}),
} :: { [CommandName]: { string } })

-- GameConfig.remoteLimits key holding each command's per-second token rate.
NetworkProtocol.RATE_LIMIT_KEYS = table.freeze({
	ROLL = "rollPerSecond",
	PLACE = "placePerSecond",
	REMOVE = "removePerSecond",
	LIST = "listPerSecond",
	ACCEPT = "negotiationPerSecond",
	DECLINE = "negotiationPerSecond",
	COUNTER = "negotiationPerSecond",
	BUY_UPGRADE = "upgradePerSecond",
	BUY_APARTMENT_TIER = "upgradePerSecond",
	SET_AUTO_ROLL = "autoRollTogglePerSecond",
	SYNC = "syncPerSecond",
} :: { [CommandName]: string })

function NetworkProtocol.isCommand(value: unknown): boolean
	return type(value) == "string" and table.find(NetworkProtocol.COMMANDS, value :: any) ~= nil
end

return table.freeze(NetworkProtocol)
