-- Level 1, generated from a fixed seed (the same layout every server, so what the Pacer learns stays true).
-- Pure Luau: the server builds the parts from it, and the local tests run the AI on it.
--
-- The level is a grid of CELL-stud cells. Rooms are laid out on a ROOMS x ROOMS lattice (6x6 cells inside, walls
-- one cell thick). A random spanning tree of doorways connects them, extra doorways make loops (escape routes,
-- and routes to cut you off), and some walls are knocked out into larger halls. Each room gets a kind:
--   hall      four pillars
--   storage   two rows of shelving with aisles between
--   loop      a solid core: a corridor running round it
--   office    an open room lined with cabinets
--   plain     empty
-- Cabinets stand against room walls, facing in. A wanderer can hide inside one; the Pacer can't see in, but it
-- can pull one open.
--
-- Tiles: 0 wall, 1 floor, 2 pillar, 3 shelf, 4 cabinet. Only floor is walkable; everything else blocks sight.

local Level = {}

Level.WALL, Level.FLOOR, Level.PILLAR, Level.SHELF, Level.CABINET = 0, 1, 2, 3, 4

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

function Level.generate(seed: number, C: any): any
	local R = rng(seed)
	local N = C.ROOMS
	local P = 7 -- room pitch in cells
	local W = N * P + 1
	local H = W
	local tiles = table.create(W * H, 0)
	local function idx(x: number, z: number): number
		return z * W + x + 1
	end
	local function set(x: number, z: number, v: number)
		tiles[idx(x, z)] = v
	end
	local function get(x: number, z: number): number
		if x < 0 or z < 0 or x >= W or z >= H then
			return 0
		end
		return tiles[idx(x, z)]
	end

	-- room interiors
	for i = 0, N - 1 do
		for j = 0, N - 1 do
			for x = i * P + 1, i * P + 6 do
				for z = j * P + 1, j * P + 6 do
					set(x, z, 1)
				end
			end
		end
	end

	-- doorways: a spanning tree (randomised depth-first), then extra loops and a few knocked-out walls
	local doorCells: { [number]: boolean } = {}
	local function openDoor(i: number, j: number, di: number, dj: number, wide: boolean)
		if di == 1 then
			local x = (i + 1) * P
			if wide then
				for z = j * P + 1, j * P + 6 do
					set(x, z, 1)
					doorCells[idx(x, z)] = true
				end
			else
				local z0 = j * P + 1 + R.int(0, 4)
				for z = z0, z0 + 1 do
					set(x, z, 1)
					doorCells[idx(x, z)] = true
				end
			end
		else
			local z = (j + 1) * P
			if wide then
				for x = i * P + 1, i * P + 6 do
					set(x, z, 1)
					doorCells[idx(x, z)] = true
				end
			else
				local x0 = i * P + 1 + R.int(0, 4)
				for x = x0, x0 + 1 do
					set(x, z, 1)
					doorCells[idx(x, z)] = true
				end
			end
		end
	end
	local visited: { [number]: boolean } = {}
	local tree: { [string]: boolean } = {}
	local stack = { { R.int(0, N - 1), R.int(0, N - 1) } }
	visited[stack[1][1] + stack[1][2] * N] = true
	while #stack > 0 do
		local top = stack[#stack]
		local i, j = top[1], top[2]
		local opts = {}
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local ni, nj = i + d[1], j + d[2]
			if ni >= 0 and nj >= 0 and ni < N and nj < N and not visited[ni + nj * N] then
				table.insert(opts, { ni, nj, d })
			end
		end
		if #opts == 0 then
			table.remove(stack)
		else
			local o = opts[R.int(1, #opts)]
			visited[o[1] + o[2] * N] = true
			local ai, aj = math.min(i, o[1]), math.min(j, o[2])
			local di, dj = math.abs(o[3][1]), math.abs(o[3][2])
			tree[`{ai},{aj},{di}`] = true
			openDoor(ai, aj, di, dj, false)
			table.insert(stack, { o[1], o[2] })
		end
	end
	for i = 0, N - 1 do
		for j = 0, N - 1 do
			for _, d in { { 1, 0 }, { 0, 1 } } do
				local ni, nj = i + d[1], j + d[2]
				if ni < N and nj < N then
					local key = `{i},{j},{d[1]}`
					local r = R.next()
					if r < 0.07 then
						openDoor(i, j, d[1], d[2], true)
					elseif not tree[key] and r < 0.40 then
						openDoor(i, j, d[1], d[2], false)
					end
				end
			end
		end
	end

	-- room kinds and furniture
	local rooms = {}
	local kinds = { "hall", "hall", "hall", "storage", "storage", "loop", "loop", "office", "office", "plain", "plain" }
	for j = 0, N - 1 do
		for i = 0, N - 1 do
			local kind = kinds[R.int(1, #kinds)]
			local x0, z0 = i * P + 1, j * P + 1
			table.insert(rooms, { i = i, j = j, x0 = x0, z0 = z0, kind = kind })
			if kind == "hall" then
				for _, o in { { 1, 1 }, { 1, 4 }, { 4, 1 }, { 4, 4 } } do
					set(x0 + o[1], z0 + o[2], 2)
				end
			elseif kind == "storage" then
				local alongX = R.chance(0.5)
				for _, row in { 1, 3 } do
					for k = 1, 4 do
						if alongX then
							set(x0 + k, z0 + row, 3)
						else
							set(x0 + row, z0 + k, 3)
						end
					end
				end
			elseif kind == "loop" then
				for a = 1, 4 do
					for b = 1, 4 do
						set(x0 + a, z0 + b, 0)
					end
				end
			end
		end
	end

	-- everything reachable from the middle; anything cut off becomes wall
	local function flood(): ({ [number]: boolean }, number)
		local seen: { [number]: boolean } = {}
		local cx, cz = math.floor(N / 2) * P + 1, math.floor(N / 2) * P + 1
		while get(cx, cz) ~= 1 do
			cx += 1
		end
		local q = { idx(cx, cz) }
		seen[q[1]] = true
		local head, count = 1, 0
		while head <= #q do
			local c = q[head]
			head += 1
			count += 1
			local x, z = (c - 1) % W, (c - 1) // W
			for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local nx, nz = x + d[1], z + d[2]
				if get(nx, nz) == 1 then
					local n = idx(nx, nz)
					if not seen[n] then
						seen[n] = true
						table.insert(q, n)
					end
				end
			end
		end
		return seen, count
	end

	-- cabinets against room walls, facing in; never in a doorway or a corridor it would block
	local cabinets: { Cabinet } = {}
	local fronts: { [number]: boolean } = {}
	local _, floorCount = flood()
	for r, room in rooms do
		if room.kind ~= "loop" then
			local want = if room.kind == "office" then R.int(2, 3) elseif R.chance(0.3) then 1 else 0
			local spots = {}
			for k = 0, 5 do
				table.insert(spots, { room.x0 + k, room.z0, 0, 1 }) -- against the -z wall, facing +z
				table.insert(spots, { room.x0 + k, room.z0 + 5, 0, -1 })
				table.insert(spots, { room.x0, room.z0 + k, 1, 0 })
				table.insert(spots, { room.x0 + 5, room.z0 + k, -1, 0 })
			end
			R.shuffle(spots)
			local placed = 0
			for _, s in spots do
				if placed >= want then
					break
				end
				local x, z, fx, fz = s[1], s[2], s[3], s[4]
				local bx, bz = x - fx, z - fz -- behind it: must be solid wall
				local nearDoor = false
				for dx = -1, 1 do
					for dz = -1, 1 do
						if doorCells[idx(x + dx, z + dz)] then
							nearDoor = true
						end
					end
				end
				if get(x, z) == 1 and get(bx, bz) == 0 and get(x + fx, z + fz) == 1 and not nearDoor
					and not fronts[idx(x, z)] then
					set(x, z, 4)
					local _, n = flood()
					if n == floorCount - 1 then
						floorCount = n
						placed += 1
						fronts[idx(x + fx, z + fz)] = true
						table.insert(cabinets, {
							idx = idx(x, z), x = x, z = z, fx = fx, fz = fz, front = idx(x + fx, z + fz), room = r,
						})
					else
						set(x, z, 1)
					end
				end
			end
		end
	end
	local reach = flood()
	for c = 1, W * H do
		if tiles[c] == 1 and not reach[c] then
			tiles[c] = 0
		end
	end

	-- ceiling lights: a panel every third cell; a few are dead, a few flicker
	local lights = {}
	for x = 0, W - 1 do
		for z = 0, H - 1 do
			if get(x, z) == 1 and x % 3 == 1 and z % 3 == 1 then
				local r = R.next()
				table.insert(lights, { x = x, z = z, state = if r < 0.1 then "dead" elseif r < 0.2 then "flicker" else "on" })
			end
		end
	end

	-- spawn points: room centres, spread out
	local spawns = {}
	for _, room in rooms do
		if room.kind ~= "loop" then
			for _, o in { { 2, 2 }, { 3, 3 }, { 2, 3 }, { 3, 2 } } do
				if get(room.x0 + o[1], room.z0 + o[2]) == 1 then
					table.insert(spawns, { x = room.x0 + o[1], z = room.z0 + o[2] })
					break
				end
			end
		end
	end

	return {
		W = W, H = H, cell = C.CELL, pitch = P, rooms = rooms, tiles = tiles, cabinets = cabinets, lights = lights,
		spawns = spawns, seed = seed,
	}
end

return Level
