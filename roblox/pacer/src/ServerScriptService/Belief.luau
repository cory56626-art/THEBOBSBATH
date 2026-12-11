-- Where the Pacer thinks one wanderer might be: a probability for every cell they could be in (floor, or inside a
-- cabinet). It is built only from what the Pacer itself perceives, which is what keeps it fair:
--   predict(steps, weight)  time passes: they could have moved; the weight says where people tend to go
--   clear(cells)            it looked at these cells and nobody was there
--   seen(idx)               it sees them: all the weight goes to that cell
--   heard(x, z, sigma)      a noise came from about here
-- Pure Luau.

local Belief = {}
Belief.__index = Belief

function Belief.new(grid: any, weight: { [number]: number }?)
	local b = setmetatable({ grid = grid, p = {} :: { [number]: number }, tmp = {} :: { [number]: number } }, Belief)
	b:reset(weight)
	return b
end

-- no idea: spread over the whole level, leaning on the prior
function Belief.reset(self: any, weight: { [number]: number }?)
	local p = self.p
	table.clear(p)
	local total = 0
	for _, i in self.grid.space do
		local w = if weight then weight[i] or 1 else 1
		p[i] = w
		total += w
	end
	for i, v in p do
		p[i] = v / total
	end
end

function Belief.normalize(self: any): number
	local total = 0
	for _, v in self.p do
		total += v
	end
	if total <= 1e-12 then
		return 0
	end
	for i, v in self.p do
		self.p[i] = v / total
	end
	return total
end

-- one cell's worth of movement: each cell keeps some weight and passes the rest to its neighbours, more of it
-- towards heavier cells. flee(i, n) can scale a move from i to n (moving away from the Pacer while being chased).
function Belief.predict(self: any, steps: number, weight: { [number]: number }?, stay: number?,
	flee: ((number, number) -> number)?)
	local links = self.grid.links
	local tiles = self.grid.tiles
	local keep = stay or 1.2
	for _ = 1, steps do
		local p, q = self.p, self.tmp
		table.clear(q)
		for i, v in p do
			if v > 1e-9 then
				local l = links[i]
				local wi = if weight then weight[i] or 1 else 1
				-- someone inside a cabinet tends to stay inside it
				local k = if tiles[i] == 4 then keep * 14 else keep
				local total = k * wi
				for _, n in l do
					local w = if weight then weight[n] or 1 else 1
					if flee then
						w *= flee(i, n)
					end
					total += w
				end
				local share = v / total
				q[i] = (q[i] or 0) + share * k * wi
				for _, n in l do
					local w = if weight then weight[n] or 1 else 1
					if flee then
						w *= flee(i, n)
					end
					q[n] = (q[n] or 0) + share * w
				end
			end
		end
		self.p, self.tmp = q, p
	end
end

-- it looked: whoever it is isn't standing in these cells (cabinets are never in this list: it can't see inside)
function Belief.clear(self: any, cells: { number }, keep: number)
	local p = self.p
	for _, i in cells do
		local v = p[i]
		if v then
			p[i] = v * keep
		end
	end
	if self:normalize() == 0 then
		return false
	end
	return true
end

function Belief.seen(self: any, i: number)
	table.clear(self.p)
	self.p[i] = 1
end

-- a noise from about (x, z): the further away, the less exactly it can place it
function Belief.heard(self: any, x: number, z: number, sigma: number)
	local g = self.grid
	local p = self.p
	local s2 = 2 * sigma * sigma
	for _, i in g.space do
		local cx, cz = g:centerIdx(i)
		local l = 0.001 + math.exp(-((cx - x) ^ 2 + (cz - z) ^ 2) / s2)
		p[i] = (p[i] or 0) * l + 1e-7 * l
	end
	self:normalize()
end

-- the most likely cell and how much weight lies within r cells of it
function Belief.peak(self: any, r: number?): (number?, number)
	local best, bv = nil, -1
	for i, v in self.p do
		if v > bv then
			best, bv = i, v
		end
	end
	if not best then
		return nil, 0
	end
	local g = self.grid
	local bx, bz = g:xz(best)
	local rr = r or 3
	local mass = 0
	for dx = -rr, rr do
		for dz = -rr, rr do
			local x, z = bx + dx, bz + dz
			if g:inside(x, z) then
				mass += self.p[g:idx(x, z)] or 0
			end
		end
	end
	return best, mass
end

-- the k heaviest cells, heaviest first
function Belief.top(self: any, k: number): { { number } }
	local list = {}
	for i, v in self.p do
		if v > 1e-6 then
			table.insert(list, { i, v })
		end
	end
	table.sort(list, function(a, b)
		return a[2] > b[2]
	end)
	local out = {}
	for n = 1, math.min(k, #list) do
		out[n] = list[n]
	end
	return out
end

function Belief.at(self: any, i: number): number
	return self.p[i] or 0
end

return Belief
