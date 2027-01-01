--!strict
--!native
-- Lays out the yellow rooms: one big place, 120 by 120 squares of 4 metres, the same every time.  In studs.
-- It is worked out in pieces of 12 by 12 squares, each only when somebody needs it, so nobody waits for the whole place.
-- Every place can be left two ways, so a chase never ends in a dead end.  tools/map.luau draws it and checks that.
-- A few pieces of it are pool rooms instead (Pools), three in a row are the street and the house (Street), four are an office (Office), and five have a place to find in them (Finds).
local Pools = require(script.Parent.Pools)
local Street = require(script.Parent.Street)
local Finds = require(script.Parent.Finds)
local Scenes = require(script.Parent.Scenes)
local Office = require(script.Parent.Office)
local Nooks = require(script.Parent.Nooks)
local Rooms = { cell = 12, height = 9.15, side = 12, piece = 144, pieces = 10, width = 1440, depth = 1440 }
local N, C, P = Rooms.side, Rooms.cell, Rooms.pieces
local HALF, CAP = 0.3, 0.288 -- half a wall; ends stop just short of the face they meet, so two walls never fight over the same surface
local OPEN, WALL, GAP, GATE, DOOR = 0, 1, 2, 3, 4 -- what can be between two squares.  A gate: the way into a pool room or onto the street.  A door: the one of the house
-- ways only somebody on their knees gets through, and walls they can hide behind.  To him a hole like that is a wall
local CRAWL, HALFWALL = 5, 6
-- and a door you can shut (Doors).  Its middle is where he can walk through it
local LEAF, LEAFWIDE = 7, 3.84
-- the same door, but locked: nobody has the key, and to everything that walks or looks it is a wall
local LOCK = 8
Rooms.doors = {} :: { [number]: any }
-- its number says where it is.  state, hinge: Doors.  wide: how far it opens, in degrees.  tint: what the wood is painted with.  bare: no wallpaper over it.  lock: nobody gets it open
local function hang(b: any): any
	b.flat = b[3] - b[1] > b[4] - b[2]
	b.door = (math.floor((b[1] + b[3]) / 24 + 0.1) * 128 + math.floor((b[2] + b[4]) / 24 + 0.1)) * 2 + (b.flat and 1 or 0)
	Rooms.doors[b.door] = b
	return b
end
Rooms.hole, Rooms.half = 3.9, 3.7 -- how high the hole is, and the low wall
local HOLE = { 3 + CAP, 9 - CAP } -- where in the 12 studs the hole is.  The wall over it goes on a bit on both sides, so the wallpaper has no break
local SEED = 7

export type Box = any -- x0, z0, x1, z1
-- low: what you have to walk round but can see over, y1 high.  crawl: a wall with a hole at the bottom that you can crawl through.  nooks: the crawl spaces (Nooks)
export type Piece = { walls: { Box }, pillars: { Box }, low: { Box }?, nooks: { Box }?, lamps: { { number } }, V: { number }, H: { number }, style: string, solids: { any }? }

-- whole numbers only, so every device gets exactly the same rooms
local function mul(a: number, b: number): number
	return ((a % 65536) * b + ((a // 65536) * b % 65536) * 65536) % 4294967296
end
local function mix(h: number): number
	h = mul(bit32.bxor(h, bit32.rshift(h, 16)), 0x85ebca6b)
	h = mul(bit32.bxor(h, bit32.rshift(h, 13)), 0xc2b2ae35)
	return bit32.bxor(h, bit32.rshift(h, 16))
end
local function dice(a: number, b: number, c: number): () -> number
	local s = mix(mix(mix(SEED * 7919 + c) + a * 104729 + 1) + b * 15485863 + 1)
	if s == 0 then s = 1 end
	return function(): number
		s = bit32.bxor(s, bit32.lshift(s, 13))
		s = bit32.bxor(s, bit32.rshift(s, 17))
		s = bit32.bxor(s, bit32.lshift(s, 5))
		return s / 4294967296
	end
end

-- long straight hallways that run on from one piece into the next.  They live in bands of three pieces: which row or column, from where to where
local BAND = 3 * N
local function hall(line: number, band: number, kind: number): (number?, number, number)
	local r = dice(line, band, kind)
	if r() > 0.6 then return nil, 0, 0 end
	local long = 9 + math.floor(r() * 20)
	local from = math.floor(r() * (BAND - long))
	return 2 + math.floor(r() * 8), band * BAND + from, band * BAND + from + long - 1
end

-- what is between a piece and the next one: 12 squares' worth.  Both pieces get the same answer, and there are always two ways or more
local function border(px: number, pz: number, kind: number): { number }
	local out = table.create(N, WALL)
	if kind == 1 and (px < 0 or px >= P - 1) or kind == 2 and (pz < 0 or pz >= P - 1) then return out end -- the outside
	local gates = Pools.gates(px, pz, kind) or Street.gates(px, pz, kind) or Office.gates(px, pz, kind)
	if gates then return gates end
	local r = dice(px, pz, 10 + kind)
	for i = 1, N do
		local q = r()
		out[i] = q < 0.40 and OPEN or q < 0.74 and WALL or GAP
	end
	-- a hallway goes straight through
	local line, along = kind == 1 and pz or px, kind == 1 and px or pz
	local at, from, to = hall(line, along // 3, 20 + kind)
	local edge = (along + 1) * N -- the first square on the far side
	if at and from < edge and to >= edge then out[at + 1] = OPEN end
	if along // 3 ~= (along + 1) // 3 and at and to == edge - 1 then out[at + 1] = GAP end
	local ways = 0
	for i = 1, N do if out[i] ~= WALL then ways += 1 end end
	while ways < 3 do
		local i = 1 + math.floor(r() * N)
		if out[i] == WALL then out[i] = GAP ways += 1 end
	end
	Finds.edge(px, pz, kind, out)
	return out
end

-- is there, inside this piece, a second way round wherever you go?  (No way between two squares that is the only one.)  Holes you have to crawl through and low walls don't count
local function twoWays(V: { number }, H: { number }): boolean
	local seen, low, from = table.create(N * N, 0), table.create(N * N, 0), table.create(N * N, 0)
	local step = table.create(N * N, 0) -- which of its four sides is next
	local clock, many, k = 1, 1, 1
	seen[1], low[1] = 1, 1
	while k ~= 0 do
		local q = step[k]
		step[k] = q + 1
		if q < 4 then
			local i, j = (k - 1) // N, (k - 1) % N
			local way, to = WALL, 0
			if q == 0 and i < N - 1 then way, to = V[k], k + N elseif q == 1 and j < N - 1 then way, to = H[k], k + 1 elseif q == 2 and i > 0 then way, to = V[k - N], k - N elseif q == 3 and j > 0 then way, to = H[k - 1], k - 1 end
			if way == WALL or way == LOCK or way == CRAWL or way == HALFWALL or to == from[k] then continue end
			if seen[to] == 0 then
				clock += 1
				many += 1
				seen[to], low[to], from[to] = clock, clock, k
				k = to
			else
				low[k] = math.min(low[k], seen[to])
			end
		else
			local back = from[k]
			if back ~= 0 then
				if low[k] > seen[back] then return false end
				low[back] = math.min(low[back], low[k])
			end
			k = back
		end
	end
	return many == N * N
end

-- walls as boxes, long ones joined up
local function line(r: () -> number, state: (number) -> number, put: (number, number, string?) -> ())
	local a: number? = nil
	local b = 0
	local function done()
		if a then put(a <= 0 and 0 or a - CAP, b >= N * C and N * C or b + CAP) end
		a = nil
	end
	for k = 0, N - 1 do
		local q = state(k)
		if q == OPEN then done()
		elseif q == WALL then
			a = a or k * C
			b = (k + 1) * C
		elseif q == GATE then
			a = a or k * C
			b = k * C + 5.712
			done()
		elseif q == CRAWL then
			a = a or k * C
			put(a <= 0 and 0 or a - CAP, k * C + HOLE[1])
			put(k * C + 3 - CAP, k * C + 9 + CAP, "crawl")
			a, b = k * C + 9, (k + 1) * C
		elseif q == LEAF or q == LOCK then
			local o = (k % 2 == 0 and 5.25 or 6.75) - LEAFWIDE / 2
			a = a or k * C
			put(a <= 0 and 0 or a - CAP, k * C + o)
			put(k * C + o, k * C + o + LEAFWIDE, q == LOCK and "locked" or "door")
			a, b = k * C + o + LEAFWIDE + CAP, (k + 1) * C
		elseif q == HALFWALL then
			done()
			put(k * C + CAP, (k + 1) * C - CAP, "low")
		elseif q == DOOR then
			a = a or k * C
			put(a <= 0 and 0 or a - CAP, k * C + Street.door[1])
			put(k * C + Street.door[1], k * C + Street.door[2], "house")
			a, b = k * C + Street.door[2] + CAP, (k + 1) * C
		else
			-- the gap is 1.6 to 2.3 metres wide.  Next to another piece its far edge sits so that the wallpaper runs on without a break
			local w = 4.8 + r() * 2.1
			local o = 1.05 + r() * (C - 2.1 - w)
			if k == N - 1 then o = (r() < 0.5 and 6.288 or 9.288) - w elseif k == 0 then o = r() < 0.5 and 5.712 or 2.712 end
			if o > 0.3 then
				a = a or k * C
				b = k * C + o
			end
			done()
			if o + w < C - 0.3 then a, b = k * C + o + w, (k + 1) * C end
		end
	end
	done()
end

-- a piece of the pool rooms: tiles inside, and the yellow wall of the neighbours to the east and south
local function pool(px: number, pz: number): Piece
	local walls, pillars, lamps = Pools.walls(px, pz)
	local x, z = (px + 1) * Rooms.piece, (pz + 1) * Rooms.piece
	local x0, z0 = x - Rooms.piece, z - Rooms.piece
	local none = function(): number return 0 end
	local east, south = Pools.gates(px, pz, 1), Pools.gates(px, pz, 2)
	if east then line(none, function(j) return east[j + 1] end, function(a, b) table.insert(walls, { x - HALF, z0 + a, x + HALF, z0 + b }) end) end
	if south then line(none, function(i) return south[i + 1] end, function(a, b) table.insert(walls, { x0 + a, z - HALF, x0 + b, z + HALF }) end) end
	if east or south then table.insert(pillars, { x - 0.9, z - 0.9, x + 0.9, z + 0.9 }) end
	return { walls = walls, pillars = pillars, lamps = lamps, V = table.create(N * N, WALL), H = table.create(N * N, WALL), style = "pool" }
end

-- a piece of the street's big room: its own tall walls inside, and the thin yellow ones to the east and south
local function street(px: number, pz: number): Piece
	local walls, pillars, lamps = Street.walls(px, pz)
	local x, z = (px + 1) * Rooms.piece, (pz + 1) * Rooms.piece
	local x0, z0 = x - Rooms.piece, z - Rooms.piece
	local none = function(): number return 0 end
	local east, south = border(px, pz, 1), border(px, pz, 2)
	line(none, function(j) return east[j + 1] end, function(a, b) table.insert(walls, { x - HALF, z0 + a, x + HALF, z0 + b }) end)
	if Street.of(px, pz + 1) ~= "hall" then line(none, function(i) return south[i + 1] end, function(a, b) table.insert(walls, { x0 + a, z - HALF, x0 + b, z + HALF }) end) end
	local V, H = table.create(N * N, OPEN), table.create(N * N, OPEN)
	for j = 0, N - 1 do V[(N - 1) * N + j + 1] = east[j + 1] end
	for i = 0, N - 1 do H[i * N + N] = south[i + 1] end
	return { walls = walls, pillars = pillars, low = Street.low(px, pz), lamps = lamps, V = V, H = H, style = "street" }
end

-- a piece of the office: all of it is laid out already.  The wall to the yellow rooms south of it is its own
local function office(px: number, pz: number): Piece
	local p = Office.part(px, pz)
	local walls, pillars = table.clone(p.walls), table.clone(p.pillars)
	for _, b in walls do if b.hinge then hang(b) end end
	local x0, z0, z = px * Rooms.piece, pz * Rooms.piece, (pz + 1) * Rooms.piece
	if not Office.of(px, pz + 1) then
		local south = border(px, pz, 2)
		line(function(): number return 0 end, function(i) return south[i + 1] end, function(a, b) table.insert(walls, { x0 + a, z - HALF, x0 + b, z + HALF }) end)
		if px < P - 1 then table.insert(pillars, { x0 + Rooms.piece - 0.9, z - 0.9, x0 + Rooms.piece + 0.9, z + 0.9 }) end
	end
	local V, H = Office.grid(px, pz)
	if not Office.of(px, pz + 1) then for i = 0, N - 1 do H[i * N + N] = border(px, pz, 2)[i + 1] end end
	return { walls = walls, pillars = pillars, low = p.low, lamps = p.lamps, V = V, H = H, style = "office", solids = p.solids }
end

-- a few pieces have no electricity at all, and never will
function Rooms.dead(px: number, pz: number): boolean
	if px < 0 or pz < 0 or px >= P or pz >= P or Pools.of(px, pz) or Street.of(px, pz) or Finds.of(px, pz) or Office.of(px, pz) then return false end
	return dice(px, pz, 30)() < 0.13
end

local STYLES = { { "rooms", 4 }, { "big", 3.2 }, { "open", 2.2 }, { "tight", 1.4 }, { "halls", 1.2 }, { "across", 1.2 } }

local function make(px: number, pz: number): Piece
	if Pools.of(px, pz) then return pool(px, pz) end
	if Office.of(px, pz) then return office(px, pz) end
	local kind = Street.of(px, pz)
	if kind == "hall" then return street(px, pz) end
	local yard = kind == "yard"
	local find = Finds.of(px, pz)
	local r = dice(px, pz, 1)
	-- V[i * N + j + 1]: between square i, j and i + 1, j.  H: between i, j and i, j + 1
	local V, H = table.create(N * N, WALL), table.create(N * N, WALL)
	local style = "rooms"
	do
		local sum = 0
		for _, s in STYLES do sum += s[2] :: number end
		local q = r() * sum
		for _, s in STYLES do
			q -= s[2] :: number
			if q <= 0 then style = s[1] :: string break end
		end
		if yard then style = "yard" elseif find then style = "find" end
	end
	local function draw(open: number, wall: number): number
		local q = r()
		return q < open and OPEN or q < open + wall and WALL or GAP
	end
	local function fill(vo: number, vw: number, ho: number, hw: number)
		for i = 0, N - 1 do
			for j = 0, N - 1 do
				local k = i * N + j + 1
				V[k], H[k] = draw(vo, vw), draw(ho, hw)
			end
		end
	end
	if style == "tight" then fill(0.16, 0.47, 0.16, 0.47)
	elseif style == "halls" then fill(0.08, 0.66, 0.72, 0.10)
	elseif style == "across" then fill(0.72, 0.10, 0.08, 0.66)
	else fill(0.40, 0.33, 0.40, 0.33) end
	if style == "open" then
		-- one or two wide floors with nothing but pillars
		for _ = 1, r() < 0.5 and 2 or 1 do
			local w, d = 4 + math.floor(r() * 4), 4 + math.floor(r() * 3)
			local x, z = math.floor(r() * (N - w + 1)), math.floor(r() * (N - d + 1))
			for i = x, x + w - 1 do
				for j = z, z + d - 1 do
					if i < x + w - 1 then V[i * N + j + 1] = r() < 0.95 and OPEN or GAP end
					if j < z + d - 1 then H[i * N + j + 1] = r() < 0.95 and OPEN or GAP end
				end
			end
		end
	elseif style == "big" or yard or find then
		-- real rooms: the piece cut in two again and again, with a doorway or two in every cut
		for k = 1, N * N do V[k], H[k] = OPEN, OPEN end
		local function cut(x0: number, z0: number, x1: number, z1: number)
			local w, d = x1 - x0, z1 - z0
			if w <= 2 and d <= 2 or (w * d <= 12 and r() < 0.55) or w * d <= 5 then return end
			local ways = 0
			if w > d or w == d and r() < 0.5 then
				local at = x0 + 1 + math.floor(r() * (w - 1))
				for j = z0, z1 - 1 do V[(at - 1) * N + j + 1] = r() < 0.7 and WALL or GAP if V[(at - 1) * N + j + 1] == GAP then ways += 1 end end
				if ways == 0 then V[(at - 1) * N + z0 + math.floor(r() * d) + 1] = GAP end
				cut(x0, z0, at, z1) cut(at, z0, x1, z1)
			else
				local at = z0 + 1 + math.floor(r() * (d - 1))
				for i = x0, x1 - 1 do H[i * N + at] = r() < 0.7 and WALL or GAP if H[i * N + at] == GAP then ways += 1 end end
				if ways == 0 then H[(x0 + math.floor(r() * w)) * N + at] = GAP end
				cut(x0, z0, x1, at) cut(x0, at, x1, z1)
			end
		end
		if yard then cut(0, Street.rows, 8, N) cut(9, Street.rows, N, N)
		elseif find then
			-- the rooms round it: over it and under it all the way across, and what is left on both sides
			if find.j0 > 0 then cut(0, 0, N, find.j0) end
			if find.j1 < N then cut(0, find.j1, N, N) end
			if find.i0 > 0 then cut(0, find.j0, find.i0, find.j1) end
			if find.i1 < N then cut(find.i1, find.j0, N, find.j1) end
		else cut(0, 0, N, N) end
	end

	-- the hallways: walls down both sides first, then the way through, so two of them can cross
	local corridor = {}
	local va, v0, v1 = hall(px, pz // 3, 22)
	local ha, h0, h1 = hall(pz, px // 3, 21)
	if yard or find then va, ha = nil, nil end
	v0, v1, h0, h1 = math.max(v0 - pz * N, 0), math.min(v1 - pz * N, N - 1), math.max(h0 - px * N, 0), math.min(h1 - px * N, N - 1)
	if va then
		for j = v0, v1 do
			V[(va - 1) * N + j + 1], V[va * N + j + 1] = r() < 0.8 and WALL or GAP, r() < 0.8 and WALL or GAP
			corridor[va * N + j + 1] = true
		end
	end
	if ha then
		for i = h0, h1 do
			H[i * N + ha], H[i * N + ha + 1] = r() < 0.8 and WALL or GAP, r() < 0.8 and WALL or GAP
			corridor[i * N + ha + 1] = true
		end
	end
	if va then for j = v0, v1 - 1 do H[va * N + j + 1] = OPEN end end
	if ha then for i = h0, h1 - 1 do V[i * N + ha + 1] = OPEN end end

	-- the yard and the house front are where they are, and nobody breaks a way through them
	local fixed: { [number]: boolean } = {}
	local function fix(which: number, i: number, j: number, state: number)
		local k = i * N + j + 1
		if which == 1 then V[k] = state else H[k] = state end
		fixed[k * 2 + which] = true
	end
	if yard then Street.plan(fix) elseif find then Finds.plan(find, fix) end
	local function within(i: number, j: number): boolean return find ~= nil and i >= find.i0 and i < find.i1 and j >= find.j0 and j < find.j1 end

	local east, south = border(px, pz, 1), border(px, pz, 2)
	for j = 0, N - 1 do V[(N - 1) * N + j + 1] = east[j + 1] end
	for i = 0, N - 1 do H[i * N + N] = south[i + 1] end

	-- two ways out of everywhere.  First everything joined up, then a second way round wherever there is only one
	do
		local shut = {} -- walls inside the piece, in a shuffled order: from, to, V or H, which
		for i = 0, N - 1 do
			for j = 0, N - 1 do
				local k = i * N + j + 1
				if i < N - 1 and V[k] == WALL and not fixed[k * 2 + 1] then table.insert(shut, { k, k + N, 1 }) end
				if j < N - 1 and H[k] == WALL and not fixed[k * 2 + 2] then table.insert(shut, { k, k + 1, 2 }) end
			end
		end
		for i = #shut, 2, -1 do
			local q = 1 + math.floor(r() * i)
			shut[i], shut[q] = shut[q], shut[i]
		end
		local top = table.create(N * N, 0)
		for k = 1, N * N do top[k] = k end
		local function find(a: number): number
			while top[a] ~= a do
				top[a] = top[top[a]]
				a = top[a]
			end
			return a
		end
		for k = 1, N * N do
			if k <= N * (N - 1) and V[k] ~= WALL then top[find(k)] = find(k + N) end
			if k % N ~= 0 and H[k] ~= WALL then top[find(k)] = find(k + 1) end
		end
		local function open(s: { number }) (s[3] == 1 and V or H)[s[1]] = GAP end
		for _, s in shut do
			local a, b = find(s[1]), find(s[2])
			if a ~= b then top[a] = b open(s) end
		end
		-- a tree through all of it; every other way there is closes a ring, and what lies on a ring counts as one
		local up, deep, list = table.create(N * N, 0), table.create(N * N, -1), { 1 }
		deep[1] = 0
		local used = {}
		local at = 1
		local extra = {}
		while at <= #list do
			local a = list[at]
			at += 1
			local function look(b: number, key: number)
				if deep[b] < 0 then
					deep[b], up[b] = deep[a] + 1, a
					used[key] = true
					table.insert(list, b)
				elseif not used[key] then
					used[key] = true
					table.insert(extra, { a, b })
				end
			end
			if a <= N * (N - 1) and V[a] ~= WALL then look(a + N, a * 2) end
			if a > N and V[a - N] ~= WALL then look(a - N, (a - N) * 2) end
			if a % N ~= 0 and H[a] ~= WALL then look(a + 1, a * 2 + 1) end
			if a % N ~= 1 and H[a - 1] ~= WALL then look(a - 1, (a - 1) * 2 + 1) end
		end
		for k = 1, N * N do top[k] = k end
		local function ring(a: number, b: number): boolean
			a, b = find(a), find(b)
			local new = a ~= b
			while a ~= b do
				if deep[a] < deep[b] then a, b = b, a end
				top[a] = find(up[a])
				a = find(a)
			end
			return new
		end
		for _, e in extra do ring(e[1], e[2]) end
		for _, s in shut do
			local still = (s[3] == 1 and V or H)[s[1]] == WALL
			if still and ring(s[1], s[2]) then open(s) end
		end
	end

	-- here and there a wall you can crawl through, and one you can look over
	if not yard and not find then
		local d = dice(px, pz, 32)
		local function change(many: number, state: number)
			for _ = 1, 60 do
				if many < 1 then break end
				local i, j = math.floor(d() * (N - 1)), math.floor(d() * (N - 1))
				local k = i * N + j + 1
				local B = d() < 0.5 and V or H
				if B[k] == WALL then
					B[k] = state
					many -= 1
				end
			end
		end
		change(2 + math.floor(d() * 2), CRAWL)
		change(1 + math.floor(d() * 2.5), HALFWALL)
		-- now and then there is a door, never more than three in a piece and never two close together: between a hallway and a room if there is such a place
		d = dice(px, pz, 33)
		local many = math.floor(d() * 2.8 + 0.45)
		local ways: { { number } } = {} -- squares along x and z, 1 if it is in V, and how much it wants one
		for i = 0, N - 1 do
			for j = 0, N - 1 do
				local k = i * N + j + 1
				if i < N - 1 and V[k] == GAP then table.insert(ways, { i + 0.5, j, 1, k, d() + ((i + 1 == va or i == va) and 1 or 0) }) end
				if j < N - 1 and H[k] == GAP then table.insert(ways, { i, j + 0.5, 0, k, d() + ((j + 1 == ha or j == ha) and 1 or 0) }) end
			end
		end
		table.sort(ways, function(a, b) return a[5] > b[5] end)
		local have: { { number } } = {}
		for _, w in ways do
			if #have >= many then break end
			local free = true
			for _, o in have do if (o[1] - w[1]) ^ 2 + (o[2] - w[2]) ^ 2 < 16 then free = false end end
			if free then
				table.insert(have, w)
				if w[3] == 1 then V[w[4]] = LEAF else H[w[4]] = LEAF end
			end
		end
		-- some of them are locked: about one in three, but only where there are still two ways out of everything without it
		d = dice(px, pz, 37)
		for _, w in have do
			local B, k = w[3] == 1 and V or H, w[4]
			if d() < 0.42 then
				B[k] = WALL
				B[k] = twoWays(V, H) and LOCK or LEAF
			end
		end
	end

	-- a corner with something in it (Scenes): two walls that meet, not in a hallway, and the other two sides wide open, so there is always a way past
	local set: any = nil
	if not yard and not find then
		local d = dice(px, pz, 35)
		for _ = 1, d() < 0.94 and 400 or 0 do
			local i, j, turn = 1 + math.floor(d() * (N - 2)), 1 + math.floor(d() * (N - 2)), math.floor(d() * 4)
			if va and (i == va) or ha and (j == ha) then continue end
			local k = i * N + j + 1
			local side = { [0] = H[k - 1], V[k], H[k], V[k - N] } -- north, east, south, west
			local one, two, three, four = side[turn], side[(turn + 3) % 4], side[(turn + 1) % 4], side[(turn + 2) % 4]
			if one == WALL and two == WALL and (three == OPEN or three == GAP or three == WALL) and (four == OPEN or four == GAP or four == WALL) and (three == OPEN or four == OPEN) then
				set = Scenes.build((px * 7 + pz * 3) % #Scenes.list + 1, px * Rooms.piece + i * C, pz * Rooms.piece + j * C, turn)
				set.i, set.j = i, j
				break
			end
		end
	end

	-- the crawl spaces: where two walls meet, not in a hallway, with the hole facing somewhere open, and best of all where you can see it from far
	local nooks: { Box }, hidden: { any }, glows: { any } = {}, {}, {}
	local boxed: { [number]: boolean } = {}
	if not yard and not find then
		local d = dice(px, pz, 36)
		local spots: { { number } } = {}
		for i = 1, N - 2 do
			for j = 1, N - 2 do
				if va and i == va or ha and j == ha or set and set.i == i and set.j == j then continue end
				local k = i * N + j + 1
				local side = { [0] = H[k - 1], V[k], H[k], V[k - N] } -- north, east, south, west
				for turn = 0, 3 do
					if side[turn] ~= WALL or side[(turn + 3) % 4] ~= WALL then continue end
					for flip = 0, 1 do
						local out = flip == 0 and (turn + 2) % 4 or (turn + 1) % 4
						if side[out] ~= OPEN then continue end
						-- how far you can go straight on from the hole
						local di, dj = out == 1 and 1 or out == 3 and -1 or 0, out == 2 and 1 or out == 0 and -1 or 0
						local ai, aj, far = i, j, 0
						while far < 5 and ai > 0 and aj > 0 and ai < N - 1 and aj < N - 1 do
							local q = ai * N + aj + 1
							local way = di == 1 and V[q] or di == -1 and V[q - N] or dj == 1 and H[q] or H[q - 1]
							if way ~= OPEN then break end
							ai, aj, far = ai + di, aj + dj, far + 1
							if set and set.i == ai and set.j == aj then far = -9 break end
						end
						if far > 0 then table.insert(spots, { i, j, turn, flip, far + d() * 3.5 }) end
					end
				end
			end
		end
		table.sort(spots, function(a, b) return a[5] > b[5] end)
		-- one in a piece, no more: coming across one is luck, and knowing where one is is worth something
		local q = spots[1]
		if q then
			local n = Nooks.build(px * Rooms.piece + q[1] * C, pz * Rooms.piece + q[2] * C, q[3], q[4] == 1, math.floor(d() * 60))
			boxed[q[1] * N + q[2] + 1] = true
			table.insert(nooks, n.box)
			hidden, glows = n.solids, n.lamps
		end
	end

	-- walls as boxes
	local x0, z0 = px * Rooms.piece, pz * Rooms.piece
	local function box(what: string?, a: number, b: number, c: number, e: number): Box
		if what == "house" then return hang({ a, b, c, e, state = -1, hinge = 1, wide = 88, tint = { 74, 104, 84 } })
		elseif what == "locked" then return hang({ a, b, c, e, state = 0, hinge = dice(math.floor(a + c), math.floor(b + e), 38)() < 0.5 and 1 or -1, lock = true })
		elseif what == "door" then
			local door = hang({ a, b, c, e, state = 0, hinge = 1 })
			local d = dice(door.door, 7, 34)
			local q = d()
			door.state, door.hinge = q < 0.62 and 0 or q < 0.81 and 1 or -1, d() < 0.5 and 1 or -1
			return door
		end
		return what == "low" and { a, b, c, e, low = true, y1 = Rooms.half, half = true } or what == "crawl" and { a, b, c, e, crawl = true } or { a, b, c, e }
	end
	local walls: { Box }, pillars: { Box }, lamps: { { number } } = {}, {}, {}
	for i = 0, N - 1 do
		if not (i == N - 1 and px == P - 1) then
			local x = x0 + (i + 1) * C
			line(r, function(j) return V[i * N + j + 1] end, function(a, b, what) table.insert(walls, box(what, x - HALF, z0 + a, x + HALF, z0 + b)) end)
		end
	end
	for j = 0, N - 1 do
		if not (j == N - 1 and pz == P - 1) then
			local z = z0 + (j + 1) * C
			line(r, function(i) return H[i * N + j + 1] end, function(a, b, what) table.insert(walls, box(what, x0 + a, z - HALF, x0 + b, z + HALF)) end)
		end
	end
	-- the outside
	local S = Rooms.piece
	if px == 0 then table.insert(walls, { -0.6, z0, 0, z0 + S }) end
	if pz == 0 then table.insert(walls, { x0, -0.6, x0 + S, 0 }) end
	if px == P - 1 then table.insert(walls, { x0 + S, z0, x0 + S + 0.6, z0 + S }) end
	if pz == P - 1 then table.insert(walls, { x0, z0 + S, x0 + S, z0 + S + 0.6 }) end

	-- pillars where four open squares meet, and one where four pieces do
	for i = 0, N - 2 do
		for j = 0, N - 2 do
			local k = i * N + j + 1
			if V[k] == OPEN and V[k + 1] == OPEN and H[k] == OPEN and H[k + N] == OPEN and not (yard and j < Street.rows) and not (within(i, j) and within(i + 1, j + 1)) and r() < 0.75 then
				local s = r() < 0.67 and 0.9 or 1.35
				local x, z = x0 + (i + 1) * C, z0 + (j + 1) * C
				table.insert(pillars, { x - s, z - s, x + s, z + s })
			end
		end
	end
	if px < P - 1 and pz < P - 1 then table.insert(pillars, { x0 + S - 0.9, z0 + S - 0.9, x0 + S + 0.9, z0 + S + 0.9 }) end

	if yard then table.insert(pillars, Street.pillar) end

	-- a lamp in every square, lined up with the ceiling panels.  0 dead, 1 lit, 2 flickers.  Here and there all of them over a whole corner are dead
	local dead, d = Rooms.dead(px, pz), dice(px, pz, 31)
	local dark: { { number } } = {}
	for _ = 1, (yard or find) and 0 or math.floor(d() * 3.7) do table.insert(dark, { d() * N, d() * N, 1.8 + d() * 2 }) end
	local function gone(i: number, j: number): boolean
		if dead then return true end
		for _, c in dark do if (i + 0.5 - c[1]) ^ 2 + (j + 0.5 - c[2]) ^ 2 < c[3] * c[3] and d() < 0.9 then return true end end
		return false
	end
	for i = 0, N - 1 do
		for j = 0, N - 1 do
			local q = r()
			local k = corridor[i * N + j + 1]
			local x, z = x0 + (i + 0.5) * C, z0 + (j + 0.5) * C
			local here = within(i, j) and (find :: any).lit(i - (find :: any).i0, j - (find :: any).j0)
			if here == -1 then continue end -- no lamp there at all
			local l = { (math.floor(x / 3.6) + 0.5) * 3.6, (math.floor(z / 1.8) + 0.5) * 1.8, here or gone(i, j) and 0 or q < (k and 0.34 or 0.24) and (yard and j < Street.rows and 1 or 0) or q < (k and 0.41 or 0.31) and 2 or 1 }
			if not boxed[i * N + j + 1] then table.insert(lamps, l) end -- there is a crawl space where it would hang
		end
	end
	if yard then for _, l in Street.lamps(pz) do table.insert(lamps, l) end end
	if find then
		for _, b in find.walls do table.insert(walls, b.hinge and hang(b) or b) end
		for _, b in find.pillars do table.insert(pillars, b) end
		for _, l in find.lamps do table.insert(lamps, l) end
	end
	if set then for _, l in set.lamps do table.insert(lamps, l) end end
	for _, l in glows do table.insert(lamps, l) end
	local solids = set and set.solids
	if #hidden > 0 then
		solids = solids or {}
		for _, b in hidden do table.insert(solids, b) end
	end
	return { walls = walls, pillars = pillars, nooks = not yard and not find and nooks or nil, low = find and find.lows or set and set.lows or Street.low(px, pz), lamps = lamps, V = V, H = H, style = style, solids = solids }
end

-- is this in the pool rooms, in the room with the pits, or in the office?  He never goes there: he stops in the doorway.  (The office belongs to somebody else)
local pits = Finds.pits
function Rooms.wet(x: number, z: number): boolean return Pools.wet(x, z) or (x > pits.x and z > pits.z and x < pits.x + pits.w and z < pits.z + pits.d) or Office.inside(x, z) end
Rooms.pools, Rooms.ways = table.clone(Pools.areas), table.clone(Pools.ways)
table.insert(Rooms.pools, { pits.x, pits.z, pits.x + pits.w, pits.z + pits.d })
for _, w in Finds.ways(pits) do table.insert(Rooms.ways, w) end
table.insert(Rooms.pools, Office.area)
for _, w in Office.ways do table.insert(Rooms.ways, w) end

local made: { [number]: Piece } = {}
function Rooms.at(px: number, pz: number): Piece?
	if px < 0 or pz < 0 or px >= P or pz >= P then return nil end
	local k = px * P + pz + 1
	local m = made[k]
	if not m then
		m = make(px, pz)
		made[k] = m
	end
	return m
end
return Rooms
