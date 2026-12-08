-- A small seeded random generator (xorshift32), so AI runs are repeatable in tests. Pure Luau.
local Rng = {}
Rng.__index = Rng

export type Rng = typeof(setmetatable({} :: { s: number }, Rng))

function Rng.new(seed: number): Rng
	local s = bit32.bor(math.floor(seed) % 4294967296, 0)
	if s == 0 then
		s = 0x9E3779B9
	end
	local self = setmetatable({ s = s }, Rng)
	for _ = 1, 4 do
		self:next()
	end
	return self
end

-- uniform in [0, 1)
function Rng.next(self: Rng): number
	local s = self.s
	s = bit32.bxor(s, bit32.lshift(s, 13))
	s = bit32.bxor(s, bit32.rshift(s, 17))
	s = bit32.bxor(s, bit32.lshift(s, 5))
	if s == 0 then
		s = 0x9E3779B9
	end
	self.s = s
	return s / 4294967296
end

function Rng.range(self: Rng, a: number, b: number): number
	return a + (b - a) * self:next()
end

function Rng.int(self: Rng, a: number, b: number): number
	return a + math.floor(self:next() * (b - a + 1))
end

function Rng.chance(self: Rng, p: number): boolean
	return self:next() < p
end

function Rng.pick<T>(self: Rng, list: { T }): T
	return list[1 + math.floor(self:next() * #list)]
end

-- roughly normal (sum of three uniforms), mean m, spread s
function Rng.normal(self: Rng, m: number, s: number): number
	return m + s * ((self:next() + self:next() + self:next()) - 1.5) * 1.41
end

return Rng
