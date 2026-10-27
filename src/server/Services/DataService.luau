--!strict
-- Owns player sessions and the only profile write path (docs/01 §3, §7).
--
-- F3-F5: profiles are EPHEMERAL in-memory test data (docs/15 §9). They are
-- labelled as such in every snapshot and are never persisted; F6 swaps the
-- repository for pinned ProfileStore behind the same API.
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
	local log = deps.log or function(_message: string) end

	local service = {} :: DataService

	function service.load(userId)
		local existing = sessions[userId]
		if existing then
			return existing, "OK"
		end
		local data = ProfileSchema.new(deps.rng, deps.startCoins)
		local errors = ProfileSchema.validate(data)
		if #errors > 0 then
			-- Never hand out an invalid profile; deny gameplay instead.
			log(`[Data] new profile failed validation: {table.concat(errors, "; ")}`)
			return nil, "SERVER_ERROR"
		end
		local session: Session = {
			userId = userId,
			state = "READY",
			data = data,
			ephemeral = true,
			rollCooldownEndsAt = 0,
			apartmentState = "EDITING",
			plotIndex = 0,
			autoRollEnabled = false,
		}
		sessions[userId] = session
		log("[Data] EPHEMERAL test profile created (not persisted until F6)")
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
	end

	function service.mutate(session, mutator)
		if session.state ~= "READY" or sessions[session.userId] ~= session then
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
		return "OK"
	end

	return service
end

return table.freeze(DataService)
