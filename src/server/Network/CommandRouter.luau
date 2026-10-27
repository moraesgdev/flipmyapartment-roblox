--!strict
-- Transport-independent command pipeline (docs/15 §2). Every packet:
--   1. shape validation          -> INVALID_PAYLOAD
--   2. per-command token bucket  -> RATE_LIMIT
--   3. requestId replay check    -> DUPLICATE_REQUEST
--   4. active session            -> PROFILE_NOT_READY
--   5. state revision            -> STALE_STATE (+ full snapshot)
--   6. dispatch to the owning service
-- The caller identity is the Roblox-supplied userId, never a payload field.
-- Handlers never yield, so commands for one player are processed in order.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local NetworkProtocol = require(Shared:WaitForChild("NetworkProtocol"))
local Types = require(Shared:WaitForChild("Types"))

local Services = script.Parent.Parent:WaitForChild("Services")
local ApartmentService = require(Services:WaitForChild("ApartmentService"))
local CustomerService = require(Services:WaitForChild("CustomerService"))
local UpgradeService = require(Services:WaitForChild("UpgradeService"))
local DataService = require(Services:WaitForChild("DataService"))
local RollService = require(Services:WaitForChild("RollService"))
local ProtocolValidator = require(script.Parent:WaitForChild("ProtocolValidator"))
local RateLimiter = require(script.Parent:WaitForChild("RateLimiter"))
local RequestCache = require(script.Parent:WaitForChild("RequestCache"))
local StateProjection = require(script.Parent:WaitForChild("StateProjection"))

type ResultCode = Types.ResultCode
type ServerAck = Types.ServerAck
type ServerPush = Types.ServerPush

export type CommandRouterDeps = {
	data: DataService.DataService,
	roll: RollService.RollService,
	apartment: ApartmentService.ApartmentService,
	customers: CustomerService.CustomerService,
	upgrades: UpgradeService.UpgradeService,
	clock: () -> number,
	log: ((message: string) -> ())?,
}

export type CommandRouter = {
	handle: (userId: number, packet: unknown) -> ServerAck,
	snapshotFor: (userId: number) -> ServerPush?,
	forget: (userId: number) -> (),
}

local CommandRouter = {}

function CommandRouter.new(deps: CommandRouterDeps): CommandRouter
	local limiter = RateLimiter.new(deps.clock)
	local cache = RequestCache.new(GameConfig.remoteLimits.requestIdCacheSize)
	local log = deps.log or function(_message: string) end
	local router = {} :: CommandRouter

	local function snapshot(session: DataService.Session): Types.ClientSnapshot
		return StateProjection.snapshot(session, deps.clock(), deps.customers.offerView(session))
	end

	local function ack(requestId: string, command: string, code: ResultCode, session: DataService.Session?): ServerAck
		local message: ServerAck = {
			kind = "ack",
			requestId = requestId,
			command = command,
			ok = code == "OK",
			code = code,
			stateRevision = if session then session.data.revision else 0,
		}
		if session and session.state == "READY" then
			message.summary = StateProjection.summary(session, deps.clock())
		end
		return message
	end

	function router.handle(userId, packet)
		local command, reason = ProtocolValidator.validate(packet)
		local session = deps.data.get(userId)
		if command == nil then
			log(`[Net] rejected packet: {reason}`)
			return ack(ProtocolValidator.safeRequestId(packet), "", "INVALID_PAYLOAD", session)
		end
		local limits = GameConfig.remoteLimits :: any
		local rate = limits[NetworkProtocol.RATE_LIMIT_KEYS[command.command]] :: number
		if not limiter.consume(userId, command.command, rate, GameConfig.remoteLimits.burstMultiplier) then
			return ack(command.requestId, command.command, "RATE_LIMIT", session)
		end
		if cache.seen(userId, command.requestId) then
			return ack(command.requestId, command.command, "DUPLICATE_REQUEST", session)
		end
		cache.remember(userId, command.requestId)

		if session == nil or session.state ~= "READY" then
			return ack(command.requestId, command.command, "PROFILE_NOT_READY", nil)
		end

		if command.command == "SYNC" then
			local message = ack(command.requestId, command.command, "OK", session)
			message.snapshot = snapshot(session)
			return message
		end

		if command.stateRevision ~= session.data.revision then
			local message = ack(command.requestId, command.command, "STALE_STATE", session)
			message.snapshot = snapshot(session)
			return message
		end

		if command.command == "ROLL" then
			local outcome = deps.roll.tryRoll(session)
			local message = ack(command.requestId, command.command, outcome.code, session)
			message.roll = outcome.result
			return message
		end

		if command.command == "PLACE" or command.command == "REMOVE" then
			local code: ResultCode = if command.command == "PLACE"
				then deps.apartment.tryPlace(session, command.payload)
				else deps.apartment.tryRemove(session, command.payload)
			local message = ack(command.requestId, command.command, code, session)
			-- Placement changes both lists; the full snapshot keeps the client exact.
			message.snapshot = snapshot(session)
			return message
		end

		if command.command == "LIST" or command.command == "DECLINE" then
			local code: ResultCode = if command.command == "LIST"
				then deps.customers.tryList(session)
				else deps.customers.tryDecline(session, command.payload)
			local message = ack(command.requestId, command.command, code, session)
			message.snapshot = snapshot(session)
			return message
		end

		if command.command == "ACCEPT" or command.command == "COUNTER" then
			local code: ResultCode, receipt
			if command.command == "ACCEPT" then
				code, receipt = deps.customers.tryAccept(session, command.payload)
			else
				code, receipt = deps.customers.tryCounter(session, command.payload)
			end
			local message = ack(command.requestId, command.command, code, session)
			message.sale = receipt
			message.snapshot = snapshot(session)
			return message
		end

		if
			command.command == "BUY_UPGRADE"
			or command.command == "BUY_APARTMENT_TIER"
			or command.command == "SET_AUTO_ROLL"
		then
			local code: ResultCode
			if command.command == "BUY_UPGRADE" then
				code = deps.upgrades.tryBuyUpgrade(session, command.payload)
			elseif command.command == "BUY_APARTMENT_TIER" then
				code = deps.upgrades.tryBuyTier(session, command.payload)
			else
				code = deps.upgrades.trySetAutoRoll(session, command.payload)
			end
			local message = ack(command.requestId, command.command, code, session)
			message.snapshot = snapshot(session)
			return message
		end

		-- Registered command whose service arrives in a later phase.
		log(`[Net] command {command.command} not available in this phase`)
		return ack(command.requestId, command.command, "INVALID_PAYLOAD", session)
	end

	function router.snapshotFor(userId)
		local session = deps.data.get(userId)
		if session == nil or session.state ~= "READY" then
			return nil
		end
		return { kind = "snapshot", snapshot = snapshot(session) }
	end

	function router.forget(userId)
		limiter.forget(userId)
		cache.forget(userId)
	end

	return router
end

return table.freeze(CommandRouter)
