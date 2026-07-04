--!strict
-- RateLimiter: token-bucket rate limiting for remotes (server-side use).
-- Buckets are configured in GameConfig.RateLimits as { capacity, refillPerSecond }.

local GameConfig = require(script.Parent.Parent.config.GameConfig)

export type Bucket = { tokens: number, capacity: number, refill: number, last: number }

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type RateLimiter = typeof(setmetatable(
	{} :: { _buckets: { [number]: { [string]: Bucket } } },
	RateLimiter
))

function RateLimiter.new(): RateLimiter
	return setmetatable({ _buckets = {} }, RateLimiter)
end

-- Returns true if the action is allowed; consumes one token.
function RateLimiter:Allow(userId: number, limitKey: string): boolean
	local config = GameConfig.RateLimits[limitKey] or GameConfig.RateLimits.Generic
	local capacity, refill = config[1], config[2]

	local userBuckets = self._buckets[userId]
	if not userBuckets then
		userBuckets = {}
		self._buckets[userId] = userBuckets
	end

	local now = os.clock()
	local bucket = userBuckets[limitKey]
	if not bucket then
		bucket = { tokens = capacity, capacity = capacity, refill = refill, last = now }
		userBuckets[limitKey] = bucket
	end

	-- refill
	bucket.tokens = math.min(bucket.capacity, bucket.tokens + (now - bucket.last) * bucket.refill)
	bucket.last = now

	if bucket.tokens >= 1 then
		bucket.tokens -= 1
		return true
	end
	return false
end

function RateLimiter:ClearUser(userId: number)
	self._buckets[userId] = nil
end

return RateLimiter
