--!strict
-- Small deterministic generator (xoshiro128**) so results match in Studio, live servers and the test runner.

local Rng = {}
Rng.__index = Rng

export type Rng = {
	nextU32: (self: Rng) -> number,
	float: (self: Rng) -> number,
	int: (self: Rng, low: number, high: number) -> number,
	chance: (self: Rng, probability: number) -> boolean,
	pick: <T>(self: Rng, list: { T }) -> T,
	shuffle: <T>(self: Rng, list: { T }) -> { T },
	fork: (self: Rng, salt: number) -> Rng,
}

local function mul32(a: number, b: number): number
	local low = (a % 65536) * b
	local high = (math.floor(a / 65536) * b) % 65536
	return (high * 65536 + low) % 4294967296
end

local function splitmix(state: number): (number, number)
	local nextState = (state + 0x9E3779B9) % 4294967296
	local z = nextState
	z = mul32(bit32.bxor(z, bit32.rshift(z, 16)), 0x85EBCA6B)
	z = mul32(bit32.bxor(z, bit32.rshift(z, 13)), 0xC2B2AE35)
	return nextState, bit32.bxor(z, bit32.rshift(z, 16))
end

function Rng.new(seed: number): Rng
	local state = math.floor(math.abs(seed)) % 4294967296
	local a, b, c, d
	state, a = splitmix(state)
	state, b = splitmix(state)
	state, c = splitmix(state)
	state, d = splitmix(state)
	if a + b + c + d == 0 then
		a = 1
	end
	return setmetatable({ a = a, b = b, c = c, d = d }, Rng) :: any
end

function Rng.nextU32(self: any): number
	local b = self.b
	local result = mul32(bit32.lrotate(mul32(b, 5), 7), 9)
	local t = bit32.lshift(b, 9)
	local c = bit32.bxor(self.c, self.a)
	local d = bit32.bxor(self.d, b)
	self.b = bit32.bxor(b, c)
	self.a = bit32.bxor(self.a, d)
	self.c = bit32.bxor(c, t)
	self.d = bit32.lrotate(d, 11)
	return result
end

function Rng.float(self: any): number
	return self:nextU32() / 4294967296
end

function Rng.int(self: any, low: number, high: number): number
	local span = high - low + 1
	assert(span >= 1, "empty range")
	-- Rejection keeps every weight exact instead of slightly favouring small values.
	local limit = 4294967296 - (4294967296 % span)
	local value = self:nextU32()
	while value >= limit do
		value = self:nextU32()
	end
	return low + value % span
end

function Rng.chance(self: any, probability: number): boolean
	return self:float() < probability
end

function Rng.pick(self: any, list: { any }): any
	return list[self:int(1, #list)]
end

function Rng.shuffle(self: any, list: { any }): { any }
	for index = #list, 2, -1 do
		local other = self:int(1, index)
		list[index], list[other] = list[other], list[index]
	end
	return list
end

function Rng.fork(self: any, salt: number): Rng
	return Rng.new(bit32.bxor(self:nextU32(), math.floor(salt) % 4294967296))
end

return Rng
