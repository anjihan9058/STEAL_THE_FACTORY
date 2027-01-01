--!strict
-- Token bucket: a steady rate with a two second burst allowance.

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type RateLimiter = { allow: (self: RateLimiter, nowMs: number) -> boolean }

function RateLimiter.new(perSecond: number, burstSeconds: number): RateLimiter
	return setmetatable({ rate = perSecond, cap = perSecond * burstSeconds, tokens = perSecond * burstSeconds, last = nil }, RateLimiter) :: any
end

function RateLimiter.allow(self: any, nowMs: number): boolean
	local last = self.last or nowMs
	self.last = nowMs
	self.tokens = math.min(self.cap, self.tokens + math.max(0, nowMs - last) / 1000 * self.rate)
	if self.tokens < 1 then
		return false
	end
	self.tokens -= 1
	return true
end

return RateLimiter
