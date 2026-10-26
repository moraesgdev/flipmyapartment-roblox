--!strict
-- Wire contract shared by client and server (docs/03-NETWORK-AND-SECURITY.md).
-- F1 defines names and enumerations only; validation/dispatch arrive in F3+.

local Types = require("./Types")

type CommandName = Types.CommandName
type ResultCode = Types.ResultCode

local NetworkProtocol = {}

-- Single RemoteEvent command gateway; created by the server under ReplicatedStorage.
NetworkProtocol.REMOTE_FOLDER_NAME = "Remotes"
NetworkProtocol.COMMAND_REMOTE_NAME = "Command"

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
} :: { [CommandName]: { string } })

function NetworkProtocol.isCommand(value: unknown): boolean
	return type(value) == "string" and table.find(NetworkProtocol.COMMANDS, value :: any) ~= nil
end

return table.freeze(NetworkProtocol)
