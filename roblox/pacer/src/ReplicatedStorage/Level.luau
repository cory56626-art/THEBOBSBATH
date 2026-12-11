-- Level 0, "The Lobby", as the Backrooms wiki describes it, generated from a fixed seed (the same layout every
-- server, so what the Pacer learns stays true). Pure Luau: the server builds the parts from it, and the local tests
-- run the AI on it.
--
-- An endless maze of empty office rooms: mono-yellow wallpaper, old moist carpet, a drop ceiling of stained tiles
-- with fluorescent troffers humming at full buzz. The rooms are "randomly segmented": walls at odd intervals,
-- doorways with no doors, partial walls, wall stubs standing on their own, dead ends. Three kinds of place, by
-- region of a ROOMS x ROOMS lattice (each region PITCH cells across):
--   lobby    the classic: rooms of every size cut up by walls with one to three doorways each
--   pillars  big open rooms held up by square pillars, their walls mostly gaps
--   halls    long narrow hallways, branching and dead-ending
-- A few regions are dark: most of their lights are dead. Closets stand against the walls (most at the end of dead
-- ends and in nooks): a wanderer can hide in one; the Pacer can't see in, but it can pull one open.
--
-- Walls run along even rows and columns, rooms take the odd ones, so a later wall can never block an earlier
-- doorway. The server draws each wall cell as a thin wall down its middle.
-- Tiles: 0 wall, 1 floor, 2 pillar, 4 closet (a "cabinet" to the AI). Only floor is walkable; everything else blocks
-- sight. (3 and 5 were Level 1's shelves and crates; unused here.)

local Level = {}

Level.WALL, Level.FLOOR, Level.PILLAR, Level.SHELF, Level.CABINET, Level.CRATES = 0, 1, 2, 3, 4, 5
Level.LOBBY, Level.PILLARS, Level.HALLS = 1, 2, 3
Level.ZONE_NAMES = { "lobby", "pillars", "halls" }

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
	local W = N * P -- odd: the outer walls sit on rows 0 and W - 1, both even
	local H = W
	local LOBBY, PILLARS, HALLS = Level.LOBBY, Level.PILLARS, Level.HALLS
	local tiles = table.create(W * H, 1)
	local zone = table.create(W * H, LOBBY)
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
	-- each region takes the kind of the nearest of a dozen seed points, so they come in irregular patches
	local plan = { LOBBY, LOBBY, LOBBY, LOBBY, LOBBY, LOBBY, LOBBY, PILLARS, PILLARS, PILLARS, HALLS, HALLS, HALLS }
	local seeds = {}
	for _, zn in plan do
		table.insert(seeds, { x = R.next() * N, z = R.next() * N, zone = zn, alongX = R.chance(0.5) })
	end
	local rooms = {}
	for j = 0, N - 1 do
		for i = 0, N - 1 do
			local best, bd = seeds[1], math.huge
			for _, s in seeds do
				local d = ((i + 0.5 - s.x) ^ 2 + (j + 0.5 - s.z) ^ 2) * (if s.zone == LOBBY then 0.8 else 1)
				if d < bd then
					best, bd = s, d
				end
			end
			table.insert(rooms, { i = i, j = j, x0 = i * P, z0 = j * P, zone = best.zone, alongX = best.alongX,
				kind = Level.ZONE_NAMES[best.zone], dark = false })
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
	-- the dark patches: a few regions and the ones round them, where the lights have mostly died
	for _ = 1, 3 do
		local ci, cj = R.int(1, N - 2), R.int(1, N - 2)
		for _, r in rooms do
			if math.abs(r.i - ci) + math.abs(r.j - cj) <= (if R.chance(0.5) then 1 else 0) + 1 and R.chance(0.8) then
				r.dark = true
			end
		end
	end

	-- -------------------------------------------------------------------------------------- the rooms
	-- recursive division: split a room with a wall (on an even line) that has doorways in it (on odd cells), then
	-- split each side, until the rooms are the size this kind of place has
	local function doorways(len: number, zn: number): { [number]: boolean }
		-- which of a wall's cells (0-based along it, even offsets only: those are odd cells) are left open
		local open = {}
		local slots = len // 2 + 1
		if zn == PILLARS then
			-- mostly gaps: a stretch of wall here and there
			for k = 0, slots - 1 do
				if R.chance(0.6) then
					open[k * 2] = true
				end
			end
			if R.chance(0.35) then
				return open
			end
		end
		local n = if zn == HALLS then (if R.chance(0.08) then 2 else 1) else 1 + (if R.chance(0.45) then 1 else 0)
			+ (if len > 12 and R.chance(0.4) then 1 else 0)
		for _ = 1, n do
			local k = R.int(0, slots - 1) * 2
			open[k] = true
			-- a wide opening now and then (three cells)
			if zn == LOBBY and R.chance(0.18) and k + 2 < len then
				open[k + 1], open[k + 2] = true, true
			end
		end
		-- a partial wall: open from one end
		if zn == LOBBY and len > 6 and R.chance(0.12) then
			local from = R.int(len // 3, len - 1)
			if R.chance(0.5) then
				for k = from, len - 1 do
					open[k] = true
				end
			else
				for k = 0, len - 1 - from do
					open[k] = true
				end
			end
		end
		return open
	end
	local stack = { { 1, 1, W - 2, H - 2 } }
	while #stack > 0 do
		local r = table.remove(stack) :: { number }
		local x0, z0, x1, z1 = r[1], r[2], r[3], r[4]
		local w, h = x1 - x0 + 1, z1 - z0 + 1
		local zn = zoneAt((x0 + x1) // 2, (z0 + z1) // 2)
		local stop = if zn == HALLS then (if R.chance(0.15) then 3 else 1) elseif zn == PILLARS then R.int(9, 19)
			else R.int(3, 9)
		if (w <= stop and h <= stop) or (w < 3 and h < 3) then
			continue
		end
		-- a big room now and then in the lobby
		if zn == LOBBY and w * h <= 80 and w > 2 and h > 2 and R.chance(0.14) then
			continue
		end
		local vertical
		if w < 3 then
			vertical = false
		elseif h < 3 then
			vertical = true
		elseif w > h * 1.3 then
			vertical = true
		elseif h > w * 1.3 then
			vertical = false
		else
			vertical = R.chance(0.5)
		end
		if vertical then
			local wx = x0 + 1 + 2 * R.int(0, (w - 3) // 2)
			local open = doorways(h, zn)
			for z = z0, z1 do
				set(wx, z, if open[z - z0] then 1 else 0)
			end
			table.insert(stack, { x0, z0, wx - 1, z1 })
			table.insert(stack, { wx + 1, z0, x1, z1 })
		else
			local wz = z0 + 1 + 2 * R.int(0, (h - 3) // 2)
			local open = doorways(w, zn)
			for x = x0, x1 do
				set(x, wz, if open[x - x0] then 1 else 0)
			end
			table.insert(stack, { x0, z0, x1, wz - 1 })
			table.insert(stack, { x0, wz + 1, x1, z1 })
		end
	end

	-- -------------------------------------------------------------------------------------- long hallways
	-- a few straight hallways that run on and on through the lobby, doorways off them every so often
	local halls = {}
	for _ = 1, 3 do
		local alongX = R.chance(0.5)
		local line = 2 * R.int(1, (W - 3) // 2) + 1 -- odd
		local from = 2 * R.int(0, W // 6) + 1
		local to = math.min(W - 2, from + 2 * R.int(W // 4, W // 2 - 2))
		table.insert(halls, { alongX = alongX, line = line, from = from, to = to })
		local function at(a: number, b: number): (number, number)
			if alongX then
				return a, b
			end
			return b, a
		end
		for a = from, to do
			local x, z = at(a, line)
			set(x, z, 1)
			for _, b in { line - 1, line + 1 } do
				local wx, wz = at(a, b)
				-- the side walls, with a doorway on about one odd cell in five
				if a % 2 == 1 and R.chance(0.2) then
					set(wx, wz, 1)
				elseif zoneAt(wx, wz) ~= PILLARS then
					set(wx, wz, 0)
				end
			end
		end
	end

	-- -------------------------------------------------------------------------------------- loose walls
	-- knock out a few straight bits of wall (loops, odd openings), and stand a few stubs of wall in big rooms
	for x = 1, W - 2 do
		for z = 1, H - 2 do
			if get(x, z) == 0 then
				local ew = get(x - 1, z) == 1 and get(x + 1, z) == 1 and get(x, z - 1) == 0 and get(x, z + 1) == 0
				local ns = get(x, z - 1) == 1 and get(x, z + 1) == 1 and get(x - 1, z) == 0 and get(x + 1, z) == 0
				if (ew or ns) and R.chance(if zoneAt(x, z) == HALLS then 0.03 else 0.07) then
					set(x, z, 1)
				end
			end
		end
	end
	local function allFloorAround(x: number, z: number, r: number): boolean
		for dx = -r, r do
			for dz = -r, r do
				if get(x + dx, z + dz) ~= 1 then
					return false
				end
			end
		end
		return true
	end
	for _ = 1, 140 do
		local x, z = 2 * R.int(1, (W - 3) // 2), 2 * R.int(1, (H - 3) // 2)
		if zoneAt(x, z) == LOBBY and allFloorAround(x, z, 2) then
			local alongX = R.chance(0.5)
			local len = R.int(1, 3)
			for k = 0, len - 1 do
				local sx, sz = if alongX then x + k else x, if alongX then z else z + k
				if allFloorAround(sx, sz, 1) or k == 0 then
					set(sx, sz, 0)
				end
			end
		end
	end
	-- pillar rooms: square pillars on a lattice wherever there's room round them
	for x = 3, W - 4, 4 do
		for z = 3, H - 4, 4 do
			if zoneAt(x, z) == PILLARS and allFloorAround(x, z, 1) then
				set(x, z, 2)
			end
		end
	end

	-- -------------------------------------------------------------------------------------- one level
	-- join anything cut off: open the wall between it and the rest (never just delete it)
	local function components(): ({ [number]: number }, number, number)
		local comp: { [number]: number } = {}
		local best, bestN, cid = 0, 0, 0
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
		return comp, best, cid
	end
	for _ = 1, 200 do
		local comp, best, count = components()
		if count <= 1 then
			break
		end
		-- every wall cell that has the main stretch on one side and another stretch straight across
		local joined: { [number]: boolean } = {}
		for x = 1, W - 2 do
			for z = 1, H - 2 do
				if get(x, z) == 0 then
					for _, d in { { 1, 0 }, { 0, 1 } } do
						local a = comp[idx(x - d[1], z - d[2])]
						local b = comp[idx(x + d[1], z + d[2])]
						if a and b and a ~= b and (a == best or b == best) then
							local other = if a == best then b else a
							if not joined[other] then
								joined[other] = true
								set(x, z, 1)
							end
						end
					end
				end
			end
		end
		if next(joined) == nil then
			-- nothing joins straight across: give up on what's left
			for c = 1, W * H do
				if tiles[c] == 1 and comp[c] ~= best then
					tiles[c] = 0
				end
			end
			break
		end
	end

	-- -------------------------------------------------------------------------------------- closets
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
	-- against a wall, facing out onto floor: most at the end of dead ends and in nooks, a few along flat walls
	local cabinets: { Cabinet } = {}
	local perRegion: { [number]: number } = {}
	local spots = {}
	for x = 1, W - 2 do
		for z = 1, H - 2 do
			if get(x, z) == 1 then
				for _, d in DIRS do
					local fx, fz = d[1], d[2]
					if get(x - fx, z - fz) == 0 and get(x + fx, z + fz) == 1 then
						local sides = (if get(x + fz, z + fx) ~= 1 then 1 else 0) + (if get(x - fz, z - fx) ~= 1 then 1 else 0)
						table.insert(spots, { x, z, fx, fz, sides })
					end
				end
			end
		end
	end
	R.shuffle(spots)
	table.sort(spots, function(a, b)
		return a[5] > b[5]
	end)
	local function closetNear(x: number, z: number): boolean
		for _, c in cabinets do
			if math.abs(c.x - x) <= 2 and math.abs(c.z - z) <= 2 then
				return true
			end
		end
		return false
	end
	for _, s in spots do
		local x, z, fx, fz, sides = s[1], s[2], s[3], s[4], s[5]
		local i, j = regionOf(x, z)
		local key = j * N + i + 1
		local p = if sides == 2 then 0.65 elseif sides == 1 then 0.3 else 0.06
		if #cabinets < 110 and get(x, z) == 1 and get(x + fx, z + fz) == 1 and (perRegion[key] or 0) < 3
			and R.chance(p) and not closetNear(x, z) and safeToBlock(x, z) then
			set(x, z, 4)
			perRegion[key] = (perRegion[key] or 0) + 1
			table.insert(cabinets, {
				idx = idx(x, z), x = x, z = z, fx = fx, fz = fz, front = idx(x + fx, z + fz), room = key,
			})
		end
	end

	-- -------------------------------------------------------------------------------------- lights
	-- troffers in the drop ceiling on a checkerboard over the odd cells; a few dead or flickering, most of them in
	-- the dark patches
	local lights = {}
	for x = 1, W - 2, 2 do
		for z = 1, H - 2, 2 do
			if ((x - 1) // 2 + (z - 1) // 2) % 2 == 0 and get(x, z) == 1 then
				local i, j = regionOf(x, z)
				local rm = room(i, j)
				local dead, flick = if rm.dark then 0.72 else 0.035, if rm.dark then 0.16 else 0.05
				local r = R.next()
				-- down a hallway the tubes run along it
				local alongX = not (get(x - 1, z) ~= 1 and get(x + 1, z) ~= 1)
				table.insert(lights, {
					x = x, z = z, zone = rm.zone, dark = rm.dark, alongX = alongX,
					state = if r < dead then "dead" elseif r < dead + flick then "flicker" else "on",
				})
			end
		end
	end

	-- -------------------------------------------------------------------------------------- damp
	-- wet patches in the carpet
	local puddles = {}
	for _ = 1, 90 do
		local x, z = R.int(1, W - 2), R.int(1, H - 2)
		if get(x, z) == 1 then
			table.insert(puddles, { x = x, z = z, r = 1.2 + R.next() * 2.6, drip = false, rot = R.next() * 360 })
		end
	end

	-- -------------------------------------------------------------------------------------- spawns
	-- one per region: an open cell near its centre
	local spawns = {}
	for _, r in rooms do
		local best2, bd = nil, math.huge
		for x = r.x0 + 1, r.x0 + P - 2 do
			for z = r.z0 + 1, r.z0 + P - 2 do
				if get(x, z) == 1 then
					local open = 0
					for _, d in DIRS do
						if get(x + d[1], z + d[2]) == 1 then
							open += 1
						end
					end
					local d = (x - r.x0 - 3) ^ 2 + (z - r.z0 - 3) ^ 2 + (4 - open) * 6
					if open >= 2 and d < bd then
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
		lights = lights, spawns = spawns, doors = {}, halls = halls, pipes = {}, puddles = puddles, seed = seed,
	}
end

return Level
