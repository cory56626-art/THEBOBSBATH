-- Pathfinding on the level grid: A* over cells (8 directions, no corner cutting), then string-pulled into a few
-- straight legs a body of the given radius can walk. Pure Luau (tested outside Roblox).
--   local path = Nav.find(grid, ax, az, bx, bz, { radius = 1.3, cost = function(x, z) return 0 end })
--   -> { {x, z}, ... } (world studs; the last point is the goal) or nil

local Nav = {}

local SQRT2 = math.sqrt(2)
local DIRS = {
	{ 1, 0, 1 }, { -1, 0, 1 }, { 0, 1, 1 }, { 0, -1, 1 },
	{ 1, 1, SQRT2 }, { 1, -1, SQRT2 }, { -1, 1, SQRT2 }, { -1, -1, SQRT2 },
}

-- binary min-heap keyed by f
local function push(heap: { number }, fs: { [number]: number }, node: number)
	table.insert(heap, node)
	local i = #heap
	while i > 1 do
		local p = i // 2
		if fs[heap[p]] <= fs[heap[i]] then
			break
		end
		heap[p], heap[i] = heap[i], heap[p]
		i = p
	end
end

local function pop(heap: { number }, fs: { [number]: number }): number
	local top = heap[1]
	local last = table.remove(heap)
	local n = #heap
	if n > 0 then
		heap[1] = last :: number
		local i = 1
		while true do
			local l, r = i * 2, i * 2 + 1
			local m = i
			if l <= n and fs[heap[l]] < fs[heap[m]] then
				m = l
			end
			if r <= n and fs[heap[r]] < fs[heap[m]] then
				m = r
			end
			if m == i then
				break
			end
			heap[m], heap[i] = heap[i], heap[m]
			i = m
		end
	end
	return top
end

-- nearest walkable cell to a world point (searching outwards a little)
function Nav.nearestCell(grid: any, wx: number, wz: number): (number?, number?)
	local x, z = grid:cellOf(wx, wz)
	if grid:inside(x, z) and grid:walkable(x, z) then
		return x, z
	end
	for r = 1, 4 do
		for dx = -r, r do
			for dz = -r, r do
				local nx, nz = x + dx, z + dz
				if grid:inside(nx, nz) and grid:walkable(nx, nz) then
					return nx, nz
				end
			end
		end
	end
	return nil, nil
end

-- cell path (list of cell indices) or nil
function Nav.cells(grid: any, sx: number, sz: number, gx: number, gz: number, cost: ((number, number) -> number)?,
	maxNodes: number?): { number }?
	local W = grid.W
	local start = sz * W + sx
	local goal = gz * W + gx
	if start == goal then
		return { start }
	end
	local g: { [number]: number } = { [start] = 0 }
	local f: { [number]: number } = {}
	local from: { [number]: number } = {}
	local closed: { [number]: boolean } = {}
	local function h(x: number, z: number): number
		local dx, dz = math.abs(x - gx), math.abs(z - gz)
		return (dx + dz) + (SQRT2 - 2) * math.min(dx, dz)
	end
	f[start] = h(sx, sz)
	local heap = { start }
	local expanded = 0
	local limit = maxNodes or 4000
	while #heap > 0 do
		local cur = pop(heap, f)
		if cur == goal then
			local out = { cur }
			while from[cur] do
				cur = from[cur]
				table.insert(out, 1, cur)
			end
			return out
		end
		if not closed[cur] then
			closed[cur] = true
			expanded += 1
			if expanded > limit then
				return nil
			end
			local cx, cz = cur % W, cur // W
			for _, d in DIRS do
				local dx, dz = d[1], d[2]
				local nx, nz = cx + dx, cz + dz
				if grid:inside(nx, nz) and grid:walkable(nx, nz) then
					local ok
					if dx ~= 0 and dz ~= 0 then
						ok = grid:diagonalOpen(cx, cz, dx, dz)
					else
						ok = not grid:blocked(cx, cz, dx, dz)
					end
					if ok then
						local n = nz * W + nx
						if not closed[n] then
							local step = d[3] + (if cost then cost(nx, nz) else 0)
							local ng = g[cur] + step
							if g[n] == nil or ng < g[n] then
								g[n] = ng
								f[n] = ng + h(nx, nz)
								from[n] = cur
								push(heap, f, n)
							end
						end
					end
				end
			end
		end
	end
	return nil
end

-- Pull a cell path into straight legs: from each kept point, jump to the farthest point still in clear view.
function Nav.smooth(grid: any, pts: { { number } }, radius: number): { { number } }
	if #pts <= 2 then
		return pts
	end
	local out = { pts[1] }
	local i = 1
	while i < #pts do
		local best = i + 1
		local j = #pts
		while j > i + 1 do
			if grid:clearPath(pts[i][1], pts[i][2], pts[j][1], pts[j][2], radius) then
				best = j
				break
			end
			j -= 1
		end
		table.insert(out, pts[best])
		i = best
	end
	return out
end

export type Opts = { radius: number?, cost: ((number, number) -> number)?, maxNodes: number? }

function Nav.find(grid: any, ax: number, az: number, bx: number, bz: number, opts: Opts?): { { number } }?
	local o = opts or {}
	local sx, sz = Nav.nearestCell(grid, ax, az)
	local gx, gz = Nav.nearestCell(grid, bx, bz)
	if not sx or not gx then
		return nil
	end
	local cells = Nav.cells(grid, sx :: number, sz :: number, gx :: number, gz :: number, o.cost, o.maxNodes)
	if not cells then
		return nil
	end
	local W = grid.W
	local pts = { { ax, az } }
	for k = 2, #cells - 1 do
		local c = cells[k]
		local wx, wz = grid:center(c % W, c // W)
		table.insert(pts, { wx, wz })
	end
	-- end exactly on the goal when it is inside a walkable cell, otherwise on the nearest cell centre
	local ex, ez = grid:cellOf(bx, bz)
	if ex == gx and ez == gz then
		table.insert(pts, { bx, bz })
	else
		local wx, wz = grid:center(gx :: number, gz :: number)
		table.insert(pts, { wx, wz })
	end
	local smoothed = Nav.smooth(grid, pts, o.radius or 1.3)
	table.remove(smoothed, 1) -- the start is where we already are
	return smoothed
end

-- path length in studs from a point through a path
function Nav.length(ax: number, az: number, path: { { number } }): number
	local len, px, pz = 0, ax, az
	for _, p in path do
		len += math.sqrt((p[1] - px) ^ 2 + (p[2] - pz) ^ 2)
		px, pz = p[1], p[2]
	end
	return len
end

-- every walkable cell within maxSteps of a cell (BFS through open edges), as a list of indices with distances
function Nav.flood(grid: any, sx: number, sz: number, maxSteps: number): ({ number }, { [number]: number })
	local W = grid.W
	local start = sz * W + sx
	local dist = { [start] = 0 }
	local list = { start }
	local head = 1
	while head <= #list do
		local cur = list[head]
		head += 1
		local d = dist[cur]
		if d < maxSteps then
			local cx, cz = cur % W, cur // W
			for k = 1, 4 do
				local dir = DIRS[k]
				local nx, nz = cx + dir[1], cz + dir[2]
				if grid:inside(nx, nz) and grid:walkable(nx, nz) and not grid:blocked(cx, cz, dir[1], dir[2]) then
					local n = nz * W + nx
					if dist[n] == nil then
						dist[n] = d + 1
						table.insert(list, n)
					end
				end
			end
		end
	end
	return list, dist
end

return Nav
