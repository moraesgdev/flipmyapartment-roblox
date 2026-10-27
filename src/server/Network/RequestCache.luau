--!strict
-- Bounded per-player memory of processed requestIds (docs/03 §5). A replayed
-- id is answered with DUPLICATE_REQUEST and never re-executed. This is a first
-- line only: domain guards (cooldown, revision, ownership) are the real defense
-- because a malicious client can always mint a fresh id.

export type RequestCache = {
	-- True when `requestId` was already processed for this player.
	seen: (userId: number, requestId: string) -> boolean,
	remember: (userId: number, requestId: string) -> (),
	forget: (userId: number) -> (),
}

type Ring = { order: { string }, members: { [string]: boolean }, nextSlot: number }

local RequestCache = {}

function RequestCache.new(capacity: number): RequestCache
	local rings: { [number]: Ring } = {}
	local cache = {} :: RequestCache

	function cache.seen(userId, requestId)
		local ring = rings[userId]
		return ring ~= nil and ring.members[requestId] == true
	end

	function cache.remember(userId, requestId)
		local ring = rings[userId]
		if ring == nil then
			ring = { order = {}, members = {}, nextSlot = 1 }
			rings[userId] = ring
		end
		if ring.members[requestId] then
			return
		end
		local evicted = ring.order[ring.nextSlot]
		if evicted ~= nil then
			ring.members[evicted] = nil
		end
		ring.order[ring.nextSlot] = requestId
		ring.members[requestId] = true
		ring.nextSlot = ring.nextSlot % capacity + 1
	end

	function cache.forget(userId)
		rings[userId] = nil
	end

	return cache
end

return table.freeze(RequestCache)
