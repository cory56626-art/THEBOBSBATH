--!strict
--!native
-- The rooms as he and the game understand them: what blocks the way, who can see whom, and how to get from here to there.
-- Plain numbers only (studs), so it runs the same in a test as in the game.
local Rooms = require(script.Parent.Rooms)

local Place = {}

local STEP = 1.5 -- one square of the walking grid
local ROOM = 1.55 -- how far the middle of him stays from a wall
local W, D = Rooms.width, Rooms.depth
local NX, NZ = math.floor(W / STEP), math.floor(D / STEP)
local boxes = {}
for _, b in Rooms.walls do table.insert(boxes, b) end
for _, b in Rooms.pillars do table.insert(boxes, b) end
Place.boxes = boxes

-- boxes sorted into big squares, so a look or a step only checks what is near
local BIG = 12
local BX, BZ = math.ceil(W / BIG) + 2, math.ceil(D / BIG) + 2
local bins = table.create(BX * BZ)
local function bin(x: number, z: number): number
	return math.clamp(math.floor(x / BIG) + 1, 0, BX - 1) * BZ + math.clamp(math.floor(z / BIG) + 1, 0, BZ - 1) + 1
end
for i = 1, BX * BZ do bins[i] = {} end
for _, b in boxes do
	for bx = math.clamp(math.floor((b[1] - 2) / BIG) + 1, 0, BX - 1), math.clamp(math.floor((b[3] + 2) / BIG) + 1, 0, BX - 1) do
		for bz = math.clamp(math.floor((b[2] - 2) / BIG) + 1, 0, BZ - 1), math.clamp(math.floor((b[4] + 2) / BIG) + 1, 0, BZ - 1) do
			table.insert(bins[bx * BZ + bz + 1], b)
		end
	end
end

-- does the straight line touch a wall that has been made fatter by r?
local function hits(b, x0: number, z0: number, x1: number, z1: number, r: number): boolean
	local dx, dz = x1 - x0, z1 - z0
	local lo, hi = 0, 1
	local a, c = b[1] - r, b[3] + r
	if math.abs(dx) < 1e-9 then
		if x0 <= a or x0 >= c then return false end
	else
		local p, q = (a - x0) / dx, (c - x0) / dx
		if p > q then p, q = q, p end
		lo, hi = math.max(lo, p), math.min(hi, q)
		if lo >= hi then return false end
	end
	a, c = b[2] - r, b[4] + r
	if math.abs(dz) < 1e-9 then
		if z0 <= a or z0 >= c then return false end
	else
		local p, q = (a - z0) / dz, (c - z0) / dz
		if p > q then p, q = q, p end
		lo, hi = math.max(lo, p), math.min(hi, q)
		if lo >= hi then return false end
	end
	return true
end

function Place.clear(x0: number, z0: number, x1: number, z1: number, r: number?): boolean
	local fat = r or 0
	local d = math.max(math.abs(x1 - x0), math.abs(z1 - z0))
	local n = math.max(1, math.ceil(d / 6))
	local seen = {}
	for i = 0, n do
		local t = i / n
		local k = bin(x0 + (x1 - x0) * t, z0 + (z1 - z0) * t)
		if not seen[k] then
			seen[k] = true
			for _, b in bins[k] do
				if hits(b, x0, z0, x1, z1, fat) then return false end
			end
		end
	end
	return true
end

-- the nearest free spot for something r wide standing at x, z
function Place.push(x: number, z: number, r: number): (number, number)
	for _ = 1, 3 do
		local moved = false
		for _, b in bins[bin(x, z)] do
			local cx, cz = math.clamp(x, b[1], b[3]), math.clamp(z, b[2], b[4])
			local dx, dz = x - cx, z - cz
			local d = math.sqrt(dx * dx + dz * dz)
			if d < r then
				moved = true
				if d > 1e-4 then
					x, z = cx + dx / d * r, cz + dz / d * r
				else
					local l, t, rr, bb = x - b[1], z - b[2], b[3] - x, b[4] - z
					local m = math.min(l, t, rr, bb)
					if m == l then x = b[1] - r elseif m == rr then x = b[3] + r elseif m == t then z = b[2] - r else z = b[4] + r end
				end
			end
		end
		if not moved then break end
	end
	return math.clamp(x, r, W - r), math.clamp(z, r, D - r)
end

local free = table.create(NX * NZ, false)
for i = 0, NX - 1 do
	for j = 0, NZ - 1 do
		local x, z = (i + 0.5) * STEP, (j + 0.5) * STEP
		local ok = x > ROOM and z > ROOM and x < W - ROOM and z < D - ROOM
		if ok then
			for _, b in bins[bin(x, z)] do
				local dx, dz = x - math.clamp(x, b[1], b[3]), z - math.clamp(z, b[2], b[4])
				if dx * dx + dz * dz < ROOM * ROOM then ok = false break end
			end
		end
		free[i * NZ + j + 1] = ok
	end
end

local function cell(x: number, z: number): number
	local ci, cj = math.clamp(math.floor(x / STEP), 0, NX - 1), math.clamp(math.floor(z / STEP), 0, NZ - 1)
	if free[ci * NZ + cj + 1] then return ci * NZ + cj + 1 end
	local best, at = math.huge, ci * NZ + cj + 1
	for r = 1, 4 do
		for i = math.max(0, ci - r), math.min(NX - 1, ci + r) do
			for j = math.max(0, cj - r), math.min(NZ - 1, cj + r) do
				if free[i * NZ + j + 1] then
					local dx, dz = (i + 0.5) * STEP - x, (j + 0.5) * STEP - z
					local d = dx * dx + dz * dz
					if d < best then best, at = d, i * NZ + j + 1 end
				end
			end
		end
		if best < math.huge then break end
	end
	return at
end

Place.grid = { free = free, nx = NX, nz = NZ, step = STEP, cell = cell } -- for Ways, which measures the whole place

local AROUND = { { 1, 0, 1 }, { -1, 0, 1 }, { 0, 1, 1 }, { 0, -1, 1 }, { 1, 1, 1.4142 }, { 1, -1, 1.4142 }, { -1, 1, 1.4142 }, { -1, -1, 1.4142 } }

-- the way there: a list of corners { x, z }, straightened out, and its length.  nil if there is no way
function Place.way(x0: number, z0: number, x1: number, z1: number): ({ { number } }?, number)
	if Place.clear(x0, z0, x1, z1, ROOM - 0.1) then
		return { { x1, z1 } }, math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
	end
	local from, to = cell(x0, z0), cell(x1, z1)
	local ti, tj = (to - 1) // NZ, (to - 1) % NZ
	local cost, back, done = { [from] = 0 }, {}, {}
	local heap, key, n = { from }, { 0 }, 1
	local function put(c: number, k: number)
		n += 1
		local i = n
		while i > 1 do
			local p = i // 2
			if key[p] <= k then break end
			heap[i], key[i] = heap[p], key[p]
			i = p
		end
		heap[i], key[i] = c, k
	end
	local function take(): number
		local top = heap[1]
		local c, k = heap[n], key[n]
		n -= 1
		local i = 1
		while true do
			local q = i * 2
			if q > n then break end
			if q < n and key[q + 1] < key[q] then q += 1 end
			if key[q] >= k then break end
			heap[i], key[i] = heap[q], key[q]
			i = q
		end
		if n > 0 then heap[i], key[i] = c, k end
		return top
	end
	while n > 0 do
		local c = take()
		if c == to then break end
		if not done[c] then
			done[c] = true
			local i, j = (c - 1) // NZ, (c - 1) % NZ
			for _, a in AROUND do
				local p, q = i + a[1], j + a[2]
				if p >= 0 and q >= 0 and p < NX and q < NZ then
					local e = p * NZ + q + 1
					if free[e] and not done[e] and (a[3] == 1 or (free[i * NZ + q + 1] and free[p * NZ + j + 1])) then
						local g = cost[c] + a[3]
						if g < (cost[e] or math.huge) then
							cost[e], back[e] = g, c
							local dx, dz = math.abs(p - ti), math.abs(q - tj)
							put(e, g + math.max(dx, dz) + 0.4142 * math.min(dx, dz))
						end
					end
				end
			end
		end
	end
	if from ~= to and not back[to] then return nil, math.huge end
	local raw, c = {}, to
	while c and c ~= from do
		table.insert(raw, 1, { ((c - 1) // NZ + 0.5) * STEP, ((c - 1) % NZ + 0.5) * STEP })
		c = back[c]
	end
	raw[math.max(1, #raw)] = Place.clear(x1, z1, x1, z1, ROOM) and { x1, z1 } or raw[#raw] or { x1, z1 }
	-- keep only the corners that are needed
	local out, x, z, i = {}, x0, z0, 1
	while i <= #raw do
		local k = i
		for q = math.min(#raw, i + 40), i + 1, -1 do
			if Place.clear(x, z, raw[q][1], raw[q][2], ROOM - 0.1) then k = q break end
		end
		table.insert(out, raw[k])
		x, z = raw[k][1], raw[k][2]
		i = k + 1
	end
	local len, px, pz = 0, x0, z0
	for _, p in out do
		len += math.sqrt((p[1] - px) ^ 2 + (p[2] - pz) ^ 2)
		px, pz = p[1], p[2]
	end
	return out, len
end

-- the middle of every 4 metre square, as places to go or wake up in
Place.spots = {}
for i = 0, math.floor(W / Rooms.cell) - 1 do
	for j = 0, math.floor(D / Rooms.cell) - 1 do
		local x, z = Place.push((i + 0.5) * Rooms.cell, (j + 0.5) * Rooms.cell, ROOM + 0.3)
		table.insert(Place.spots, { x, z })
	end
end

Place.width, Place.depth, Place.height, Place.girth = W, D, Rooms.height, ROOM

-- where he ends up standing when he has reached somebody at px, pz: right in their face, coming from where he was
Place.FACE = 4.26 -- the same 1.42 metres as in the test video
function Place.face(px: number, pz: number, hx: number, hz: number, hyaw: number): (number, number, number)
	local dx, dz = px - hx, pz - hz
	local yaw = dx * dx + dz * dz > 0.6 and math.atan2(-dx, -dz) or hyaw
	-- if a wall is in the way of where he should stand, turn until there is room
	for i = 0, 24 do
		local a = yaw + (i % 2 == 0 and 1 or -1) * math.ceil(i / 2) * math.rad(15)
		local x, z = px + math.sin(a) * Place.FACE, pz + math.cos(a) * Place.FACE
		if Place.clear(px, pz, x, z, 0.9) and x > 1 and z > 1 and x < W - 1 and z < D - 1 then return x, z, a end
	end
	return px + math.sin(yaw) * 2.5, pz + math.cos(yaw) * 2.5, yaw
end
return Place
