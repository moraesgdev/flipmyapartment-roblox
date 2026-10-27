--!strict
-- Shape validation for untrusted client packets (docs/03 §2). Rejects rather
-- than ignores: unknown keys, wrong types, non-finite or fractional numbers,
-- oversized ids and nested tables all fail. Domain checks happen later.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local NetworkProtocol = require(Shared:WaitForChild("NetworkProtocol"))
local Types = require(Shared:WaitForChild("Types"))

type ClientCommand = Types.ClientCommand
type CommandName = Types.CommandName

local ENVELOPE_KEYS = { requestId = true, command = true, stateRevision = true, payload = true }
local REQUEST_ID_PATTERN = "^[%w%-_]+$"

-- Required payload fields and their types; "integer" means a finite whole
-- number within a sane range (domain bounds are checked by the service).
local INTEGER_LIMIT = 1_000_000
local FIELD_TYPES: { [string]: { [string]: string } } = {
	PLACE = { itemUid = "string", cellX = "integer", cellZ = "integer", quarterTurns = "integer" },
	REMOVE = { itemUid = "string" },
	ACCEPT = { offerId = "string" },
	DECLINE = { offerId = "string" },
	COUNTER = { offerId = "string", amount = "integer" },
	BUY_UPGRADE = { upgradeId = "string" },
	BUY_APARTMENT_TIER = { tier = "integer" },
	SET_AUTO_ROLL = { enabled = "boolean" },
}

local function isInteger(value: unknown): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and math.abs(value :: number) <= INTEGER_LIMIT
end

local ProtocolValidator = {}

local function isNonNegativeInteger(value: unknown): boolean
	return type(value) == "number" and value == value and value >= 0 and value % 1 == 0 and value ~= math.huge
end

-- Returns the typed command, or nil plus a diagnostic reason (server log only).
function ProtocolValidator.validate(packet: unknown): (ClientCommand?, string?)
	if type(packet) ~= "table" then
		return nil, "packet is not a table"
	end
	local envelope = packet :: { [unknown]: unknown }
	for key in envelope do
		if type(key) ~= "string" or not ENVELOPE_KEYS[key] then
			return nil, "unknown envelope key"
		end
	end

	local requestId = envelope.requestId
	if
		type(requestId) ~= "string"
		or #requestId == 0
		or #requestId > GameConfig.remoteLimits.maxRequestIdLength
		or string.match(requestId, REQUEST_ID_PATTERN) == nil
	then
		return nil, "invalid requestId"
	end

	local command = envelope.command
	if not NetworkProtocol.isCommand(command) then
		return nil, "unknown command"
	end
	local commandName: CommandName = command :: CommandName

	if not isNonNegativeInteger(envelope.stateRevision) then
		return nil, "invalid stateRevision"
	end

	local payload = envelope.payload
	if type(payload) ~= "table" then
		return nil, "payload is not a table"
	end
	local allowed = NetworkProtocol.PAYLOAD_KEYS[commandName]
	local fields = payload :: { [unknown]: unknown }
	for key, value in fields do
		if type(key) ~= "string" or table.find(allowed, key) == nil then
			return nil, "unknown payload key"
		end
		local valueType = type(value)
		if valueType == "table" or valueType == "userdata" or valueType == "function" then
			return nil, "payload values must be primitives"
		end
		if valueType == "string" and #(value :: string) > GameConfig.remoteLimits.maxStringLength then
			return nil, "payload string too long"
		end
		if valueType == "number" and ((value :: number) ~= value or math.abs(value :: number) == math.huge) then
			return nil, "payload number not finite"
		end
	end
	-- Every declared field is required and must have its declared type.
	local fieldTypes = FIELD_TYPES[commandName]
	if fieldTypes then
		for field, expected in fieldTypes do
			local value = fields[field]
			if expected == "integer" then
				if not isInteger(value) then
					return nil, `field {field} must be an integer`
				end
			elseif expected == "string" then
				if type(value) ~= "string" or #(value :: string) == 0 then
					return nil, `field {field} must be a non-empty string`
				end
			elseif type(value) ~= expected then
				return nil, `field {field} must be a {expected}`
			end
		end
	end

	return {
		requestId = requestId,
		command = commandName,
		stateRevision = envelope.stateRevision :: number,
		payload = fields :: { [string]: unknown },
	},
		nil
end

-- requestId to echo in a rejection ack, only if it is itself well formed.
function ProtocolValidator.safeRequestId(packet: unknown): string
	if type(packet) == "table" then
		local requestId = (packet :: { [unknown]: unknown }).requestId
		if
			type(requestId) == "string"
			and #requestId > 0
			and #requestId <= GameConfig.remoteLimits.maxRequestIdLength
			and string.match(requestId, REQUEST_ID_PATTERN) ~= nil
		then
			return requestId
		end
	end
	return ""
end

return table.freeze(ProtocolValidator)
