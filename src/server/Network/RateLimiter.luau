--!strict
-- Per-player, per-command token buckets (docs/03 §6) on an injected
-- monotonic clock. Capacity = rate * burstMultiplier (at least one token);
-- tokens refill continuously at `rate` per second.

export type RateLimiter = {
	-- Spends one token; false means the request must be rejected (RATE_LIMIT).
	consume: (userId: number, category: string, ratePerSecond: number, burstMultiplier: number) -> boolean,
	-- Drops every bucket of a player (disconnect cleanup).
	forget: (userId: number) -> (),
}

type Bucket = { tokens: number, updatedAt: number }

local RateLimiter = {}

function RateLimiter.new(clock: () -> number): RateLimiter
	local buckets: { [number]: { [string]: Bucket } } = {}
	local limiter = {} :: RateLimiter

	function limiter.consume(userId, category, ratePerSecond, burstMultiplier)
		local capacity = math.max(1, ratePerSecond * burstMultiplier)
		local now = clock()
		local perPlayer = buckets[userId]
		if perPlayer == nil then
			perPlayer = {}
			buckets[userId] = perPlayer
		end
		local bucket = perPlayer[category]
		if bucket == nil then
			bucket = { tokens = capacity, updatedAt = now }
			perPlayer[category] = bucket
		end
		bucket.tokens = math.min(capacity, bucket.tokens + (now - bucket.updatedAt) * ratePerSecond)
		bucket.updatedAt = now
		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1
		return true
	end

	function limiter.forget(userId)
		buckets[userId] = nil
	end

	return limiter
end

return table.freeze(RateLimiter)
