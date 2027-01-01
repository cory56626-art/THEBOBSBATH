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

-- walls and pillars sorted into big squares, so a look or a step only checks what is near.  Each square is filled the first time somebody asks for it
local BIG = 12
local BX, BZ = math.ceil(W / BIG), math.ceil(D / BIG)
local bins: { { Rooms.Box } } = table.create(BX * BZ)
local sorted: { [number]: { [number]: { Rooms.Box } } } = {}
local function sort(px: number, pz: number): { [number]: { Rooms.Box } }?
	local piece = Rooms.at(px, pz)
	if not piece then return nil end
	local k = px * Rooms.pieces + pz
	local out = sorted[k]
	if out then return out end
	out = {}
	for _, list in { piece.walls, piece.pillars, piece.low or {}, piece.nooks or {} } do
		for _, b in list do
			for bx = math.max(0, math.floor((b[1] - 2) / BIG)), math.min(BX - 1, math.floor((b[3] + 2) / BIG)) do
				for bz = math.max(0, math.floor((b[2] - 2) / BIG)), math.min(BZ - 1, math.floor((b[4] + 2) / BIG)) do
					local q = bx * BZ + bz + 1
					if out[q] then table.insert(out[q], b) else out[q] = { b } end
				end
			end
		end
	end
	sorted[k] = out
	return out
end
local SIDE = Rooms.piece / BIG
local function fill(k: number): { Rooms.Box }
	local bx, bz = (k - 1) // BZ, (k - 1) % BZ
	local out = {}
	-- what stands on the edge of the next piece reaches in here too
	for px = (bx - 1) // SIDE, (bx + 1) // SIDE do
		for pz = (bz - 1) // SIDE, (bz + 1) // SIDE do
			local m = sort(px, pz)
			if m and m[k] then
				for _, b in m[k] do table.insert(out, b) end
			end
		end
	end
	bins[k] = out
	return out
end
local function near(x: number, z: number): { Rooms.Box }
	local k = math.clamp(x // BIG, 0, BX - 1) * BZ + math.clamp(z // BIG, 0, BZ - 1) + 1
	return bins[k] or fill(k)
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

-- somebody in a crawl hole, or right at it: then the hole is there for everybody, and he can reach in
local IN = 1.1
local function within(b, x: number, z: number): boolean
	return x > b[1] - IN and x < b[3] + IN and z > b[2] - IN and z < b[4] + IN
end
-- A CRAWL SPACE (Nooks).  It is in the way like a pillar for everything that walks upright.  Whoever is in there looks out through the hole, and nowhere else.
-- is this in the box?
local function inside(b, x: number, z: number): boolean return x > b[1] and x < b[3] and z > b[2] and z < b[4] end
-- does a look from in there (x0, z0) to out there (or the other way round) go through the hole?
local function through(b, x0: number, z0: number, x1: number, z1: number): boolean
	local a, c = inside(b, x0, z0), inside(b, x1, z1)
	if a and c then return true elseif not a and not c then return false end
	local flat = b.door_[3] ~= 0
	local u0, u1, v0, v1 = flat and x0 or z0, flat and x1 or z1, flat and z0 or x0, flat and z1 or x1
	if math.abs(u1 - u0) < 1e-6 then return false end
	local t = (b.edge - u0) / (u1 - u0)
	if t < 0 or t > 1 then return false end
	local v = v0 + (v1 - v0) * t
	return v > b.from and v < b.to
end
-- the one somebody at x, z is in, if they are in one.  The moment the middle of you is under the wall you are in
function Place.nook(x: number, z: number): any
	for _, b in near(x, z) do if b.nook and inside(b, x, z) then return b end end
	return nil
end
-- without r it is a look: low things (Rooms, low) don't stop it, and a door does while it is shut (Doors).  With r it is a walk, and it is the other way round.
-- shut: as if every door were shut
function Place.clear(x0: number, z0: number, x1: number, z1: number, r: number?, shut: boolean?): boolean
	local fat = r or 0
	local d = math.max(math.abs(x1 - x0), math.abs(z1 - z0))
	local n = math.max(1, math.ceil(d / 6))
	local last = nil
	for i = 0, n do
		local t = i / n
		local list = near(x0 + (x1 - x0) * t, z0 + (z1 - z0) * t)
		if list ~= last then
			last = list
			for _, b in list do
				if b.door and not b.lock and (r or b.state ~= 0 and not shut) then continue end
				if b.nook and not r and through(b, x0, z0, x1, z1) then continue end
				if (r or not b.low) and hits(b, x0, z0, x1, z1, fat) and not (b.crawl and (within(b, x0, z0) or within(b, x1, z1))) then return false end
			end
		end
	end
	return true
end
-- the shut door somebody who goes from here to there would walk into
function Place.gate(x0: number, z0: number, x1: number, z1: number): any
	for _, list in { near(x0, z0), near(x1, z1) } do
		for _, b in list do
			if b.door and not b.lock and b.state == 0 and hits(b, x0, z0, x1, z1, 0.05) then return b end
		end
	end
	return nil
end
-- is this under the wall with the hole?  Nobody can stand up there
function Place.under(x: number, z: number): boolean
	for _, b in near(x, z) do
		if b.nook then
			local d = b.door_
			if inside(b, x, z) or inside(b, x - d[3] * 1.3, z - d[4] * 1.3) then return true end
		elseif b.crawl then
			local flat = b[3] - b[1] > b[4] - b[2]
			local u, v = flat and 0.9 or -1.3, flat and -1.3 or 0.9
			if x > b[1] + u and x < b[3] - u and z > b[2] + v and z < b[4] - v then return true end
		end
	end
	return false
end
-- can somebody with their eyes at y0 see the top of somebody who is y1 high?  Low things are in the way too now, as far as they go up
function Place.over(x0: number, z0: number, y0: number, x1: number, z1: number, y1: number): boolean
	if not Place.clear(x0, z0, x1, z1) then return false end
	local dx, dz = x1 - x0, z1 - z0
	local n = math.max(1, math.ceil(math.max(math.abs(dx), math.abs(dz)) / 6))
	local last = nil
	for i = 0, n do
		local list = near(x0 + dx * i / n, z0 + dz * i / n)
		if list == last then continue end
		last = list
		for _, b in list do
			if not b.low or not b.y1 or not hits(b, x0, z0, x1, z1, 0) then continue end
			-- where the look leaves it again, that is where it is lowest
			local out = 1
			if math.abs(dx) > 1e-9 then out = math.min(out, math.max((b[1] - x0) / dx, (b[3] - x0) / dx)) end
			if math.abs(dz) > 1e-9 then out = math.min(out, math.max((b[2] - z0) / dz, (b[4] - z0) / dz)) end
			if y0 + (y1 - y0) * out < b.y1 then return false end
		end
	end
	return true
end

-- the pool rooms.  He doesn't go in there: this near to one is as close as he gets
Place.wet = Rooms.wet
local EDGE = ROOM - 0.3
-- can he walk straight from here to there?
local function walks(x0: number, z0: number, x1: number, z1: number): boolean
	for _, b in Rooms.pools do
		if hits(b, x0, z0, x1, z1, EDGE) then return false end
	end
	return Place.clear(x0, z0, x1, z1, ROOM - 0.1)
end
Place.walks = walks
-- the doorway somebody who was at x, z a moment ago has gone in by: its middle, and which way is out
function Place.door(x: number, z: number): { number }
	local best, pick = math.huge, Rooms.ways[1]
	for _, w in Rooms.ways do
		local d = (w[1] - x) ^ 2 + (w[2] - z) ^ 2
		if d < best then best, pick = d, w end
	end
	return pick
end
-- back out of the doorway of a pool room, if he is in it
function Place.dry(x: number, z: number): (number, number)
	for _, b in Rooms.pools do
		local l, t, r, d = x - b[1] + EDGE, z - b[2] + EDGE, b[3] + EDGE - x, b[4] + EDGE - z
		local m = math.min(l, t, r, d)
		if m > 0 then
			if m == l then x -= m elseif m == r then x += m elseif m == t then z -= m else z += m end
		end
	end
	return x, z
end

-- how far you can look from x, z along dx, dz (one stud long) before there is a wall
function Place.reach(x: number, z: number, dx: number, dz: number, most: number): number
	local t = 0
	local best = most
	while t < best do
		local px, pz = x + dx * (t + 0.01), z + dz * (t + 0.01)
		for _, b in near(px, pz) do
			if b.low or b.crawl or b.door and b.state ~= 0 then continue end -- through the hole you see the floor of the next room
			if b.nook and inside(b, x, z) then
				-- out of it there is only the one way
				local a, c = dx > 1e-9 and (b[3] - x) / dx or dx < -1e-9 and (b[1] - x) / dx or math.huge, dz > 1e-9 and (b[4] - z) / dz or dz < -1e-9 and (b[2] - z) / dz or math.huge
				local t_ = math.min(a, c)
				if not through(b, x, z, x + dx * (t_ + 0.01), z + dz * (t_ + 0.01)) then best = math.min(best, t_) end
				continue
			end
			local lo, hi = 0, best
			if math.abs(dx) < 1e-9 then
				if x <= b[1] or x >= b[3] then continue end
			else
				local p, q = (b[1] - x) / dx, (b[3] - x) / dx
				if p > q then p, q = q, p end
				lo, hi = math.max(lo, p), math.min(hi, q)
			end
			if math.abs(dz) < 1e-9 then
				if z <= b[2] or z >= b[4] then continue end
			else
				local p, q = (b[2] - z) / dz, (b[4] - z) / dz
				if p > q then p, q = q, p end
				lo, hi = math.max(lo, p), math.min(hi, q)
			end
			if lo < hi then best = lo end
		end
		-- on to the next big square
		local bx, bz = px // BIG, pz // BIG
		local tx = dx > 1e-9 and ((bx + 1) * BIG - x) / dx or dx < -1e-9 and (bx * BIG - x) / dx or math.huge
		local tz = dz > 1e-9 and ((bz + 1) * BIG - z) / dz or dz < -1e-9 and (bz * BIG - z) / dz or math.huge
		t = math.max(t + 0.02, math.min(tx, tz))
	end
	return best
end

-- the nearest free spot for something r wide standing at x, z
function Place.push(x: number, z: number, r: number): (number, number)
	for _ = 1, 3 do
		local moved = false
		for _, b in near(x, z) do
			if b.door and not b.lock then continue end
			local cx, cz = math.clamp(x, b[1], b[3]), math.clamp(z, b[2], b[4])
			local dx, dz = x - cx, z - cz
			local d = math.sqrt(dx * dx + dz * dz)
			if d < r then
				moved = true
				if d > 1e-4 then
					x, z = cx + dx / d * r, cz + dz / d * r
				else
					-- never out through the outside of the building
					local l, t = b[1] < r and math.huge or x - b[1], b[2] < r and math.huge or z - b[2]
					local rr, bb = b[3] > W - r and math.huge or b[3] - x, b[4] > D - r and math.huge or b[4] - z
					local m = math.min(l, t, rr, bb)
					if m == l then x = b[1] - r elseif m == rr then x = b[3] + r elseif m == t then z = b[2] - r else z = b[4] + r end
				end
			end
		end
		x, z = math.clamp(x, r, W - r), math.clamp(z, r, D - r)
		if not moved then break end
	end
	return x, z
end

-- can the middle of him be in this square of the walking grid?  Found out once, when it is first needed
local known = buffer.create(NX * NZ) -- 0 not looked at yet, 1 free, 2 not, 3 free but not for him: a pool room
local function look(c: number): number
	local v = buffer.readu8(known, c - 1)
	if v == 0 then
		local x, z = ((c - 1) // NZ + 0.5) * STEP, ((c - 1) % NZ + 0.5) * STEP
		v = 1
		if x <= ROOM or z <= ROOM or x >= W - ROOM or z >= D - ROOM then v = 2
		else
			for _, b in near(x, z) do
				if b.door and not b.lock then continue end
				local dx, dz = x - math.clamp(x, b[1], b[3]), z - math.clamp(z, b[2], b[4])
				if dx * dx + dz * dz < ROOM * ROOM then v = 2 break end
			end
			if v == 1 and (Rooms.wet(x - EDGE, z) or Rooms.wet(x + EDGE, z) or Rooms.wet(x, z - EDGE) or Rooms.wet(x, z + EDGE)) then v = 3 end
		end
		buffer.writeu8(known, c - 1, v)
	end
	return v
end
local function free(c: number): boolean return look(c) == 1 end
local function open(c: number): boolean return look(c) ~= 2 end

-- anybody: true for somebody who goes into the pool rooms and the office too.  Or a piece of the place { x0, z0, x1, z1 }: for somebody who doesn't leave that
local function may(anybody: any): (number) -> boolean
	if type(anybody) ~= "table" then return anybody and open or free end
	local i0, j0, i1, j1 = anybody[1] / STEP, anybody[2] / STEP, anybody[3] / STEP, anybody[4] / STEP
	return function(c: number): boolean
		local i, j = (c - 1) // NZ + 0.5, (c - 1) % NZ + 0.5
		return i > i0 and j > j0 and i < i1 and j < j1 and look(c) ~= 2
	end
end
local function cell(x: number, z: number, anybody: any): number
	local free = may(anybody)
	local ci, cj = math.clamp(math.floor(x / STEP), 0, NX - 1), math.clamp(math.floor(z / STEP), 0, NZ - 1)
	if free(ci * NZ + cj + 1) then return ci * NZ + cj + 1 end
	local best, at = math.huge, ci * NZ + cj + 1
	for r = 1, 4 do
		for i = math.max(0, ci - r), math.min(NX - 1, ci + r) do
			for j = math.max(0, cj - r), math.min(NZ - 1, cj + r) do
				if free(i * NZ + j + 1) then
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

Place.grid = { free = free, open = open, nx = NX, nz = NZ, step = STEP, cell = cell } -- for Ways, which measures the whole place

local AROUND = { { 1, 0, 1 }, { -1, 0, 1 }, { 0, 1, 1 }, { 0, -1, 1 }, { 1, 1, 1.4142 }, { 1, -1, 1.4142 }, { -1, 1, 1.4142 }, { -1, -1, 1.4142 } }

-- the way there: a list of corners { x, z }, straightened out, and its length.  nil if there is no way
-- anybody: not for him but for somebody who does go into the pool rooms
function Place.way(x0: number, z0: number, x1: number, z1: number, anybody: any): ({ { number } }?, number)
	local free = may(anybody)
	local function walks_(a: number, b: number, c: number, d: number): boolean
		if anybody then return Place.clear(a, b, c, d, ROOM - 0.1) end
		return walks(a, b, c, d)
	end
	if walks_(x0, z0, x1, z1) then
		return { { x1, z1 } }, math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
	end
	local from, to = cell(x0, z0, anybody), cell(x1, z1, anybody)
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
	local looked = 0
	while n > 0 and looked < 25000 do
		local c = take()
		if c == to then break end
		if not done[c] then
			done[c] = true
			looked += 1
			local i, j = (c - 1) // NZ, (c - 1) % NZ
			for _, a in AROUND do
				local p, q = i + a[1], j + a[2]
				if p >= 0 and q >= 0 and p < NX and q < NZ then
					local e = p * NZ + q + 1
					if not done[e] and free(e) and (a[3] == 1 or (free(i * NZ + q + 1) and free(p * NZ + j + 1))) then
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
	raw[math.max(1, #raw)] = Place.clear(x1, z1, x1, z1, ROOM) and (anybody or walks(x1, z1, x1, z1)) and { x1, z1 } or raw[#raw] or { x1, z1 }
	-- keep only the corners that are needed
	local out, x, z, i = {}, x0, z0, 1
	while i <= #raw do
		local k = i
		for q = math.min(#raw, i + 40), i + 1, -1 do
			if walks_(x, z, raw[q][1], raw[q][2]) then k = q break end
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

-- the middle of a 4 metre square, as a place to go or wake up in
local spots: { { number } } = {}
Place.squares = Rooms.side * Rooms.pieces
function Place.spot(i: number, j: number): { number }
	local k = i * Place.squares + j + 1
	local s = spots[k]
	if not s then
		s = { Place.push((i + 0.5) * Rooms.cell, (j + 0.5) * Rooms.cell, ROOM + 0.3) }
		spots[k] = s
	end
	return s
end
-- all of them that are between this near and that far.  anybody: the ones in the pool rooms too
function Place.around(x: number, z: number, from: number, to: number, anybody: boolean?): { { number } }
	local out = {}
	local C, last = Rooms.cell, Place.squares - 1
	for i = math.max(0, (x - to) // C), math.min(last, (x + to) // C) do
		for j = math.max(0, (z - to) // C), math.min(last, (z + to) // C) do
			local s = Place.spot(i, j)
			local d = (s[1] - x) ^ 2 + (s[2] - z) ^ 2
			if d > from * from and d < to * to and (anybody or not Rooms.wet(s[1], s[2])) then table.insert(out, s) end
		end
	end
	return out
end

Place.width, Place.depth, Place.height, Place.girth = W, D, Rooms.height, ROOM

-- where he ends up standing when he has reached somebody at px, pz: right in their face, coming from where he was
Place.FACE = 4.26 -- the same 1.42 metres as in the test video
function Place.face(px: number, pz: number, hx: number, hz: number, hyaw: number): (number, number, number)
	local dx, dz = px - hx, pz - hz
	local yaw = dx * dx + dz * dz > 0.6 and math.atan2(-dx, -dz) or hyaw
	-- if a wall is in the way of where he should stand, turn until there is room
	-- (in between furniture, with hardly any: closer, and if need be over the edge of something)
	for _, how in { { 1, 0.9 }, { 0.8, 0.6 }, { 1, 0.6 }, { 0.55, 0.6 }, { 1.3, 0.6 } } do
		local far = Place.FACE * how[1]
		for i = 0, 24 do
			local a = yaw + (i % 2 == 0 and 1 or -1) * math.ceil(i / 2) * math.rad(15)
			local x, z = px + math.sin(a) * far, pz + math.cos(a) * far
			if Place.clear(px, pz, x, z, how[2]) and x > 1 and z > 1 and x < W - 1 and z < D - 1 and not Rooms.wet(x, z) then return x, z, a end
		end
	end
	return px + math.sin(yaw) * 2.5, pz + math.cos(yaw) * 2.5, yaw
end
return Place
