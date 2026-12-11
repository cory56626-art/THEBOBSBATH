-- Paths and distance fields over the grid (8 directions, no cutting corners).
--   nav:path(ax, az, bx, bz, opts?) -> { {x, z}, ... } world waypoints (smoothed), or nil
--   nav:field(ax, az, maxDist?)     -> { [idx] = studs } walking distance from a point to every cell it reaches
-- opts.cost(idx) -> extra studs for walking through a cell (e.g. to keep out of someone's view).
-- Pure Luau.

local Nav = {}
Nav.__index = Nav

local SQ2 = math.sqrt(2)
local DIRS = {
	{ 1, 0, 1 }, { -1, 0, 1 }, { 0, 1, 1 }, { 0, -1, 1 },
	{ 1, 1, SQ2 }, { 1, -1, SQ2 }, { -1, 1, SQ2 }, { -1, -1, SQ2 },
}

function Nav.new(grid: any)
	local n = grid.W * grid.H
	return setmetatable({
		grid = grid, g = table.create(n, 0), came = table.create(n, 0), stamp = table.create(n, 0),
		closed = table.create(n, 0), run = 0,
	}, Nav)
end

-- a binary min-heap of (key, value) in two parallel arrays
local function push(hk: { number }, hv: { number }, k: number, v: number)
	local i = #hk + 1
	hk[i], hv[i] = k, v
	while i > 1 do
		local p = i // 2
		if hk[p] <= hk[i] then
			break
		end
		hk[p], hk[i] = hk[i], hk[p]
		hv[p], hv[i] = hv[i], hv[p]
		i = p
	end
end

local function pop(hk: { number }, hv: { number }): (number, number)
	local k, v = hk[1], hv[1]
	local n = #hk
	hk[1], hv[1] = hk[n], hv[n]
	hk[n], hv[n] = nil, nil
	n -= 1
	local i = 1
	while true do
		local l, r, m = i * 2, i * 2 + 1, i
		if l <= n and hk[l] < hk[m] then
			m = l
		end
		if r <= n and hk[r] < hk[m] then
			m = r
		end
		if m == i then
			break
		end
		hk[m], hk[i] = hk[i], hk[m]
		hv[m], hv[i] = hv[i], hv[m]
		i = m
	end
	return k, v
end

-- the nearest walkable cell to (x, z) (itself if walkable), searching outward a few rings
function Nav.nearestWalkable(self: any, x: number, z: number): (number?, number?)
	local g = self.grid
	if g:walkable(x, z) then
		return x, z
	end
	for r = 1, 4 do
		local best, bd = nil, math.huge
		for dx = -r, r do
			for dz = -r, r do
				if math.max(math.abs(dx), math.abs(dz)) == r and g:walkable(x + dx, z + dz) then
					local d = dx * dx + dz * dz
					if d < bd then
						best, bd = { x + dx, z + dz }, d
					end
				end
			end
		end
		if best then
			return best[1], best[2]
		end
	end
	return nil, nil
end

function Nav.path(self: any, ax: number, az: number, bx: number, bz: number, opts: any?): { { number } }?
	local g = self.grid
	local o = opts or {}
	local s = g.cell
	local sx, sz = self:nearestWalkable(g:cellOf(ax, az))
	local tx, tz = self:nearestWalkable(g:cellOf(bx, bz))
	if not sx or not tx then
		return nil
	end
	self.run += 1
	local run = self.run
	local W = g.W
	local gs, came, stamp, closed = self.g, self.came, self.stamp, self.closed
	local start, goal = sz * W + sx + 1, tz * W + tx + 1
	local hk, hv = {}, {}
	stamp[start] = run
	gs[start] = 0
	came[start] = 0
	push(hk, hv, 0, start)
	local cost = o.cost
	local maxNodes = o.maxNodes or 6000
	local expanded = 0
	local found = false
	while #hk > 0 do
		local _, c = pop(hk, hv)
		if closed[c] ~= run then
			closed[c] = run
			if c == goal then
				found = true
				break
			end
			expanded += 1
			if expanded > maxNodes then
				break
			end
			local x, z = (c - 1) % W, (c - 1) // W
			local gc = gs[c]
			for _, d in DIRS do
				local nx, nz = x + d[1], z + d[2]
				if g:walkable(nx, nz) and (d[3] == 1 or (g:walkable(x + d[1], z) and g:walkable(x, z + d[2]))) then
					local n = nz * W + nx + 1
					local ng = gc + d[3] * s + (if cost then cost(n) else 0)
					if stamp[n] ~= run or ng < gs[n] then
						stamp[n] = run
						gs[n] = ng
						came[n] = c
						local h = math.sqrt((nx - tx) ^ 2 + (nz - tz) ^ 2) * s
						push(hk, hv, ng + h, n)
					end
				end
			end
		end
	end
	if not found then
		return nil
	end
	-- back from the goal, then smooth: keep only the cells you can't see past
	local cells = {}
	local c = goal
	while c ~= 0 do
		table.insert(cells, 1, c)
		c = came[c]
	end
	local pts = {}
	for _, i in cells do
		local x, z = g:xz(i)
		table.insert(pts, { (x + 0.5) * s, (z + 0.5) * s })
	end
	-- the exact goal if it is in the goal cell
	local gx, gz = g:cellOf(bx, bz)
	if gx == tx and gz == tz then
		pts[#pts] = { bx, bz }
	end
	local r = o.radius or 1.3
	local out = {}
	local i = 1
	local cx, cz = ax, az
	while i <= #pts do
		local j = #pts
		while j > i and not g:clearPath(cx, cz, pts[j][1], pts[j][2], r) do
			j -= 1
		end
		table.insert(out, pts[j])
		cx, cz = pts[j][1], pts[j][2]
		i = j + 1
	end
	return out
end

-- walking distance (studs) from a point to every reachable cell, up to maxDist
function Nav.field(self: any, ax: number, az: number, maxDist: number?): { [number]: number }
	local g = self.grid
	local s = g.cell
	local W = g.W
	local dist: { [number]: number } = {}
	local sx, sz = self:nearestWalkable(g:cellOf(ax, az))
	if not sx then
		return dist
	end
	local lim = maxDist or math.huge
	local start = sz * W + sx + 1
	dist[start] = 0
	local hk, hv = {}, {}
	push(hk, hv, 0, start)
	while #hk > 0 do
		local k, c = pop(hk, hv)
		if k <= dist[c] then
			local x, z = (c - 1) % W, (c - 1) // W
			for _, d in DIRS do
				local nx, nz = x + d[1], z + d[2]
				if g:walkable(nx, nz) and (d[3] == 1 or (g:walkable(x + d[1], z) and g:walkable(x, z + d[2]))) then
					local n = nz * W + nx + 1
					local nd = k + d[3] * s
					if nd <= lim and (dist[n] == nil or nd < dist[n]) then
						dist[n] = nd
						push(hk, hv, nd, n)
					end
				end
			end
		end
	end
	-- cabinets: one step in from their front cell
	for i, cab in g.cabinetAt do
		local f = dist[cab.front]
		if f then
			dist[i] = f + s
		end
	end
	return dist
end

return Nav
