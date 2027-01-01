--!strict
--!native
-- The pool rooms: white tiles and still water, hidden in the middle of the yellow ones.  Nothing lives in here.
-- Turns the floor plans (PoolMaps) into boxes: walls, steps down into the water, archways, wells.  Plain numbers only, in studs.
local Maps = require(script.Parent.PoolMaps)

local Pools = { water = -0.6, top = 30, bed = -4.2, deep = -34 }
local C, PIECE = 6, 144
local N = PIECE / C -- 24 squares of a plan to a piece
local SUB = 4 -- the steps are cut four to a square
local S = C / SUB
local HIGH = { 12, 18, 27 }
local ARCH = { { 5.5, 3 }, { 4.5, 6 }, { 3, 9 } } -- archways 1, 2 and 3 squares wide: where the round part starts, and its radius
local TOP, BED = Pools.top, Pools.bed

type Plan = { name: string, n: number, px: number, pz: number, f: { number }, c: { number }, ribs: { { number } }, h: { number }?, room: { number }, kinds: { string }, lamps: { any } }
local plans: { Plan } = {}
local by: { [number]: Plan } = {}
local B = string.byte
local SOLID, DEEP = B("#"), B("X")
local LEVEL = { [B(".")] = 0, [B("o")] = 0, [B("+")] = 0, [B("~")] = -1.5, [B("q")] = -1.5, [B("=")] = -1.5, [B("w")] = -2.7, [B("O")] = -2.7 }
local COLUMN = { [B("o")] = true, [B("q")] = true, [B("O")] = true }
local DOOR = { [B("+")] = true, [B("=")] = true }
local LIT = { [B("a")] = 1, [B("b")] = 2, [B("c")] = 3 }
for _, m in Maps :: any do
	local n = m.size
	local p: Plan = { name = m.name, n = n, px = m.at[1], pz = m.at[2], f = table.create(n * n, 0), c = table.create(n * n, 0), ribs = m.ribs, room = table.create(n * n, 0), kinds = {}, lamps = {} }
	for x = 0, n - 1 do
		for z = 0, n - 1 do
			p.f[x * n + z + 1] = B(m.floor[z + 1], x + 1)
			p.c[x * n + z + 1] = B(m.ceiling[z + 1], x + 1)
		end
	end
	table.insert(plans, p)
	for i = 0, n / N - 1 do for j = 0, n / N - 1 do by[(p.px + i) * 1000 + p.pz + j] = p end end
end
Pools.plans = plans

local function at(p: Plan, x: number, z: number): number
	if x < 0 or z < 0 or x >= p.n or z >= p.n then return SOLID end
	return p.f[x * p.n + z + 1]
end

-- THE LIGHT.  Every room has its own, so there is always another one to walk into (tools/pools.py says which, Glow how strong):
-- day: sun through a hole in the ceiling, with no sky above it.  glow: not one lamp, only the water, lit from the bottom.  amber: the same, but wrong.
-- dim: a few warm lamps, and the rest are dead.  dark: nothing but what comes up out of the well
Pools.sun = { 4, -14, 2.4 } -- the way it falls, everywhere the same, from 14 studs above the ceiling
local APART = { day = 30, dim = 34 } -- studs between two that are on
for m, p in plans do
	local map, n = (Maps :: any)[m], p.n
	local function wet(i: number, j: number): boolean return (LEVEL[at(p, i, j)] or 0) < 0 and not DOOR[at(p, i, j)] and not COLUMN[at(p, i, j)] end
	for r, q in map.light do
		-- all the squares of the room this is a corner of
		local cells, i0, j0, i1, j1 = { { q[1], q[2] } }, n, n, 0, 0
		p.kinds[r] = q[3]
		p.room[q[1] * n + q[2] + 1] = r
		local k = 1
		while k <= #cells do
			local i, j = cells[k][1], cells[k][2]
			i0, j0, i1, j1 = math.min(i0, i), math.min(j0, j), math.max(i1, i), math.max(j1, j)
			for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local a, b = i + d[1], j + d[2]
				local f = at(p, a, b)
				if f ~= SOLID and not DOOR[f] and p.room[a * n + b + 1] == 0 then
					p.room[a * n + b + 1] = r
					table.insert(cells, { a, b })
				end
			end
			k += 1
		end
		table.sort(cells, function(a, b) return a[1] * n + a[2] < b[1] * n + b[2] end)
		local x0, z0 = p.px * PIECE, p.pz * PIECE
		local function high(i: number, j: number): number local c = p.c[i * n + j + 1] return HIGH[LIT[c] or c - 48] end
		local kind, put = q[3], p.lamps
		local function sun(x: number, z: number, y: number)
			table.insert(put, { x, z, 1, y = y, size = y < 15 and 7.5 or 9, pool = "sun" })
			table.insert(put, { x, z, 1, y = y - 3, size = 1, pool = "sky" }) -- what it throws back at the walls
		end
		local on: { { number } } = {}
		local function far(x: number, z: number, d: number): boolean
			for _, o in on do if (o[1] - x) ^ 2 + (o[2] - z) ^ 2 < d * d then return false end end
			return true
		end
		if kind == "day" and i1 - i0 < 8 and j1 - j0 < 8 then
			sun(x0 + (i0 + i1 + 1) / 2 * C, z0 + (j0 + j1 + 1) / 2 * C, high(i0 + 2, j0 + 2))
		elseif kind == "day" or kind == "dim" then
			for _, c in cells do
				local f, l = at(p, c[1], c[2]), LIT[p.c[c[1] * n + c[2] + 1]]
				if not l or COLUMN[f] or f == DEEP then continue end
				local x, z = x0 + (c[1] + 0.5) * C, z0 + (c[2] + 0.5) * C
				local lit = far(x, z, APART[kind])
				if lit then table.insert(on, { x, z }) end
				if kind == "day" then
					if lit then sun(x, z, HIGH[l]) end
				else
					table.insert(put, { x, z, lit and (#on == 3 and 2 or 1) or 0, y = HIGH[l], size = 4.5, pool = "lamp" })
				end
			end
		elseif kind == "glow" or kind == "amber" then
			local n_ = 0
			for _, c in cells do if wet(c[1], c[2]) then n_ += 1 end end
			local d = math.max(19, math.sqrt(n_ * C * C / 15)) -- never more than fifteen or so to a room
			for _, c in cells do
				-- not right against a wall: it would only light the wall
				if not wet(c[1], c[2]) then continue end
				local x, z = x0 + (c[1] + 0.5) * C, z0 + (c[2] + 0.5) * C
				if far(x, z, d) then
					table.insert(on, { x, z })
					table.insert(put, { x, z, 1, y = LEVEL[at(p, c[1], c[2])], size = 2.2, pool = kind })
				end
			end
		end
	end
	for _, q in map.suns do
		local x, z, y = (p.px * N + q[1]) * C, (p.pz * N + q[2]) * C, HIGH[LIT[p.c[q[1] * n + q[2] + 1]] or p.c[q[1] * n + q[2] + 1] - 48]
		table.insert(p.lamps, { x, z, 1, y = y, size = 7.5, pool = "sun" })
		table.insert(p.lamps, { x, z, 1, y = y - 3, size = 1, pool = "sky" })
	end
end
-- what light the room has that you stand in.  Nothing in a doorway
function Pools.light(x: number, z: number): string?
	local p = by[x // PIECE * 1000 + z // PIECE]
	return p and p.kinds[p.room[(x - p.px * PIECE) // C * p.n + (z - p.pz * PIECE) // C + 1]] or nil
end

-- is this piece of the building a pool?
function Pools.of(px: number, pz: number): Plan? return by[px * 1000 + pz] end
function Pools.wet(x: number, z: number): boolean return by[x // PIECE * 1000 + z // PIECE] ~= nil end

-- the four of them as boxes on the map
Pools.areas = {}
for _, p in plans do table.insert(Pools.areas, { p.px * PIECE, p.pz * PIECE, p.px * PIECE + p.n * C, p.pz * PIECE + p.n * C }) end

-- how high the floor is where you stand, if you stand in a pool room
function Pools.floor(x: number, z: number): number?
	local p = by[x // PIECE * 1000 + z // PIECE]
	return p and LEVEL[at(p, (x - p.px * PIECE) // C, (z - p.pz * PIECE) // C)] or nil
end

-- what is between a piece and the next one, if either is a pool: 12 squares, 1 wall, 3 a way in.  kind 1: the next one east, 2: south
function Pools.gates(px: number, pz: number, kind: number): { number }?
	local a, b = by[px * 1000 + pz], by[(px + (kind == 1 and 1 or 0)) * 1000 + pz + (kind == 2 and 1 or 0)]
	if not a and not b or a == b then return nil end
	local out = table.create(12, 1)
	local p = (a or b) :: Plan
	local edge = a and p.n - 1 or 0
	local from = kind == 1 and (pz - p.pz) * N or (px - p.px) * N
	for i = 0, 11 do
		local k = from + i * 2 + 1
		if DOOR[kind == 1 and at(p, edge, k) or at(p, k, edge)] then out[i + 1] = 3 end
	end
	return out
end

-- the middle of every way in, and which way is out
local ways: { { number } } = {}
for _, p in plans do
	local x0, z0, e = p.px * PIECE, p.pz * PIECE, p.n * C
	for k = 0, p.n - 1 do
		local m = (k + 0.5) * C
		if DOOR[at(p, 0, k)] then table.insert(ways, { x0, z0 + m, -1, 0 }) end
		if DOOR[at(p, p.n - 1, k)] then table.insert(ways, { x0 + e, z0 + m, 1, 0 }) end
		if DOOR[at(p, k, 0)] then table.insert(ways, { x0 + m, z0, 0, -1 }) end
		if DOOR[at(p, k, p.n - 1)] then table.insert(ways, { x0 + m, z0 + e, 0, 1 }) end
	end
end
Pools.ways = ways

-- a grid of numbers as the fewest boxes that will do: put(value, i0, j0, i1, j1).  0 is nothing
local function boxes(w: number, h: number, get: (number, number) -> number, put: (number, number, number, number, number) -> ())
	local used = table.create(w * h, false)
	for i = 0, w - 1 do
		for j = 0, h - 1 do
			local v = get(i, j)
			if v ~= 0 and not used[i * h + j + 1] then
				local j1 = j
				while j1 + 1 < h and not used[i * h + j1 + 2] and get(i, j1 + 1) == v do j1 += 1 end
				local i1 = i
				while i1 + 1 < w do
					local ok = true
					for q = j, j1 do if used[(i1 + 1) * h + q + 1] or get(i1 + 1, q) ~= v then ok = false break end end
					if not ok then break end
					i1 += 1
				end
				for p = i, i1 do for q = j, j1 do used[p * h + q + 1] = true end end
				put(v, i, j, i1 + 1, j1 + 1)
			end
		end
	end
end
-- which sides of a box of squares somebody could see: 1 west, 2 east, 4 north, 8 south
local function sides(i0: number, j0: number, i1: number, j1: number, seen: (number, number) -> boolean): number
	local m = 0
	for j = j0, j1 - 1 do if seen(i0 - 1, j) then m += 1 break end end
	for j = j0, j1 - 1 do if seen(i1, j) then m += 2 break end end
	for i = i0, i1 - 1 do if seen(i, j0 - 1) then m += 4 break end end
	for i = i0, i1 - 1 do if seen(i, j1) then m += 8 break end end
	return m
end

-- walls, columns and lamps of one piece: what blocks the way and the view
function Pools.walls(px: number, pz: number): ({ any }, { any }, { any })
	local p = by[px * 1000 + pz]
	local ox, oz = (px - p.px) * N, (pz - p.pz) * N
	local x0, z0 = p.px * PIECE, p.pz * PIECE
	local last = p.n * C
	local walls, pillars, lamps = {}, {}, {}
	-- just inside the yellow wallpaper
	local function edge(v: number): number return v == 0 and 0.3 or v == last and last - 0.3 or v end
	boxes(N, N, function(i, j) return at(p, ox + i, oz + j) == SOLID and 1 or 0 end, function(_, i0, j0, i1, j1)
		local m = sides(ox + i0, oz + j0, ox + i1, oz + j1, function(i, j) return at(p, i, j) ~= SOLID end)
		table.insert(walls, { x0 + edge((ox + i0) * C), z0 + edge((oz + j0) * C), x0 + edge((ox + i1) * C), z0 + edge((oz + j1) * C), kind = "tile", y0 = BED, y1 = TOP, mask = m })
	end)
	for i = ox, ox + N - 1 do
		for j = oz, oz + N - 1 do
			local f, c = at(p, i, j), p.c[i * p.n + j + 1]
			local x, z = x0 + (i + 0.5) * C, z0 + (j + 0.5) * C
			if COLUMN[f] then
				local h = HIGH[LIT[c] or c - 48]
				table.insert(pillars, { x - 1.35, z - 1.35, x + 1.35, z + 1.35, kind = "column", y0 = BED, y1 = h })
			end
			if f == DEEP and at(p, i - 1, j) ~= DEEP and at(p, i, j - 1) ~= DEEP then
				local w, d = 1, 1
				while at(p, i + w, j) == DEEP do w += 1 end
				while at(p, i, j + d) == DEEP do d += 1 end
				table.insert(lamps, { x0 + (i + w / 2) * C, z0 + (j + d / 2) * C, 1, y = Pools.deep + 1.2, size = w * C - 5, deep = true })
				-- and what gets up over the edge
				table.insert(lamps, { x0 + (i + w / 2) * C, z0 + (j + d / 2) * C, 1, y = 0.4, size = 1, pool = "well" })
			end
		end
	end
	for _, l in p.lamps do if l[1] // PIECE == px and l[2] // PIECE == pz then table.insert(lamps, l) end end
	return walls, pillars, lamps
end

-- how high the floor is, step by step: two or three steps along every edge, so you can get out of the water anywhere
local function heights(p: Plan): { number }
	if p.h then return p.h end
	local n = p.n * SUB
	local h = table.create(n * n, 99)
	local dry, next_ = {}, {}
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local l = LEVEL[at(p, i // SUB, j // SUB)]
			if l then h[i * n + j + 1] = l if l == 0 then table.insert(dry, i * n + j) end end
		end
	end
	local function ring(from: { number }, up: { [number]: number }, all: boolean): { number }
		local out = {}
		for _, k in from do
			local i, j = k // n, k % n
			for di = -1, 1 do
				for dj = -1, 1 do
					local a, b = i + di, j + dj
					if a >= 0 and b >= 0 and a < n and b < n then
						local q = a * n + b + 1
						local v = h[q]
						if v < 0 and up[v] then h[q] = up[v] table.insert(out, q - 1) end
					end
				end
			end
		end
		return out
	end
	-- from the dry floor: 0.75 down into the shallow water; 0.9 and 1.8 down into the deeper
	local one = ring(dry, { [-1.5] = -0.75, [-2.7] = -0.9 }, true)
	local first = {}
	for _, k in one do if h[k + 1] == -0.9 then table.insert(first, k) end end
	ring(first, { [-2.7] = -1.8 }, true)
	-- from the shallow to the deeper
	for i = 0, n - 1 do for j = 0, n - 1 do if h[i * n + j + 1] == -1.5 then table.insert(next_, i * n + j) end end end
	ring(next_, { [-2.7] = -2.1 }, true)
	p.h = h
	return h
end

local done: { [number]: { any } } = {}
-- floors, steps, ceilings, archways and wells of one piece.  Nothing here blocks the view
function Pools.solids(px: number, pz: number): { any }
	local key = px * 1000 + pz
	if done[key] then return done[key] end
	local p = by[key]
	local out: { any } = {}
	local ox, oz, n = (px - p.px) * N, (pz - p.pz) * N, p.n
	local x0, z0 = p.px * PIECE, p.pz * PIECE
	local h, m = heights(p), p.n * SUB
	local function deep(i: number, j: number): number return i >= 0 and j >= 0 and i < m and j < m and h[i * m + j + 1] or 99 end
	local bi, bj = ox * SUB, oz * SUB
	boxes(N * SUB, N * SUB, function(i, j) local v = h[(bi + i) * m + bj + j + 1] return v == 99 and 0 or v + 9 end, function(v, i0, j0, i1, j1)
		local y = v - 9
		table.insert(out, { x0 + (bi + i0) * S, z0 + (bj + j0) * S, x0 + (bi + i1) * S, z0 + (bj + j1) * S, kind = "floor", y0 = BED, y1 = y, mask = sides(bi + i0, bj + j0, bi + i1, bj + j1, function(i, j) return deep(i, j) < y end) })
	end)
	-- archways: which way they go, and how wide they are
	local over: { [number]: number } = {}
	for i = ox - 2, ox + N + 1 do
		for j = oz - 2, oz + N + 1 do
			if DOOR[at(p, i, j)] then
				local function open(a: number, b: number): boolean return a < 0 or b < 0 or a >= n or b >= n or at(p, a, b) ~= SOLID and not DOOR[at(p, a, b)] end
				local along = open(i, j - 1) and open(i, j + 1) -- you walk through it north and south
				local di, dj = along and 1 or 0, along and 0 or 1
				if not DOOR[at(p, i - di, j - dj)] then
					local w = 1
					while DOOR[at(p, i + di * w, j + dj * w)] do w += 1 end
					local a = ARCH[w]
					for q = 0, w - 1 do over[(i + di * q) * n + j + dj * q] = a[1] + a[2] end
					if i >= ox and j >= oz and i < ox + N and j < oz + N then
						table.insert(out, { kind = "arch", shape = "Arch" .. a[2], x = x0 + (i + (along and w / 2 or 0.5)) * C, y = a[1], z = z0 + (j + (along and 0.5 or w / 2)) * C, r = a[2], depth = C, across = not along })
					end
				end
			end
		end
	end
	for _, r in p.ribs do
		if r[1] >= ox and r[1] < ox + N and r[2] >= oz and r[2] < oz + N then
			local w = (r[3] - r[2] + 1) * C / 2
			table.insert(out, { kind = "arch", shape = "Rib" .. w, x = x0 + (r[1] + 0.5) * C, y = 12 - w, z = z0 + (r[2] + r[3] + 1) / 2 * C, r = w, depth = 1.5, across = true })
		end
	end
	local function ceil(i: number, j: number): number
		local f = at(p, i, j)
		if f == SOLID then return 0 end
		local c = p.c[i * n + j + 1]
		return over[i * n + j] or HIGH[LIT[c] or c - 48]
	end
	boxes(N, N, function(i, j)
		local v = ceil(ox + i, oz + j)
		local l = LEVEL[at(p, ox + i, oz + j)]
		return v == 0 and 0 or v + ((not l or l < -0.1) and not over[(ox + i) * n + oz + j] and 1000 or 0)
	end, function(v, i0, j0, i1, j1)
		local wet = v > 1000
		local y = v % 1000
		table.insert(out, { x0 + (ox + i0) * C, z0 + (oz + j0) * C, x0 + (ox + i1) * C, z0 + (oz + j1) * C, kind = "ceiling", y0 = y, y1 = TOP, wet = wet, light = p.kinds[p.room[(ox + i0) * n + oz + j0 + 1]], mask = sides(ox + i0, oz + j0, ox + i1, oz + j1, function(i, j) return ceil(i, j) > y end) })
	end)
	-- the light the water throws on the walls: one thin sheet along every wall that stands in the water, or two squares from it
	local function near(i: number, j: number, di: number, dj: number): boolean
		if at(p, i, j) == SOLID or DOOR[at(p, i, j)] or at(p, i - di, j - dj) ~= SOLID then return false end
		for q = 0, 2 do
			local f = at(p, i + di * q, j + dj * q)
			if f == SOLID then return false end
			if (LEVEL[f] or 0) < 0 or f == DEEP then return true end
		end
		return false
	end
	for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local di, dj = d[1], d[2]
		for a = 0, N - 1 do
			local from = -1
			for b = 0, N do
				local i, j = di ~= 0 and ox + a or ox + b, di ~= 0 and oz + b or oz + a
				local yes = b < N and near(i, j, di, dj) and (from < 0 or p.room[i * n + j + 1] == p.room[(di ~= 0 and i or ox + from) * n + (di ~= 0 and oz + from or j) + 1])
				if from >= 0 and not yes then
					local i0, j0 = di ~= 0 and ox + a or ox + from, di ~= 0 and oz + from or oz + a
					local x, z, w = x0 + i0 * C, z0 + j0 * C, (b - from) * C
					local c = p.c[i0 * n + j0 + 1]
					local q = { kind = "ripple", y0 = Pools.water, y1 = math.min(HIGH[LIT[c] or c - 48], 11), di = di, dj = dj, light = p.kinds[p.room[i0 * n + j0 + 1]] } :: any
					if di ~= 0 then local e = di > 0 and x or x + C q[1], q[2], q[3], q[4] = math.min(e, e + di * 0.06), z, math.max(e, e + di * 0.06), z + w
					else local e = dj > 0 and z or z + C q[1], q[2], q[3], q[4] = x, math.min(e, e + dj * 0.06), x + w, math.max(e, e + dj * 0.06) end
					table.insert(out, q)
					from = -1
				end
				if from < 0 and b < N and near(i, j, di, dj) then from = b end
			end
		end
	end
	-- wells: a low wall round a hole that goes down and down
	for i = ox, ox + N - 1 do
		for j = oz, oz + N - 1 do
			if at(p, i, j) == DEEP and at(p, i - 1, j) ~= DEEP and at(p, i, j - 1) ~= DEEP then
				local w, d = 1, 1
				while at(p, i + w, j) == DEEP do w += 1 end
				while at(p, i, j + d) == DEEP do d += 1 end
				local a, b, c, e = x0 + i * C, z0 + j * C, x0 + (i + w) * C, z0 + (j + d) * C
				local y = LEVEL[at(p, i - 1, j)] == 0 and 2.7 or 1.2
				local T = 0.75
				for _, q in { { a, b, c, b + T }, { a, e - T, c, e }, { a, b + T, a + T, e - T }, { c - T, b + T, c, e - T } } do
					table.insert(out, { q[1], q[2], q[3], q[4], kind = "rim", y0 = Pools.deep, y1 = y, mask = 15 })
				end
				table.insert(out, { a, b, c, e, kind = "bottom", y0 = Pools.deep - 1, y1 = Pools.deep, mask = 0 })
			end
		end
	end
	done[key] = out
	return out
end

-- where the water goes: x0, y0, z0, x1, y1, z1
function Pools.fill(): { { number } }
	local out = {}
	for _, p in plans do
		local x0, z0, e = p.px * PIECE, p.pz * PIECE, p.n * C
		table.insert(out, { x0 + 1, -8, z0 + 1, x0 + e - 1, Pools.water, z0 + e - 1 })
		for i = 0, p.n - 1 do
			for j = 0, p.n - 1 do
				if at(p, i, j) == DEEP and at(p, i - 1, j) ~= DEEP and at(p, i, j - 1) ~= DEEP then
					local w, d = 1, 1
					while at(p, i + w, j) == DEEP do w += 1 end
					while at(p, i, j + d) == DEEP do d += 1 end
					table.insert(out, { x0 + i * C, Pools.deep, z0 + j * C, x0 + (i + w) * C, -8, z0 + (j + d) * C })
				end
			end
		end
	end
	return out
end

return Pools
