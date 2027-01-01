--!strict
--!native
-- The map in his head.  The place cut into 6 stud squares: how far it is to walk from one to another, and which can see each other.
-- It is far too big to know all of it at once.  He knows what lies within 100 studs of a square, each square worked out the first time he needs it, and the ones around him ahead of time (warm).
local Shared = script.Parent.Parent:FindFirstChild("ReplicatedStorage") or game:GetService("ReplicatedStorage")
local Place = require(Shared:WaitForChild("Shared"):WaitForChild("Place"))
local Office = require(Shared:WaitForChild("Shared"):WaitForChild("Office"))

local SIZE = 6
local MX, MZ = math.floor(Place.width / SIZE), math.floor(Place.depth / SIZE)
local R = 17 -- squares he looks ahead in every direction
local SIDE = 2 * R + 1
local AREA = SIDE * SIDE
local PAD = SIDE + 4 -- a map is worked out with an edge two squares wide that nobody can step on
local KEEP = 3000 -- maps in his head at once, twice over
local ROOM = Place.girth
local grid = Place.grid
local NX, NZ, STEP, free, open_ = grid.nx, grid.nz, grid.step, grid.free, grid.open

local X: { [number]: number }, Z: { [number]: number } = {}, {}
local function spot(k: number)
	local x, z = Place.push(((k - 1) // MZ + 0.5) * SIZE, ((k - 1) % MZ + 0.5) * SIZE, ROOM + 0.1)
	rawset(X, k, x)
	rawset(Z, k, z)
end
setmetatable(X :: any, { __index = function(_, k) spot(k) return rawget(X, k) end })
setmetatable(Z :: any, { __index = function(_, k) spot(k) return rawget(Z, k) end })

-- 1: a square of a pool room, nobody knows anything about those.  2: the office.  That hangs together in itself, and with nothing else: whoever lives in there stays in there, and the others stay out.  0: all the rest
local OFFICE, WET = 2, 1
local function kind(k: number): number
	local x, z = ((k - 1) // MZ + 0.5) * SIZE, ((k - 1) % MZ + 0.5) * SIZE
	return Office.inside(x, z) and OFFICE or Place.wet(x, z) and WET or 0
end

local function at(x: number, z: number): number
	return math.clamp(math.floor(x / SIZE), 0, MX - 1) * MZ + math.clamp(math.floor(z / SIZE), 0, MZ - 1) + 1
end

-- the squares you can step to from this one (near), and for measuring also the ones after those (links), with how far each is on foot
local STEPS = { { 1, 0, 1.5 }, { -1, 0, 1.5 }, { 0, 1, 1.5 }, { 0, -1, 1.5 }, { 1, 1, 2.1 }, { 1, -1, 2.1 }, { -1, 1, 2.1 }, { -1, -1, 2.1 } }
local FAR = 21 -- studs on foot
local F = 14
local WIDE = 2 * F + 1
local links: { [number]: { number } } = {}
local steps: { [number]: { number } } = {}
local jumps: { [number]: { number } } = {} -- the same steps, counted in places inside a map
local near: { [number]: { number } } = {}
local spent = table.create(WIDE * WIDE, 0)
-- how far it is on foot from one square of the walking grid to the ones round it
local function flood(from: number, free: (number) -> boolean)
	for i = 1, WIDE * WIDE do spent[i] = 99 end
	local oi, oj = (from - 1) // NZ - F, (from - 1) % NZ - F
	local mid = F * WIDE + F + 1
	spent[mid] = 0
	local list, i = { mid }, 1
	while i <= #list do
		local c = list[i]
		i += 1
		local g = spent[c]
		local ci, cj = (c - 1) // WIDE, (c - 1) % WIDE
		for _, s in STEPS do
			local p, q = ci + s[1], cj + s[2]
			if p >= 0 and q >= 0 and p < WIDE and q < WIDE then
				local e, h = p * WIDE + q + 1, g + s[3]
				if h <= FAR and h < spent[e] - 1e-6 then
					local gi, gj = oi + p, oj + q
					if gi >= 0 and gj >= 0 and gi < NX and gj < NZ and free(gi * NZ + gj + 1) and (s[3] == 1.5 or free((oi + ci) * NZ + gj + 1) and free(gi * NZ + oj + cj + 1)) then
						spent[e] = h
						table.insert(list, e)
					end
				end
			end
		end
	end
end
local function link(a: number)
	local list, long, close, by = {}, {}, {}, {}
	local ai, aj = (a - 1) // MZ, (a - 1) % MZ
	local x, z = X[a], Z[a]
	local flooded, oi, oj = false, 0, 0
	local of = kind(a)
	local inside = of == OFFICE
	for i = math.max(0, ai - 2), math.min(MX - 1, ai + 2) do
		for j = math.max(0, aj - 2), math.min(MZ - 1, aj + 2) do
			local b = i * MZ + j + 1
			if b ~= a and of ~= WET and kind(b) == of then
				local d
				if inside and Place.clear(x, z, X[b], Z[b], ROOM - 0.1) or not inside and Place.walks(x, z, X[b], Z[b]) then
					d = math.sqrt((X[b] - x) ^ 2 + (Z[b] - z) ^ 2)
				else
					if not flooded then
						flooded = true
						local c = grid.cell(x, z, inside)
						flood(c, inside and open_ or free)
						oi, oj = (c - 1) // NZ - F, (c - 1) % NZ - F
					end
					local c = grid.cell(X[b], Z[b], inside)
					local p, q = (c - 1) // NZ - oi, (c - 1) % NZ - oj
					d = p >= 0 and q >= 0 and p < WIDE and q < WIDE and spent[p * WIDE + q + 1] or 99
				end
				-- two squares straight on is only two steps of one
				if d <= FAR and (d <= 11 or (i - ai) % 2 ~= 0 or (j - aj) % 2 ~= 0) then
					table.insert(list, b)
					table.insert(long, math.max(1, d))
					table.insert(by, (i - ai) * PAD + j - aj)
					if d <= 11 and math.abs(X[b] - x) < 9 and math.abs(Z[b] - z) < 9 then table.insert(close, b) end
				end
			end
		end
	end
	rawset(links, a, list)
	rawset(near, a, close)
	steps[a] = long
	jumps[a] = by
end
setmetatable(near :: any, { __index = function(_, a) link(a) return rawget(near, a) end })
setmetatable(links :: any, { __index = function(_, a) link(a) return rawget(links, a) end })

-- one square's map: how far on foot to each square around it (255: that far or more), then what can be seen from it (0 not looked yet, 1 no, 2 yes)
local maps: { [number]: buffer }, old: { [number]: buffer } = {}, {}
local many = 0
local cost = table.create(PAD * PAD, 0)
local rows: { { number } } = {}
local ends = table.create(256, 0)
for i = 1, 256 do rows[i] = {} end
local function map(a: number): buffer
	local m = old[a]
	if not m then
		m = buffer.create(AREA * 2)
		buffer.fill(m, 0, 255, AREA)
		local ai, aj = (a - 1) // MZ, (a - 1) % MZ
		for i = 0, PAD - 1 do
			local gi = ai + i - R - 2
			local ok = i > 1 and i < PAD - 2 and gi >= 0 and gi < MX
			for j = 0, PAD - 1 do
				local gj = aj + j - R - 2
				cost[i * PAD + j + 1] = ok and j > 1 and j < PAD - 2 and gj >= 0 and gj < MZ and 250 or -1
			end
		end
		for i = 1, 256 do ends[i] = 0 end
		local first = (R + 2) * PAD + R + 2 -- counted from 0
		local base = a - (R + 2) * MZ - (R + 2) -- the square that place 0 would be
		cost[first + 1] = 0
		rows[1][1], ends[1] = first, 1
		for g = 0, 249 do
			local row = rows[g + 1]
			local i = 1
			while i <= ends[g + 1] do
				local w = row[i]
				i += 1
				local here = cost[w + 1]
				if here // 1 == g then
					local wi, wj = w // PAD, w % PAD
					local c = base + wi * MZ + wj
					buffer.writeu8(m, (wi - 2) * SIDE + wj - 2, math.round(here))
					local by = jumps[c]
					if not by then link(c) by = jumps[c] end
					local long = steps[c]
					for q, k in by do
						local h = here + long[q]
						if h < cost[w + k + 1] then
							cost[w + k + 1] = h
							local t = h // 1 + 1
							local n = ends[t] + 1
							ends[t] = n
							rows[t][n] = w + k
						end
					end
				end
			end
		end
	end
	many += 1
	if many > KEEP then
		-- the ones nobody asked for since last time are forgotten
		old, maps, many = maps, {}, 1
	end
	maps[a] = m
	return m
end

local Ways = { x = X, z = Z, near = near, at = at }

local function slot(a: number, b: number): number?
	local di, dj = (b - 1) // MZ - (a - 1) // MZ + R, (b - 1) % MZ - (a - 1) % MZ + R
	if di < 0 or dj < 0 or di >= SIDE or dj >= SIDE then return nil end
	return di * SIDE + dj
end

-- studs on foot (255: that far or more).  The one that stays the same while you ask about many goes first
function Ways.far(a: number, b: number): number
	local i = slot(a, b)
	if not i then return 255 end
	local m = maps[a]
	if m then return buffer.readu8(m, i) end
	m = maps[b]
	if m then return buffer.readu8(m, AREA - 1 - i) end
	return buffer.readu8(map(a), i)
end
-- the same, but if he doesn't know the way yet he guesses instead of working it out
function Ways.about(a: number, b: number): number
	local i = slot(a, b)
	if i then
		local m = maps[a]
		if m then return buffer.readu8(m, i) end
		m = maps[b]
		if m then return buffer.readu8(m, AREA - 1 - i) end
	end
	local x, z = X[a] - X[b], Z[a] - Z[b]
	return math.min(255, math.sqrt(x * x + z * z) * 1.35)
end
function Ways.sees(a: number, b: number): boolean
	local i = slot(a, b)
	if not i then return Place.clear(X[a], Z[a], X[b], Z[b], nil, true) end
	local m, n = maps[a], maps[b]
	if not m and not n then return Place.clear(X[a], Z[a], X[b], Z[b], nil, true) end
	local v = m and buffer.readu8(m, AREA + i) or 0
	if v == 0 and n then v = buffer.readu8(n, AREA * 2 - 1 - i) end
	if v == 0 then
		v = Place.clear(X[a], Z[a], X[b], Z[b], nil, true) and 2 or 1
		if m then buffer.writeu8(m, AREA + i, v) end
		if n then buffer.writeu8(n, AREA * 2 - 1 - i, v) end
	end
	return v == 2
end

-- a square no more than so many squares away from this one, and one whose map he has if that can be done: then going there costs him no thought
function Ways.some(random: any, a: number, reach: number): number
	local i, j = (a - 1) // MZ, (a - 1) % MZ
	local i0, i1, j0, j1 = math.max(0, i - reach), math.min(MX - 1, i + reach), math.max(0, j - reach), math.min(MZ - 1, j + reach)
	local k, of = a, kind(a) == OFFICE and OFFICE or 0
	for _ = 1, 6 do
		k = random:NextInteger(i0, i1) * MZ + random:NextInteger(j0, j1) + 1
		if maps[k] and kind(k) == of then return k end
	end
	-- in the middle of a pool there may be nothing else around
	for _ = 1, 20 do
		if kind(k) == of then return k end
		k = random:NextInteger(i0, i1) * MZ + random:NextInteger(j0, j1) + 1
	end
	return kind(k) == of and k or a
end

-- gets the maps around him ready before he needs them: first how the squares hang together, then the maps.  Stops after so many seconds and carries on next time.  True: all of them are there
local function rings(far: number): { { number } }
	local ring: { { number } } = {}
	for i = -far, far do for j = -far, far do table.insert(ring, { i, j, i * i + j * j }) end end
	table.sort(ring, function(p, q) return p[3] < q[3] or p[3] == q[3] and p[1] * 100 + p[2] < q[1] * 100 + q[2] end)
	return ring
end
type Warm = { ring: { { number } }, wide: { { number } }, centre: number, upTo: number, linked: number }
local function around(far: number): Warm return { ring = rings(far), wide = rings(far + R + 1), centre = 0, upTo = 1, linked = 1 } end
local his, yours, its, still = around(9), around(3), around(8), around(9) -- squares: around him, around whoever he is after, around whoever the Familiar is after, and around the Still Life
function Ways.warm(x: number, z: number, time: number, you: boolean?, it: boolean?, office: boolean?): boolean
	local w = office and still or it and its or you and yours or his
	local a = at(x, z)
	local of = kind(a) == OFFICE and OFFICE or 0
	if a ~= w.centre then w.centre, w.upTo, w.linked = a, 1, 1 end
	if w.upTo > #w.ring then return true end
	local t0 = os.clock()
	local i, j = (a - 1) // MZ, (a - 1) % MZ
	while w.linked <= #w.wide do
		local s = w.wide[w.linked]
		local p, q = i + s[1], j + s[2]
		if p >= 0 and q >= 0 and p < MX and q < MZ then
			local k = p * MZ + q + 1
			if not jumps[k] then
				if os.clock() - t0 > time then return false end
				link(k)
			end
		end
		w.linked += 1
	end
	while w.upTo <= #w.ring do
		local s = w.ring[w.upTo]
		local p, q = i + s[1], j + s[2]
		if p >= 0 and q >= 0 and p < MX and q < MZ then
			local k = p * MZ + q + 1
			if not maps[k] and kind(k) == of then
				if os.clock() - t0 > time then return false end
				map(k)
			end
		end
		w.upTo += 1
	end
	return true
end
-- how all the squares of the whole place hang together, a little at a time while a server is young.  True: he knows all of it
local learnt = 0
function Ways.study(time: number): boolean
	local t0 = os.clock()
	while learnt < MX * MZ do
		if not jumps[learnt + 1] then
			if os.clock() - t0 > time then return false end
			link(learnt + 1)
		end
		learnt += 1
	end
	return true
end
-- does he know the ways from here already?
function Ways.known(a: number): boolean return maps[a] ~= nil end

-- the squares to go through from a to b, where standing in a square costs dear(square) times as much
function Ways.route(a: number, b: number, dear: (number) -> number): { number }
	local g, back, shut = { [a] = 0 }, {}, {}
	local open = { a }
	while #open > 0 do
		local bi, best = 1, math.huge
		for i, c in open do
			local f = g[c] + Ways.far(b, c)
			if f < best then best, bi = f, i end
		end
		local c = open[bi]
		open[bi] = open[#open]
		open[#open] = nil
		if c == b then break end
		if not shut[c] then
			shut[c] = true
			local list = links[c]
			local long = steps[c]
			for i, n in list do
				if not shut[n] and Ways.far(b, n) < 255 then
					local q = g[c] + long[i] * dear(n)
					if q < (g[n] or math.huge) then
						if not g[n] then table.insert(open, n) end
						g[n], back[n] = q, c
					end
				end
			end
		end
	end
	local out, c = {}, b
	while c and c ~= a do
		table.insert(out, 1, c)
		c = back[c]
	end
	return out
end

return Ways
