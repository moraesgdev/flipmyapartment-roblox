--!strict
-- Owns player sessions and the only profile write path (docs/01 §3, §7).
--
-- F6: profiles live behind a ProfileRepository (ADR-0003). With the pinned
-- ProfileStore on a published place they are durable and session-locked;
-- in Studio (Mock) or with the memory repository they are EPHEMERAL and
-- every snapshot says so. Losing the session lock stops all writes.
--
-- mutate() is the transaction boundary: the mutator edits a deep copy; the
-- copy replaces the live data only if the mutator returns without error,
-- without yielding, and the result passes ProfileSchema.validate. A failure
-- therefore leaves the profile exactly as it was (no partial writes).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RarityMath = require(Shared:WaitForChild("Domain"):WaitForChild("RarityMath"))
local Types = require(Shared:WaitForChild("Types"))

local ProfileSchema = require(script.Parent.Parent:WaitForChild("Domain"):WaitForChild("ProfileSchema"))
local ProfileRepository = require(script.Parent.Parent:WaitForChild("Persistence"):WaitForChild("ProfileRepository"))

type PlayerProfileData = Types.PlayerProfileData
type ResultCode = Types.ResultCode
type SessionState = Types.SessionState

export type Session = {
	userId: number,
	state: SessionState,
	data: PlayerProfileData,
	ephemeral: boolean,
	-- In-memory only (docs/05 §2): reset on every join.
	rollCooldownEndsAt: number,
	-- In-memory: listing state machine (F5) and the assigned world plot (0 = none).
	apartmentState: Types.ApartmentState,
	plotIndex: number,
	-- In-memory opt-in toggle (docs/02 §8); never persisted, off on join.
	autoRollEnabled: boolean,
}

export type Mutator = (draft: PlayerProfileData) -> ResultCode

export type DataServiceDeps = {
	rng: RarityMath.Rng,
	startCoins: number,
	-- Defaults to an in-memory repository (ephemeral, tests).
	repository: ProfileRepository.ProfileRepository?,
	-- Called when another server takes the session (player should leave).
	onSessionLost: ((userId: number) -> ())?,
	log: ((message: string) -> ())?,
}

export type DataService = {
	load: (userId: number) -> (Session?, ResultCode),
	get: (userId: number) -> Session?,
	release: (userId: number) -> (),
	-- Applies `mutator` atomically. The mutator returns "OK" to commit or any
	-- other code to abort; the code is returned to the caller.
	mutate: (session: Session, mutator: Mutator) -> ResultCode,
}

local DataService = {}

function DataService.new(deps: DataServiceDeps): DataService
	local sessions: { [number]: Session } = {}
	local handles: { [number]: ProfileRepository.ProfileHandle } = {}
	local repository = deps.repository or ProfileRepository.memory()
	local log = deps.log or function(_message: string) end

	local service = {} :: DataService

	function service.load(userId)
		local existing = sessions[userId]
		if existing then
			return existing, "OK"
		end
		local handle = repository.open(userId)
		if handle == nil then
			log("[Data] profile session could not be started")
			return nil, "PROFILE_NOT_READY"
		end
		local data: PlayerProfileData
		if handle.data == nil then
			data = ProfileSchema.new(deps.rng, deps.startCoins)
		else
			local migrated, problem = ProfileSchema.migrate(handle.data :: { [string]: any })
			if migrated == nil then
				-- Never overwrite a profile we cannot read; deny gameplay instead.
				log(`[Data] saved profile refused: {problem}`)
				handle.release()
				return nil, "SERVER_ERROR"
			end
			data = migrated
		end
		local errors = ProfileSchema.validate(data)
		if #errors > 0 then
			log(`[Data] profile failed validation: {table.concat(errors, "; ")}`)
			handle.release()
			return nil, "SERVER_ERROR"
		end
		handle.write(data)
		local session: Session = {
			userId = userId,
			state = "READY",
			data = data,
			ephemeral = not handle.durable,
			rollCooldownEndsAt = 0,
			apartmentState = "EDITING",
			plotIndex = 0,
			autoRollEnabled = false,
		}
		sessions[userId] = session
		handles[userId] = handle
		handle.onSessionEnd(function()
			-- Lock lost (another server, shutdown): stop every economic write.
			if sessions[userId] == session then
				session.state = "CLOSED"
				sessions[userId] = nil
				handles[userId] = nil
				if deps.onSessionLost then
					deps.onSessionLost(userId)
				end
			end
		end)
		log(if handle.durable then "[Data] durable profile loaded" else "[Data] EPHEMERAL profile loaded (not saved)")
		return session, "OK"
	end

	function service.get(userId)
		return sessions[userId]
	end

	function service.release(userId)
		local session = sessions[userId]
		if session then
			-- Mark closed first so any in-flight caller holding the session fails.
			session.state = "CLOSED"
			sessions[userId] = nil
		end
		local handle = handles[userId]
		handles[userId] = nil
		if handle then
			handle.release()
		end
	end

	function service.mutate(session, mutator)
		if session.state ~= "READY" or sessions[session.userId] ~= session then
			return "PROFILE_NOT_READY"
		end
		local handle = handles[session.userId]
		if handle == nil or not handle.isActive() then
			return "PROFILE_NOT_READY"
		end
		local draft = ProfileSchema.copy(session.data)
		local code: ResultCode = "SERVER_ERROR"
		local worker = coroutine.create(function()
			code = mutator(draft)
		end)
		local ok, err = coroutine.resume(worker)
		if not ok then
			log(`[Data] mutation error discarded: {err}`)
			return "SERVER_ERROR"
		end
		if coroutine.status(worker) ~= "dead" then
			-- Yielding inside a transaction is forbidden (docs/03 §5).
			log("[Data] mutation yielded; discarded")
			return "SERVER_ERROR"
		end
		if code ~= "OK" then
			return code
		end
		draft.revision = session.data.revision + 1
		local errors = ProfileSchema.validate(draft)
		if #errors > 0 then
			log(`[Data] mutation would break invariants; discarded: {table.concat(errors, "; ")}`)
			return "SERVER_ERROR"
		end
		session.data = draft
		handle.write(draft)
		return "OK"
	end

	return service
end

return table.freeze(DataService)
