-- Level 1, the "Habitable Zone", as the Backrooms wiki describes it, generated from a fixed seed (the same layout
-- every server, so what the Pacer learns stays true). Pure Luau: the server builds the parts from it, and the
-- local tests run the AI on it.
--
-- A chimera of an underground parking garage and an abandoned warehouse: grey concrete floors and walls, huge
-- concrete pillars, wide open spaces cut up by randomly segmented hallways, metal shelving and wooden crates, pipes
-- along the ceiling leaking into puddles, fluorescent lights that flicker and black out, and metal doors under
-- exit signs that lead into the Corridors: narrow, dim, white concrete passages and small rooms.
-- Zones, by region of a ROOMS x ROOMS lattice (each region PITCH cells across):
--   garage     a lattice of huge pillars, some of them joined by stretches of wall
--   warehouse  rows of metal shelving with aisles between, stacks of crates, a sparser lattice of pillars
--   corridors  walled off; narrow passages and small rooms with lockers, reached through exit doors
-- and long segmented hallways run through the open zones. Lockers stand against walls: a wanderer can hide in one;
-- the Pacer can't see in, but it can pull one open.
--
-- Tiles: 0 wall, 1 floor, 2 pillar, 3 shelf, 4 cabinet (a locker), 5 crates. Only floor is walkable; everything
-- else blocks sight.

local Level = {}

Level.WALL, Level.FLOOR, Level.PILLAR, Level.SHELF, Level.CABINET, Level.CRATES = 0, 1, 2, 3, 4, 5
Level.GARAGE, Level.WAREHOUSE, Level.CORRIDORS = 1, 2, 3
Level.ZONE_NAMES = { "garage", "warehouse", "corridors" }

local function rng(seed: number)
	local s = seed % 2147483646 + 1
	local r = {}
	function r.next(): number
		s = (s * 48271) % 2147483647
		return (s - 1) / 2147483646
	end
	function r.int(a: number, b: number): number
		return a + math.floor(r.next() * (b - a + 1))
	end
	function r.chance(p: number): boolean
		return r.next() < p
	end
	function r.shuffle(t: { any })
		for i = #t, 2, -1 do
			local j = r.int(1, i)
			t[i], t[j] = t[j], t[i]
		end
	end
	return r
end
Level.rng = rng

export type Cabinet = { idx: number, x: number, z: number, fx: number, fz: number, front: number, room: number }

local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
-- the eight cells round a cell, in order, so that each is 4-adjacent to the next
local RING = { { 1, 0 }, { 1, 1 }, { 0, 1 }, { -1, 1 }, { -1, 0 }, { -1, -1 }, { 0, -1 }, { 1, -1 } }

function Level.generate(seed: number, C: any): any
	local R = rng(seed)
	local N = C.ROOMS
	local P = 7 -- region pitch in cells
	local W = N * P + 1
	local H = W
	local GARAGE, WAREHOUSE, CORRIDORS = Level.GARAGE, Level.WAREHOUSE, Level.CORRIDORS
	local tiles = table.create(W * H, 1)
	local zone = table.create(W * H, GARAGE)
	local function idx(x: number, z: number): number
		return z * W + x + 1
	end
	local function inside(x: number, z: number): boolean
		return x > 0 and z > 0 and x < W - 1 and z < H - 1
	end
	local function set(x: number, z: number, v: number)
		if inside(x, z) then
			tiles[idx(x, z)] = v
		end
	end
	local function get(x: number, z: number): number
		if x < 0 or z < 0 or x >= W or z >= H then
			return 0
		end
		return tiles[idx(x, z)]
	end
	local function zoneAt(x: number, z: number): number
		if x < 0 or z < 0 or x >= W or z >= H then
			return 0
		end
		return zone[idx(x, z)]
	end
	local function regionOf(x: number, z: number): (number, number)
		return math.min(N - 1, x // P), math.min(N - 1, z // P)
	end
	for x = 0, W - 1 do
		tiles[idx(x, 0)], tiles[idx(x, H - 1)] = 0, 0
	end
	for z = 0, H - 1 do
		tiles[idx(0, z)], tiles[idx(W - 1, z)] = 0, 0
	end

	-- -------------------------------------------------------------------------------------- zones
	-- each region takes the zone of the nearest of a dozen seed points, so the zones come in irregular patches
	local plan = { GARAGE, GARAGE, GARAGE, GARAGE, GARAGE, WAREHOUSE, WAREHOUSE, WAREHOUSE, CORRIDORS, CORRIDORS,
		CORRIDORS, CORRIDORS }
	local seeds = {}
	for _, zn in plan do
		table.insert(seeds, { x = R.next() * N, z = R.next() * N, zone = zn, alongX = R.chance(0.5) })
	end
	local rooms = {}
	for j = 0, N - 1 do
		for i = 0, N - 1 do
			local best, bd = seeds[1], math.huge
			for _, s in seeds do
				-- the Corridors' seeds reach less far: they should be pockets, not half the level
				local d = ((i + 0.5 - s.x) ^ 2 + (j + 0.5 - s.z) ^ 2) * (if s.zone == CORRIDORS then 1.9 else 1)
				if d < bd then
					best, bd = s, d
				end
			end
			table.insert(rooms, { i = i, j = j, x0 = i * P, z0 = j * P, zone = best.zone, alongX = best.alongX,
				kind = Level.ZONE_NAMES[best.zone] })
		end
	end
	local function room(i: number, j: number): any
		if i < 0 or j < 0 or i >= N or j >= N then
			return nil
		end
		return rooms[j * N + i + 1]
	end
	for x = 0, W - 1 do
		for z = 0, H - 1 do
			local i, j = regionOf(x, z)
			zone[idx(x, z)] = room(i, j).zone
		end
	end

	-- -------------------------------------------------------------------------------------- the Corridors
	-- walled-off sectors: each region gets a small room (most do) round its centre, passages join neighbouring
	-- regions (a spanning tree, then some loops), and exit doors lead out into the open zones
	local function carve(x: number, z: number)
		set(x, z, 1)
	end
	local function carveLine(ax: number, az: number, bx: number, bz: number)
		local dx, dz = if bx > ax then 1 elseif bx < ax then -1 else 0, if bz > az then 1 elseif bz < az then -1 else 0
		local x, z = ax, az
		carve(x, z)
		while x ~= bx or z ~= bz do
			if x ~= bx then
				x += dx
			else
				z += dz
			end
			carve(x, z)
		end
	end
	local doors = {}
	local sectorOf: { [number]: number } = {}
	for _, r in rooms do
		if r.zone == CORRIDORS then
			for x = r.x0, r.x0 + P - 1 do
				for z = r.z0, r.z0 + P - 1 do
					set(x, z, 0)
				end
			end
		end
	end
	local sectors = {}
	for _, r in rooms do
		if r.zone == CORRIDORS and not sectorOf[r.j * N + r.i + 1] then
			-- this region's sector: every corridor region connected to it
			local list = { r }
			local key = r.j * N + r.i + 1
			sectorOf[key] = #sectors + 1
			local head = 1
			while head <= #list do
				local a = list[head]
				head += 1
				for _, d in DIRS do
					local b = room(a.i + d[1], a.j + d[2])
					if b and b.zone == CORRIDORS and not sectorOf[b.j * N + b.i + 1] then
						sectorOf[b.j * N + b.i + 1] = #sectors + 1
						table.insert(list, b)
					end
				end
			end
			table.insert(sectors, list)
		end
	end
	for _, list in sectors do
		for _, r in list do
			local cx, cz = r.x0 + 3, r.z0 + 3
			r.cx, r.cz = cx, cz
			carve(cx, cz)
			if R.chance(0.8) then
				local w, h = R.int(3, 5), R.int(3, 5)
				local rx, rz = r.x0 + 1 + R.int(0, 5 - w), r.z0 + 1 + R.int(0, 5 - h)
				for x = rx, rx + w - 1 do
					for z = rz, rz + h - 1 do
						carve(x, z)
					end
				end
				r.box = { rx, rz, rx + w - 1, rz + h - 1 }
				carveLine(cx, cz, rx + w // 2, rz + h // 2)
			end
		end
		-- passages: a randomised depth-first tree over the sector's regions, then loops
		local linked: { [string]: boolean } = {}
		local function link(a: any, b: any)
			local k = if a.i + a.j * N < b.i + b.j * N then `{a.i},{a.j},{b.i},{b.j}` else `{b.i},{b.j},{a.i},{a.j}`
			if linked[k] then
				return
			end
			linked[k] = true
			if a.i ~= b.i then -- across x, with a jog along z on the way
				local zr = a.cz + R.int(-2, 2)
				local mx = (if b.i > a.i then a.x0 + P else a.x0) + R.int(-1, 0)
				carveLine(a.cx, a.cz, a.cx, zr)
				carveLine(a.cx, zr, mx, zr)
				carveLine(mx, zr, mx, b.cz)
				carveLine(mx, b.cz, b.cx, b.cz)
			else
				local xr = a.cx + R.int(-2, 2)
				local mz = (if b.j > a.j then a.z0 + P else a.z0) + R.int(-1, 0)
				carveLine(a.cx, a.cz, xr, a.cz)
				carveLine(xr, a.cz, xr, mz)
				carveLine(xr, mz, b.cx, mz)
				carveLine(b.cx, mz, b.cx, b.cz)
			end
		end
		local seen: { [any]: boolean } = { [list[1]] = true }
		local stack = { list[1] }
		while #stack > 0 do
			local a = stack[#stack]
			local opts = {}
			for _, d in DIRS do
				local b = room(a.i + d[1], a.j + d[2])
				if b and b.zone == CORRIDORS and not seen[b] then
					table.insert(opts, b)
				end
			end
			if #opts == 0 then
				table.remove(stack)
			else
				local b = opts[R.int(1, #opts)]
				seen[b] = true
				link(a, b)
				table.insert(stack, b)
			end
		end
		for _, a in list do
			for _, d in { { 1, 0 }, { 0, 1 } } do
				local b = room(a.i + d[1], a.j + d[2])
				if b and b.zone == CORRIDORS and R.chance(0.3) then
					link(a, b)
				end
			end
		end
		-- exit doors: where the sector meets the open zones; at least two, one per four regions or so
		local exits = {}
		for _, a in list do
			for _, d in DIRS do
				local b = room(a.i + d[1], a.j + d[2])
				if b and b.zone ~= CORRIDORS then
					table.insert(exits, { a, d })
				end
			end
		end
		R.shuffle(exits)
		local want = math.max(2, math.ceil(#list / 3))
		local used: { [any]: boolean } = {}
		local made = 0
		for _, e in exits do
			if made >= want then
				break
			end
			local a, d = e[1], e[2]
			if not used[a] or made + (#exits - made) <= want then
				used[a] = true
				made += 1
				-- out from the centre along a jogged line to the region's edge: the door is the edge cell
				local o = R.int(-2, 2)
				local dx, dz
				if d[1] ~= 0 then
					dx = if d[1] > 0 then a.x0 + P - 1 else a.x0
					carveLine(a.cx, a.cz, a.cx, a.cz + o)
					carveLine(a.cx, a.cz + o, dx, a.cz + o)
					dz = a.cz + o
				else
					dz = if d[2] > 0 then a.z0 + P - 1 else a.z0
					carveLine(a.cx, a.cz, a.cx + o, a.cz)
					carveLine(a.cx + o, a.cz, a.cx + o, dz)
					dx = a.cx + o
				end
				table.insert(doors, { x = dx, z = dz, dx = d[1], dz = d[2] })
			end
		end
	end

	-- -------------------------------------------------------------------------------------- the open zones
	local function open(x: number, z: number): boolean
		local zn = zoneAt(x, z)
		return inside(x, z) and (zn == GARAGE or zn == WAREHOUSE)
	end
	-- the pillar lattice: every 4 cells in the garage, every 8 in the warehouse
	local pillars: { [number]: boolean } = {}
	for x = 2, W - 2, 4 do
		for z = 2, H - 2, 4 do
			local zn = zoneAt(x, z)
			if open(x, z) and (zn == GARAGE or (x % 8 == 2 and z % 8 == 2)) then
				set(x, z, 2)
				pillars[idx(x, z)] = true
			end
		end
	end
	-- stretches of wall between garage pillars, one span or a run of them
	for x = 2, W - 2, 4 do
		for z = 2, H - 2, 4 do
			if pillars[idx(x, z)] and zoneAt(x, z) == GARAGE then
				for _, d in { { 1, 0 }, { 0, 1 } } do
					if R.chance(0.17) then
						local spans = if R.chance(0.3) then 2 else 1
						local px, pz = x, z
						for _ = 1, spans do
							local qx, qz = px + d[1] * 4, pz + d[2] * 4
							if not pillars[idx(qx, qz)] or zoneAt(qx, qz) ~= GARAGE then
								break
							end
							for k = 1, 3 do
								set(px + d[1] * k, pz + d[2] * k, 0)
							end
							px, pz = qx, qz
						end
					end
				end
			end
		end
	end
	-- warehouse shelving: rows one cell deep with two-cell aisles, broken into runs, some stacked with crates
	local rowShift = {}
	for k = 0, W do
		rowShift[k] = R.int(0, 8)
	end
	for x = 1, W - 2 do
		for z = 1, H - 2 do
			if zoneAt(x, z) == WAREHOUSE and get(x, z) == 1 then
				local i, j = regionOf(x, z)
				local alongX = room(i, j).alongX
				local a, b = if alongX then x else z, if alongX then z else x -- along the row, across the rows
				if b % 3 == 0 and (a + rowShift[b]) % 9 < 6 then
					local nearPillar = false
					for _, d in DIRS do
						if pillars[idx(x + d[1], z + d[2])] then
							nearPillar = true
						end
					end
					if not nearPillar then
						set(x, z, if R.chance(0.14) then 5 else 3)
					end
				end
			end
		end
	end

	-- -------------------------------------------------------------------------------------- segmented hallways
	-- long, two cells wide, between pillar rows; their walls come in stretches with gaps
	local halls = {}
	for _ = 1, 4 do
		local alongX = R.chance(0.5)
		local line = 4 * R.int(1, (W - 6) // 4) - 1 -- the first of its two rows: never on a pillar row
		local from = R.int(1, W // 3)
		local to = math.min(W - 2, from + R.int(W // 2, W - 4))
		table.insert(halls, { alongX = alongX, line = line, from = from, to = to })
		local function at(a: number, b: number): (number, number)
			if alongX then
				return a, b
			end
			return b, a
		end
		local wallOn = { R.chance(0.5), R.chance(0.5) }
		local runLeft = { R.int(2, 8), R.int(2, 8) }
		for a = from, to do
			local x0, z0 = at(a, line)
			local x1, z1 = at(a, line + 1)
			if open(x0, z0) and open(x1, z1) then
				set(x0, z0, 1)
				set(x1, z1, 1)
				for s, b in { line - 1, line + 2 } do
					runLeft[s] -= 1
					if runLeft[s] <= 0 then
						wallOn[s] = not wallOn[s]
						runLeft[s] = if wallOn[s] then R.int(4, 10) else R.int(1, 3)
					end
					local wx, wz = at(a, b)
					if wallOn[s] and open(wx, wz) then
						set(wx, wz, 0)
					end
				end
			end
		end
	end

	-- every door opens onto clear floor
	for _, d in doors do
		for k = 1, 2 do
			local x, z = d.x + d.dx * k, d.z + d.dz * k
			if open(x, z) then
				set(x, z, 1)
				pillars[idx(x, z)] = nil
			end
		end
	end

	-- -------------------------------------------------------------------------------------- loose crates
	-- blocking a cell is safe if the floor round it stays joined up without it (so nothing gets cut off)
	local function safeToBlock(x: number, z: number): boolean
		-- the floor cells in the ring round it, in runs; each run that touches one of its four sides is a way in.
		-- More than one way in, and blocking it might split the level.
		local f, start = {}, nil
		for k = 1, 8 do
			local o = RING[k]
			f[k] = get(x + o[1], z + o[2]) == 1
			if not f[k] then
				start = k
			end
		end
		if not start then
			return true
		end
		local ways, inRun, side = 0, false, false
		for s = 1, 8 do
			local k = (start + s - 1) % 8 + 1
			if f[k] then
				if not inRun then
					inRun, side = true, false
				end
				if k % 2 == 1 then
					side = true
				end
			else
				if inRun and side then
					ways += 1
				end
				inRun = false
			end
		end
		return ways <= 1
	end
	for x = 1, W - 2 do
		for z = 1, H - 2 do
			if get(x, z) == 1 and open(x, z) then
				local p = if zoneAt(x, z) == WAREHOUSE then 0.04 else 0.012
				if R.chance(p) and safeToBlock(x, z) then
					set(x, z, 5)
				end
			end
		end
	end

	-- -------------------------------------------------------------------------------------- cleanup
	-- keep the biggest connected stretch of floor; anything cut off from it becomes wall
	local comp: { [number]: number } = {}
	local best, bestN = 0, 0
	local cid = 0
	for c = 1, W * H do
		if tiles[c] == 1 and not comp[c] then
			cid += 1
			local q = { c }
			comp[c] = cid
			local head = 1
			while head <= #q do
				local e = q[head]
				head += 1
				local x, z = (e - 1) % W, (e - 1) // W
				for _, d in DIRS do
					local nx, nz = x + d[1], z + d[2]
					if get(nx, nz) == 1 then
						local n = idx(nx, nz)
						if not comp[n] then
							comp[n] = cid
							table.insert(q, n)
						end
					end
				end
			end
			if #q > bestN then
				best, bestN = cid, #q
			end
		end
	end
	for c = 1, W * H do
		if tiles[c] == 1 and comp[c] ~= best then
			tiles[c] = 0
		end
	end
	local keptDoors = {}
	for _, d in doors do
		if get(d.x, d.z) == 1 and get(d.x + d.dx, d.z + d.dz) == 1 then
			table.insert(keptDoors, d)
		end
	end
	doors = keptDoors
	local doorNear: { [number]: boolean } = {}
	for _, d in doors do
		for dx = -1, 1 do
			for dz = -1, 1 do
				doorNear[idx(d.x + dx, d.z + dz)] = true
				doorNear[idx(d.x + d.dx + dx, d.z + d.dz + dz)] = true
			end
		end
	end

	-- -------------------------------------------------------------------------------------- lockers
	-- against a wall, facing out onto floor; mostly in the Corridors' rooms, a few along the open zones' walls
	local cabinets: { Cabinet } = {}
	local fronts: { [number]: boolean } = {}
	local spots = {}
	for x = 1, W - 2 do
		for z = 1, H - 2 do
			if get(x, z) == 1 and not doorNear[idx(x, z)] then
				for _, d in DIRS do
					local fx, fz = d[1], d[2]
					if get(x - fx, z - fz) == 0 and get(x + fx, z + fz) == 1 then
						table.insert(spots, { x, z, fx, fz })
					end
				end
			end
		end
	end
	R.shuffle(spots)
	local inRoom = function(x: number, z: number): boolean
		local i, j = regionOf(x, z)
		local b = room(i, j).box
		return b ~= nil and x >= b[1] and x <= b[3] and z >= b[2] and z <= b[4]
	end
	for _, s in spots do
		local x, z, fx, fz = s[1], s[2], s[3], s[4]
		local zn = zoneAt(x, z)
		local p = if zn == CORRIDORS then (if inRoom(x, z) then 0.32 else 0.05) elseif zn == WAREHOUSE then 0.05 else 0.03
		if #cabinets < 110 and get(x, z) == 1 and not fronts[idx(x, z)] and get(x + fx, z + fz) == 1
			and R.chance(p) and safeToBlock(x, z) then
			set(x, z, 4)
			fronts[idx(x + fx, z + fz)] = true
			local i, j = regionOf(x, z)
			table.insert(cabinets, {
				idx = idx(x, z), x = x, z = z, fx = fx, fz = fz, front = idx(x + fx, z + fz), room = j * N + i + 1,
			})
		end
	end

	-- -------------------------------------------------------------------------------------- lights
	-- fluorescent tubes between the pillars in the open zones; in the Corridors, dimmer, and more of them dead
	local lights = {}
	for x = 1, W - 2 do
		for z = 1, H - 2 do
			if get(x, z) == 1 then
				local zn = zoneAt(x, z)
				local here = if zn == CORRIDORS then (x + 2 * z) % 5 == 0 else x % 4 == 0 and z % 4 == 0
				if here then
					local r = R.next()
					local dead, flick = if zn == CORRIDORS then 0.25 else 0.1, 0.12
					table.insert(lights, {
						x = x, z = z, zone = zn,
						state = if r < dead then "dead" elseif r < dead + flick then "flicker" else "on",
						alongX = if zn == CORRIDORS then get(x + 1, z) == 1 or get(x - 1, z) == 1 else room(regionOf(x, z)).alongX,
					})
				end
			end
		end
	end

	-- -------------------------------------------------------------------------------------- pipes and leaks
	-- runs of pipe under the ceiling, along cell lines; where they leak, puddles
	local pipes = {}
	for _ = 1, 16 do
		local alongX = R.chance(0.5)
		local line = R.int(2, W - 3)
		local from = R.int(1, W - 20)
		local to = math.min(W - 2, from + R.int(12, 50))
		table.insert(pipes, { alongX = alongX, line = line, from = from, to = to, n = R.int(1, 3), drips = {} })
	end
	local puddles = {}
	for _, p in pipes do
		for _ = 1, R.int(1, 3) do
			local a = R.int(p.from, p.to)
			local x, z = if p.alongX then a else p.line, if p.alongX then p.line else a
			if get(x, z) == 1 then
				table.insert(p.drips, a)
				table.insert(puddles, { x = x, z = z, r = 1.5 + R.next() * 2.5, drip = true })
			end
		end
	end
	for _ = 1, 50 do
		local x, z = R.int(1, W - 2), R.int(1, H - 2)
		if get(x, z) == 1 and zoneAt(x, z) ~= CORRIDORS then
			table.insert(puddles, { x = x, z = z, r = 1 + R.next() * 2.5, drip = false })
		end
	end

	-- -------------------------------------------------------------------------------------- spawns
	-- one per region: the open cell nearest its centre
	local spawns = {}
	for _, r in rooms do
		local best2, bd = nil, math.huge
		for x = r.x0 + 1, r.x0 + P - 2 do
			for z = r.z0 + 1, r.z0 + P - 2 do
				if get(x, z) == 1 and get(x + 1, z) == 1 and get(x - 1, z) == 1 and get(x, z + 1) == 1
					and get(x, z - 1) == 1 then
					local d = (x - r.x0 - 3) ^ 2 + (z - r.z0 - 3) ^ 2
					if d < bd then
						best2, bd = { x = x, z = z }, d
					end
				end
			end
		end
		if best2 then
			table.insert(spawns, best2)
		end
	end

	return {
		W = W, H = H, cell = C.CELL, pitch = P, rooms = rooms, tiles = tiles, zone = zone, cabinets = cabinets,
		lights = lights, spawns = spawns, doors = doors, halls = halls, pipes = pipes, puddles = puddles, seed = seed,
	}
end

return Level
