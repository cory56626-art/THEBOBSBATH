--!strict
--!native
-- The abandoned office: a whole floor of one, 96 by 96 metres, in the north east corner of the building, where the yellow rooms end.  Somebody has moved out of it, mostly.
-- Its windows are the only light there is, and there is nothing outside them: when the electricity fails the daylight goes out as well.
-- It takes up four pieces of the map.  The rooms are rectangles of 12 stud squares that fill all of it (ROOMS); between two of them there is a wall, and WAYS says where you get through.
-- Every room can be left two ways.  Plain numbers only, in studs.  Rooms lays it out, client Halls and server Build put it up; the shapes are made by tools/office_shapes.py
local Middles = require(script.Parent.OfficeMiddles)
local TellyMiddles = require(script.Parent.TellyMiddles)
local Office = { px = 8, pz = 0, side = 2 } -- its first piece, and how many of them in a row
local PIECE, C, H = 144, 12, 9.15
local N = Office.side * PIECE // C -- squares from one side to the other
local X0, Z0, SIZE = Office.px * PIECE, Office.pz * PIECE, Office.side * PIECE
local OPEN, WALL, GAP, GATE, LEAF, LOCK = 0, 1, 2, 3, 7, 8 -- as in Rooms
local GATE0, GATE1 = 6, 11.712 -- where in its square a way in is
local HALF, CAP, LEAFWIDE = 0.3, 0.288, 3.84 -- as in Rooms
local PI = math.pi
Office.x, Office.z, Office.w, Office.d = X0, Z0, SIZE, SIZE
Office.area = { X0, Z0, X0 + SIZE, Z0 + SIZE }

function Office.of(px: number, pz: number): boolean return px >= Office.px and px < Office.px + Office.side and pz >= Office.pz and pz < Office.pz + Office.side end
function Office.inside(x: number, z: number): boolean return x > X0 and z > Z0 and x < X0 + SIZE and z < Z0 + SIZE end

-- THE WAYS IN, by squares from its north west corner.  East and north of it there is nothing any more.  The two at 21 and 22 come out of the courtyard (Finds)
local WEST, SOUTH = { 3, 10, 21, 22 }, { 3, 10, 15, 20 }
Office.ways = {} :: { { number } } -- x, z, which way is out
for _, k in WEST do table.insert(Office.ways, { X0, Z0 + k * C + (GATE0 + GATE1) / 2, -1, 0 }) end
for _, k in SOUTH do table.insert(Office.ways, { X0 + k * C + (GATE0 + GATE1) / 2, Z0 + SIZE, 0, 1 }) end
-- what is between a piece and the next one, if either is part of it.  kind 1: the next one east, 2: south
function Office.gates(px: number, pz: number, kind: number): { number }?
	local a, b = Office.of(px, pz), Office.of(px + (kind == 1 and 1 or 0), pz + (kind == 2 and 1 or 0))
	if not a and not b then return nil end
	if a and b then return table.create(12, OPEN) end
	local out = table.create(12, WALL)
	local from = kind == 1 and (pz - Office.pz) * 12 or (px - Office.px) * 12
	for _, k in kind == 1 and WEST or SOUTH do
		if k >= from and k < from + 12 then out[k - from + 1] = GATE end
	end
	return out
end
-- how much of it there is in the yellow rooms in front of it already: 0 nothing, 1 you are at the door.  The wallpaper gets paler the nearer you come
function Office.near(x: number, z: number): number
	local best = math.huge
	for _, w in Office.ways do best = math.min(best, (w[1] - x) ^ 2 + (w[2] - z) ^ 2) end
	return math.clamp(1 - (math.sqrt(best) - 8) / 78, 0, 1)
end

-- THE ROOMS: name, from which square to which
type Room = { name: string, i0: number, j0: number, i1: number, j1: number }
local rooms: { Room } = {}
local which: { [number]: Room } = {}
Office.rooms = rooms
for _, r in {
	{ "hall", 19, 0, 23, 13 }, -- the long one from the picture: nothing in it but the windows
	{ "first", 16, 0, 18, 2 }, { "second", 16, 3, 18, 5 }, { "third", 16, 6, 18, 8 }, { "fourth", 16, 9, 18, 10 }, { "fifth", 16, 11, 18, 13 },
	{ "boss", 16, 14, 23, 17 }, { "passage", 16, 18, 23, 18 }, { "empty", 16, 19, 23, 23 },
	{ "corridor", 15, 0, 15, 23 }, { "cubicles", 5, 0, 14, 9 }, { "files", 0, 0, 4, 6 }, { "copies", 0, 7, 4, 9 },
	{ "cross", 0, 10, 14, 10 }, { "meeting", 5, 11, 9, 14 }, { "kitchen", 10, 11, 14, 16 }, { "store", 0, 11, 4, 16 }, { "closet", 5, 15, 9, 16 },
	{ "lobby", 0, 17, 6, 23 }, { "south", 7, 17, 14, 17 }, { "training", 7, 18, 14, 23 },
} :: { { any } } do
	local room = { name = r[1], i0 = r[2], j0 = r[3], i1 = r[4], j1 = r[5] }
	table.insert(rooms, room)
	for i = room.i0, room.i1 do for j = room.j0, room.j1 do which[i * N + j] = room end end
end
-- which of them that is, by its name
function Office.room(x: number, z: number): string?
	if not Office.inside(x, z) then return nil end
	local r = which[(x - X0) // C * N + (z - Z0) // C]
	return r and r.name
end
-- between two of them.  The wall on the west side of a square ("w") or on its north side ("n"), and what is in it instead.
-- door, shut or open: as everywhere else.  locked: a door nobody gets open.  gap: 5.7 studs.  wide: the whole square.  glass: a wall up to your hips and a window over it.  mirror: the same, but black from the other side
local WAYS: { [string]: { { any } } } = {
	w = {
		{ 19, 1, "door" }, { 19, 3, "glass" }, { 19, 4, "gap" }, { 19, 7, "open" }, { 19, 8, "glass" }, { 19, 9, "gap" }, { 19, 12, "door" },
		{ 16, 2, "open" }, { 16, 5, "door" }, { 16, 6, "door" }, { 16, 10, "door" }, { 16, 12, "gap" }, { 16, 15, "locked" }, { 16, 18, "wide" }, { 16, 21, "door" },
		{ 15, 1, "gap" }, { 15, 5, "wide" }, { 15, 8, "door" }, { 15, 10, "wide" }, { 15, 12, "open" }, { 15, 15, "gap" }, { 15, 17, "wide" }, { 15, 19, "locked" }, { 15, 22, "open" },
		{ 5, 1, "gap" }, { 5, 5, "locked" }, { 5, 8, "gap" }, { 10, 13, "door" }, { 5, 15, "door" }, { 7, 17, "wide" }, { 7, 20, "gap" },
	},
	n = {
		{ 20, 14, "wide" }, { 22, 14, "gap" }, { 18, 18, "door" }, { 22, 18, "gap" }, { 17, 19, "gap" }, { 21, 19, "wide" },
		{ 2, 7, "gap" }, { 1, 10, "locked" }, { 6, 10, "wide" }, { 11, 10, "gap" },
		{ 5, 11, "open" }, { 6, 11, "mirror" }, { 7, 11, "mirror" }, { 8, 11, "mirror" }, { 12, 11, "gap" }, { 1, 11, "door" },
		{ 3, 17, "gap" }, { 9, 17, "door" }, { 11, 17, "gap" }, { 9, 18, "gap" }, { 12, 18, "door" },
	},
}
local ways: { [string]: { [number]: string } } = { w = {}, n = {} }
for side, list in WAYS do for _, q in list do ways[side][q[1] * N + q[2]] = q[3] end end

-- what is between the squares of a piece, the way Rooms has it: to the east of each of them, and to the south
function Office.grid(px: number, pz: number): ({ number }, { number })
	local V, H = table.create(144, OPEN), table.create(144, OPEN)
	local i0, j0 = (px - Office.px) * 12, (pz - Office.pz) * 12
	local function between(a: number, b: number, side: string, at: number): number
		if which[a] == which[b] then return OPEN end
		local how = ways[side][at]
		return how == nil and WALL or how == "wide" and OPEN or (how == "glass" or how == "mirror") and WALL or (how == "gap") and GAP or how == "locked" and LOCK or LEAF
	end
	for i = 0, 11 do
		for j = 0, 11 do
			local k, a = i * 12 + j + 1, (i0 + i) * N + j0 + j
			V[k] = i0 + i < N - 1 and between(a, a + N, "w", a + N) or WALL
			H[k] = j0 + j < N - 1 and between(a, a + 1, "n", a + 1) or WALL
		end
	end
	return V, H
end

-- WHAT IT IS MADE OF, by piece
type Part = { walls: { any }, pillars: { any }, low: { any }, lamps: { any }, solids: { any } }
local parts: { [number]: Part } = {}
for a = 0, Office.side * Office.side - 1 do parts[a] = { walls = {}, pillars = {}, low = {}, lamps = {}, solids = {} } end
-- what stands exactly on the line belongs to the piece before it
local function at(x: number, z: number): Part
	local a, b = math.clamp(math.ceil(x / PIECE) - 1, 0, Office.side - 1), math.clamp(math.ceil(z / PIECE) - 1, 0, Office.side - 1)
	return parts[a * Office.side + b]
end
function Office.part(px: number, pz: number): Part return parts[(px - Office.px) * Office.side + pz - Office.pz] end

local PAINT, SKIN = { 205, 214, 224 }, { 190, 199, 208 } -- the walls in the picture: nearly white, a bit blue; and the ones round the hall
Office.paint = PAINT
type More = { [string]: any }?
local function box(x0: number, z0: number, x1: number, z1: number, more: More): any
	local b: any = { X0 + x0, Z0 + z0, X0 + x1, Z0 + z1 }
	if more then for k, v in more do b[k] = v end end
	return b
end
local function wall(x0: number, z0: number, x1: number, z1: number, more: More): any
	local b = box(x0, z0, x1, z1, more)
	b.kind, b.tint = b.kind or "drywall", b.tint or PAINT
	table.insert(at((x0 + x1) / 2, (z0 + z1) / 2).walls, b)
	return b
end
local function solid(kind: string, x0: number, z0: number, x1: number, z1: number, more: More): any
	local b = box(x0, z0, x1, z1, more)
	b.kind, b.mask = kind, b.mask or 15
	table.insert(at((x0 + x1) / 2, (z0 + z1) / 2).solids, b)
	return b
end
-- you walk round it and see over it.  guard: nobody sees it, but it stops you
local function low(x0: number, z0: number, x1: number, z1: number, y1: number, guard: boolean?)
	local b = box(x0, z0, x1, z1, { low = true, y1 = y1 })
	table.insert(at((x0 + x1) / 2, (z0 + z1) / 2).low, b)
	if guard ~= false then solid("guard", x0, z0, x1, z1, { y0 = 0, y1 = math.max(y1, 6) }) end
end
-- it stops you, and every look
local function block(x0: number, z0: number, x1: number, z1: number, y1: number) wall(x0, z0, x1, z1, { kind = "guard", y0 = 0, y1 = y1, place = true }) end
-- a shape, by the spot it stands on
local function stand(shape: string, x: number, y: number, z: number, yaw: number, more: More): any
	local m = Middles[shape] or TellyMiddles[shape]
	assert(m, shape)
	local c, s = math.cos(yaw), math.sin(yaw)
	local r = more and more.r or 4
	local px, pz = x + m[1] * c + m[3] * s, z - m[1] * s + m[3] * c
	local b = solid("thing", x - r, z - r, x + r, z + r, more)
	b.shape, b.x, b.y, b.z, b.yaw, b.tip, b.roll, b.solid = shape, X0 + px, y + m[2], Z0 + pz, yaw, b.tip or 0, b.roll or 0, false
	return b
end
-- one lying about: its middle, and how it is turned
local function lie(shape: string, x: number, y: number, z: number, yaw: number, tip: number, roll: number, more: More): any
	local r = more and more.r or 4
	local b = solid("thing", x - r, z - r, x + r, z + r, more)
	b.shape, b.x, b.y, b.z, b.yaw, b.tip, b.roll, b.solid = shape, X0 + x, y, Z0 + z, yaw, tip, roll, false
	return b
end
-- with the dark it stands in, and something to bump into
local function put(shape: string, x: number, z: number, yaw: number, w: number, d: number, y1: number, more: More): any
	local b = stand(shape, x, 0, z, yaw, more)
	b.foot = { w, d }
	local c, s = math.abs(math.cos(yaw)), math.abs(math.sin(yaw))
	local a, e = (w * c + d * s) / 2, (w * s + d * c) / 2
	if y1 > 5 then block(x - a, z - e, x + a, z + e, y1) elseif y1 > 0 then low(x - a, z - e, x + a, z + e, y1) end
	return b
end

-- THE WALLS.  along: x for the ones that run north and south
local function between(side: string, line: number, from: number, to: number)
	local flat = side == "n" -- runs along x
	local a: number? = nil
	local b = 0
	local mid = line * C
	local function up(p: number, q: number, more: More): any
		if flat then return wall(p, mid - HALF, q, mid + HALF, more) end
		return wall(mid - HALF, p, mid + HALF, q, more)
	end
	local function done()
		if a and b - a > 0.05 then up(a, b) end
		a = nil
	end
	for k = from, to do
		local i, j = flat and k or line, flat and line or k
		local one, two = which[i * N + j], which[(flat and i or i - 1) * N + (flat and j - 1 or j)]
		local how = one ~= two and (ways[side][i * N + j] or "wall") or nil
		if k % 12 == 0 then done() end -- never across two pieces
		local z0, z1 = k * C, (k + 1) * C
		-- a wall goes on into the one it meets
		if how == nil or how == "wide" then
			done()
		elseif how == "wall" then
			a = a or (k == from and z0 or z0 - CAP)
			b = z1 + (k == to and 0 or CAP)
		else
			a = a or (k == from and z0 or z0 - CAP)
			if how == "gap" then
				local o = k % 2 == 0 and 2.4 or 3.9
				b = z0 + o
				done()
				a, b = z0 + o + 5.7, z1 + CAP
			elseif how == "door" or how == "open" or how == "locked" then
				local o = (k % 2 == 0 and 5.25 or 6.75) - LEAFWIDE / 2
				b = z0 + o
				done()
				local d = up(z0 + o, z0 + o + LEAFWIDE, { state = how == "open" and ((i + j) % 2 == 0 and 1 or -1) or 0, hinge = (i * 3 + j) % 2 == 0 and 1 or -1, wide = 94, over = true, lock = how == "locked" or nil })
				d.kind, d.tint = nil, { 150, 158, 164 }
				a, b = z0 + o + LEAFWIDE, z1 + CAP
			else
				-- a window in a wall
				local p, q = z0 + 1.5, z1 - 1.5
				b = p
				done()
				if how == "glass" then
					local w = flat and box(p, mid - HALF, q, mid + HALF, { low = true, y1 = 2.8, half = true }) or box(mid - HALF, p, mid + HALF, q, { low = true, y1 = 2.8, half = true })
					w.kind, w.tint = "pane", PAINT
					table.insert(at(flat and (p + q) / 2 or mid, flat and mid or (p + q) / 2).walls, w)
				else
					up(p, q, { kind = "pane", black = true })
				end
				a, b = q, z1 + CAP
			end
		end
	end
	done()
end
for line = 1, N - 1 do
	between("w", line, 0, N - 1)
	between("n", line, 0, N - 1)
end

-- THE WINDOWS, on the two sides where the building ends.  One to a square, 9.4 wide.  What shines stands outside, so the blinds throw their own shadows.
-- lit: 1 daylight, 0 somebody has painted it black, 2 it flickers, which daylight has no business doing
local DEEP, SILL, HEAD, SIDEWAYS = 1.1, 2.35, 7.85, 1.3
Office.sill, Office.head = SILL, HEAD
local DAY = { 0.68, 0.8, 0.95 } -- what is left of a day
Office.windows = {} :: { any }
local LIT: { [string]: { [number]: number } } = {
	east = { [0] = 1, 1, 1, 1, 1, 1, 0, 1, 1, 2, 1, 1, 1, 1, 0, 1, 1, 1, 0, 0, 1, 0, 2, 0 },
	north = { [0] = 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 2, 0, 0, 0, 1, 1, 0, 1, 1, 1, 1, 1, 1 },
}
local function outside(side: string)
	local east = side == "east"
	local function up(p: number, q: number, in_: number, out: number, kind: string, more: More): any
		-- in_, out: how far in from the edge of the building
		if east then return solid(kind, SIZE - in_, p, SIZE - out, q, more) end
		return solid(kind, p, out, q, in_, more)
	end
	for k = 0, N - 1 do
		local a, b = k * C, (k + 1) * C
		local w0, w1 = a + SIDEWAYS, b - SIDEWAYS
		local lit = LIT[side][k]
		local face = east and 1 or 8 -- which side of it you see
		-- all of it stops you; what you see is over and under the window, and between two of them
		if east then wall(SIZE - DEEP, a, SIZE, b, { kind = "guard", y0 = 0, y1 = H, place = true }) else wall(a, 0, b, DEEP, { kind = "guard", y0 = 0, y1 = H, place = true }) end
		up(a, b, DEEP, 0, "drypiece", { y0 = 0, y1 = SILL, mask = face, tint = SKIN, foot = true })
		up(a, b, DEEP, 0, "drypiece", { y0 = HEAD, y1 = H, mask = face, tint = SKIN })
		up(a, w0, DEEP, 0, "drypiece", { y0 = SILL, y1 = HEAD, mask = east and 1 + 8 or 2 + 8, tint = SKIN })
		up(w1, b, DEEP, 0, "drypiece", { y0 = SILL, y1 = HEAD, mask = east and 1 + 4 or 1 + 8, tint = SKIN })
		local m = (a + b) / 2
		local blind = lit == 0 and 0 or 1 + (k * 5 + (east and 0 or 2)) % 4
		local x, z = east and SIZE - DEEP + 0.35 or m, east and m or DEEP - 0.35
		if blind > 0 then stand("Blind" .. blind, x, SILL, z, east and -PI / 2 or 0, { r = 5, far = false }) end
		-- the frame, and what is behind it
		stand("Sash", east and SIZE - 0.3 or m, SILL, east and m or 0.3, east and -PI / 2 or 0, { r = 5, far = true })
		if lit == 0 then
			up(w0, w1, 0.16, 0.08, "dark", { y0 = SILL, y1 = HEAD })
		else
			local l: any = { X0 + (east and SIZE - DEEP - 0.6 or m), Z0 + (east and m or DEEP + 0.6), lit, y = (SILL + HEAD) / 2, window = true, east = east, k = k, w = w1 - w0, high = HEAD - SILL,
				px = X0 + (east and SIZE - 0.1 or m), pz = Z0 + (east and m or 0.1), glow = { power = 0.6, range = 40, color = DAY, far = 3 } }
			table.insert(at(east and SIZE or m, east and m or 1).lamps, l)
			table.insert(Office.windows, l)
		end
	end
end
outside("east")
outside("north")
-- something very big goes by outside, now and then.  How much of window k's light it takes away just now.  The same for everybody
function Office.shade(east: boolean, k: number, now: number): number
	local EVERY, FAST = 97, 0.34 -- seconds from one time to the next, and from one window to the next
	local n = now // EVERY
	local u = now - n * EVERY - 20 - (n * 37) % 41
	local along = east and k or -1 - (N - 1 - k) -- from the south up the east side, and round the corner
	local at_ = (N - along) * FAST
	local d = math.abs(u - at_) / (FAST * 1.5)
	return d < 1 and (1 - d * d) ^ 2 * 0.9 or 0
end

-- THE OTHER LAMPS.  Nearly all of them are dead.  i, j: the square
local function lamp(i: number, j: number, how: number)
	local x, z = X0 + (i + 0.5) * C, Z0 + (j + 0.5) * C
	table.insert(at((i + 0.5) * C, (j + 0.5) * C).lamps, { (math.floor(x / 3.6) + 0.5) * 3.6, (math.floor(z / 1.8) + 0.5) * 1.8, how, cold = true })
end
local ON: { [number]: number } = {}
for _, q in {
	{ 15, 3, 1 }, { 15, 9, 2 }, { 15, 14, 1 }, { 15, 20, 1 }, { 2, 10, 1 }, { 8, 10, 1 }, { 13, 10, 2 }, { 10, 17, 1 }, { 20, 18, 2 }, { 3, 18, 1 }, { 1, 21, 1 }, { 5, 21, 1 }, { 3, 23, 1 },
	{ 6, 0, 1 }, { 14, 3, 1 }, { 11, 9, 2 }, { 5, 9, 1 }, { 2, 3, 1 }, { 1, 8, 2 }, { 12, 12, 1 }, { 11, 15, 1 }, { 7, 13, 1 }, { 2, 13, 2 }, { 8, 16, 1 }, { 9, 20, 1 }, { 13, 22, 1 }, { 18, 21, 1 }, { 22, 20, 2 },
	{ 17, 12, 1 }, { 20, 23, 1 },
} do ON[q[1] * N + q[2]] = q[3] end
for i = 0, N - 1 do
	for j = 0, N - 1 do
		local r = which[i * N + j]
		if r.name == "hall" and i % 2 == 0 then continue end -- as few as there are in the picture
		lamp(i, j, ON[i * N + j] or 0)
	end
end

-- THE FURNITURE.  x, z in studs from the north west corner of the office
local function desk(x: number, z: number, yaw: number, more: string?)
	put("Desk", x, z, yaw, 5.2, 2.5, 2.6)
	local c, s = math.cos(yaw), math.sin(yaw)
	local function on(shape: string, dx: number, dz: number, turn: number, y: number?) stand(shape, x + dx * c + dz * s, y or 2.52, z - dx * s + dz * c, yaw + turn) end
	if more == "full" then
		on("Screen", -0.5, 0.35, 0.12)
		on("Keys", -0.5, -0.65, 0.05)
		on("Phone", 1.7, 0.1, -0.35)
	elseif more == "screen" then
		on("Screen", 0.3, 0.3, -0.2)
	elseif more == "phone" then
		on("Phone", 1.2, -0.2, 0.9)
	elseif more == "papers" then
		on("Papers", 0.4, -0.2, 0.3)
	end
end
local function chair(x: number, z: number, yaw: number) put("Chair", x, z, yaw, 2.1, 2.1, 3.3) end
local function cabinets(x: number, z: number, yaw: number, n: number, dx: number, dz: number, drawer: number?)
	-- a row of them, as one thing to bump into
	for k = 0, n - 1 do
		local b = stand(k == drawer and "Cabinet2" or "Cabinet", x + dx * 1.62 * k, 0, z + dz * 1.62 * k, yaw)
		b.foot = { 1.6, 2.1 }
	end
	local w, d = dx ~= 0 and 1.62 * n or 2.1, dz ~= 0 and 1.62 * n or 2.1
	local mx, mz = x + dx * 1.62 * (n - 1) / 2, z + dz * 1.62 * (n - 1) / 2
	block(mx - w / 2, mz - d / 2, mx + w / 2, mz + d / 2, 5.1)
end

-- the hall.  One chair, and it has been looking out of the window for a long time
chair(266, 76, -PI / 2 + 0.12)
stand("Tile", 238, 0, 31, 0.5, { r = 2 })
solid("hole", 236.4, 28.8, 240, 32.4, { y0 = H - 0.04, y1 = H })
stand("Cable", 238.4, H, 30.4, 0.3, { r = 2 })
stand("Papers", 251, 0, 118, 0.7, { r = 2 })
stand("Papers", 246.5, 0, 121.5, 2.1, { r = 2 })

-- five offices for one person each.  In every one of them one thing is wrong, and it gets worse the further you go
desk(208, 14, PI, "full") chair(208.5, 18.6, 0.2) cabinets(194.5, 6, -PI / 2, 3, 0, 1)
-- in the second somebody has pushed the desk up to the door, and then changed their mind
desk(200, 66.6, -PI / 2, "phone") lie("Chair", 205, 1.1, 64, 0.7, 0, PI / 2) cabinets(207, 70.5, 0, 4, 1, 0, 1)
-- in the third everything is there twice
desk(204, 82, PI, "full") desk(214, 82, PI, "full") chair(204, 86.6, 0.1) chair(214, 86.6, 0.1)
-- the fourth: the chair is on the desk, and the phone is off the hook
desk(206, 120, PI, "phone") stand("Chair", 205, 2.54, 120, 2.4)
-- the fifth: desks all the way up to the ceiling
do
	local x, z = 218, 158
	put("Desk", x, z, 0, 5.2, 2.5, 8)
	stand("Desk", x, 2.54, z, 0.05) stand("Desk", x, 5.08, z, -0.04)
	chair(207, 150, 2.2)
end

-- the boss: one big desk in the middle of far too much carpet, and everything in the room faces it
desk(252, 190, PI, "phone")
chair(252, 195, 0)
for k = -2, 2 do put("Seat", 252 + k * 4.4, 176 - math.abs(k) * 0.7, PI, 1.7, 1.8, 2.9) end
cabinets(198, 214.6, 0, 6, 1, 0)

-- the cubicles: nine blocks of four.  The screens are as high as your eyes: duck, and nobody sees you over them.  He looks down into them
local function screen(x0: number, z0: number, x1: number, z1: number)
	local flat = x1 - x0 > z1 - z0
	local w = flat and box(x0, z0 - 0.14, x1, z0 + 0.14, { low = true, y1 = 5.15, half = true, kind = "felt" }) or box(x0 - 0.14, z0, x0 + 0.14, z1, { low = true, y1 = 5.15, half = true, kind = "felt" })
	table.insert(at((x0 + x1) / 2, (z0 + z1) / 2).walls, w)
end
for a = 0, 2 do
	for b = 0, 2 do
		local cx, cz = 84 + a * 36, 24 + b * 36
		screen(cx - 11.5, cz, cx + 11.5, cz)
		screen(cx, cz - 11.5, cx, cz + 11.5)
		for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local sx, sz = q[1], q[2]
			local n = a * 12 + b * 4 + (sx + 1) + (sz + 1) // 2
			local zo = cz + sz * 11.5
			screen(math.min(cx, cx + sx * 11.5), zo, math.max(cx, cx + sx * 11.5), zo)
			local xo = cx + sx * 11.5
			-- this one has no way in, and its lamp is on
			local shut = a == 1 and b == 1 and sx == 1 and sz == -1
			screen(xo, math.min(zo, cz + sz * (shut and 0 or 5.6)), xo, math.max(zo, cz + sz * (shut and 0 or 5.6)))
			local yaw = sz > 0 and PI or 0
			if n % 7 ~= 3 then desk(cx + sx * 3.2, cz + sz * 9.6, yaw + PI, shut and "full" or ({ "full", "screen", "papers", "", "phone", "full", "" })[n % 7 + 1]) end
			if n % 5 ~= 2 then chair(cx + sx * (3.4 + n % 3), cz + sz * (5.4 + (n % 2) * 0.5), yaw + (n % 4 - 1.5) * 0.5) end
			if n % 3 == 0 then put("Bin", cx + sx * 1, cz + sz * 7.4, n, 0.9, 0.9, 0) end
			if shut then
				local lx, lz = cx + sx * 3, cz + sz * 8.6
				table.insert(at(lx, lz).lamps, { X0 + lx, Z0 + lz, 1, y = 3.6, glow = { power = 0.7, range = 17, color = { 0.55, 0.75, 1 }, far = 3, round = true } })
				solid("bright", cx + sx * 3.2 - 0.5 - 0.62, cz + sz * 9.05, cx + sx * 3.2 - 0.5 + 0.62 + 1, cz + sz * 9.05 + 0.02, { y0 = 3.05, y1 = 3.95, color = { 190, 220, 255 } })
			end
		end
	end
end

-- the files: rows of cabinets, with room for one between them
for k = 0, 3 do
	cabinets(9.5, 15 + k * 15, 0, 8, 1, 0, k == 1 and 5 or nil)
	cabinets(31, 15 + k * 15, PI, 12, 1, 0, k == 2 and 2 or nil)
end
-- the copies.  All the paper came out at once
put("Copier", 12, 86.2, PI, 4.2, 2.9, 4)
put("Copier", 18, 86.2, PI, 4.2, 2.9, 4)
for k = 0, 8 do stand("Papers", 7 + k * 3.1, 0, 90.5 + (k * 5 % 7) * 1.1, k * 1.9, { r = 2 }) end
cabinets(40, 117.6, 0, 5, 1, 0)

-- the meeting.  Nobody can see in from the corridor, but you see out.  They are all pushed in, except one
put("Table", 90, 157, 0, 20, 5, 2.6)
for k = 0, 3 do chair(80.6 + k * 6.2, 161, 0) chair(80.6 + k * 6.2, 153, PI) end
chair(66.5, 169, PI * 0.75)
put("Board", 114, 176.5, 0.5, 6, 1.4, 0)
low(111, 175, 117, 178, 6)

-- the kitchen: a counter, two machines, round tables.  One of the machines still has something in it
put("Counter", 130, 133.6, PI, 12, 2.3, 2.9)
block(137.2, 132.2, 140.4, 135, 6)
stand("Fridge2", 138.8, 0, 133.7, PI)
put("Vending", 122.1, 150, -PI / 2, 3.2, 2.9, 6.6)
put("Vending", 122.1, 146, -PI / 2, 3.2, 2.9, 6.6)
put("Cooler", 122.2, 155, -PI / 2, 1.3, 1.3, 4.2)
Office.vending = { X0 + 122.1, Z0 + 150, 1, 0 } -- it still works: where it stands, and which way it looks
for _, q in { { 146, 160 }, { 160, 148 }, { 158, 176 }, { 142, 178 } } do
	put("Round", q[1], q[2], 0, 3.6, 3.6, 2.6)
	for k = 0, 2 do
		local a = k * 2.1 + q[1]
		put("Seat", q[1] + math.sin(a) * 3.5, q[2] + math.cos(a) * 3.5, a, 1.7, 1.7, 2.9)
	end
end

-- the store: shelves with boxes on them
for k = 0, 2 do
	local z = 150 + k * 15
	for n = 0, 3 do
		stand("Rack", 15.5 + n * 8.1, 0, z, 0, { r = 5 }).foot = { 8, 2.6 }
		for q = 0, 2 do if (n + q + k) % 3 > 0 then stand("Carton", 13.2 + n * 8.1 + q * 2.4, 0.5 + ((n + q) % 3) * 2.3, z, (q - 1) * 0.1) end end
	end
	block(11.5, z - 1.3, 43.8, z + 1.3, 7.4)
end
put("Carton", 50, 176, 0.4, 2.1, 2.1, 1.7) put("Carton", 52.4, 178.6, 1.1, 2.1, 2.1, 1.7) stand("Carton", 51, 1.62, 177, 0.1)

-- the closet: brooms, and a desk where nobody should have to sit
desk(72, 183, PI, "full") chair(72, 187.4, 0)
put("Rack", 106, 183, 0, 8, 2.6, 7.4)

-- the lobby, where you come in from the yellow rooms: somebody should be sitting here
put("Reception", 44, 262, -PI / 2, 11, 3.2, 3.7)
chair(49.5, 262, PI / 2)
for k = 0, 3 do put("Seat", 81.9, 230.5 + k * 2.3, PI / 2, 1.7, 1.8, 2.9) end
put("Plant", 76, 280, 0, 1.9, 1.9, 0) low(75, 279, 77, 281, 4)
put("Plant", 76, 212, 1, 1.9, 1.9, 0) low(75, 211, 77, 213, 4)

-- the training room: every seat turned to the wall at the back
for i = 0, 6 do
	for j = 0, 3 do
		if (i * 3 + j * 5) % 11 ~= 4 then put("Seat", 104 + i * 8, 238 + j * 8, 0, 1.7, 1.8, 2.9) end
	end
end
put("Board", 158, 283, 0.1, 6, 1.4, 0)
low(155, 281.8, 161, 284.4, 6)
-- and what they are turned to: a television on a cart.  It still works, and you can play your tapes on it (Telly)
stand("Cart", 128, 0, 226, PI, { foot = { 4.2, 3.2 } }) low(125.8, 223.6, 130.2, 227.4, 6)
stand("Telly", 128, 0, 226, PI) stand("Recorder", 128, 0, 226, PI)
Office.telly = { X0 + 128, Z0 + 226, PI }
Office.seats = {} :: { { number } } -- where you can sit down in front of it
for _, b in at(128, 250).solids do if b.shape == "Seat" and b.x > X0 + 100 and b.x < X0 + 156 and b.z > Z0 + 230 then table.insert(Office.seats, { b.x, b.z + Middles.Seat[3] * -1, b.yaw }) end end

-- the empty one: moving boxes, and where the desks stood
for _, q in { { 214, 262 }, { 216.4, 263 }, { 215, 259.4 }, { 262, 276 }, { 264.3, 275.4 }, { 228, 244 } } do put("Carton", q[1], q[2], q[1] * 0.7, 2.1, 2.1, 1.7) end
stand("Carton", 215.4, 1.62, 261.8, 0.5)
put("Desk", 272, 262, 0.4, 5.2, 2.5, 2.6) lie("Chair", 266, 1.05, 258, 1, 0, PI / 2)
-- pillars where the floor is widest
for _, q in { { 228, 252 }, { 252, 252 }, { 228, 276 }, { 252, 276 }, { 240, 192 } } do table.insert(at(q[1], q[2]).pillars, box(q[1] - 1.1, q[2] - 1.1, q[1] + 1.1, q[2] + 1.1, { kind = "drywall", tint = PAINT })) end

-- marks on the carpet, darker, where something stood for twenty years
for _, q in { { 204, 246, 5.4, 2.7 }, { 204, 240, 5.4, 2.7 }, { 240, 262, 5.4, 2.7 }, { 246, 262, 5.4, 2.7 }, { 236, 60, 5.4, 2.7 }, { 236, 66, 5.4, 2.7 }, { 236, 72, 5.4, 2.7 }, { 250, 132, 2.7, 5.4 }, { 238, 150, 5.4, 2.7 } } do
	solid("mark", q[1] - q[3] / 2, q[2] - q[4] / 2, q[1] + q[3] / 2, q[2] + q[4] / 2, { y0 = 0, y1 = 0.02 })
end

-- clocks.  All of them have stopped, each at another time
for k, q in { { 191.66, 136, PI / 2 }, { 84, 120.34, PI }, { 160, 131.66, 0 }, { 30, 203.66, 0 } } do stand("Clock", q[1], 6.4, q[2], q[3], { r = 1, turn = k }) end
-- and the way out, over a wall
stand("Exit", 186, 8.45, DEEP + 0.14, PI, { r = 2 })
table.insert(at(186, 2).lamps, { X0 + 186, Z0 + 2, 1, y = 7.8, glow = { power = 0.5, range = 16, color = { 0.3, 1, 0.5 }, far = 3, round = true } })

-- the light where no lamp reaches
Office.mood = { ambient = { 0.135, 0.15, 0.17 }, fog = { 0.034, 0.041, 0.05 }, gone = 560, contrast = 0.1, hush = 0.55 }
-- the carpet: olive, like in the picture, and dry
local OLIVE = { 196, 218, 176 }
function Office.floors(px: number, pz: number): { any }?
	if not Office.of(px, pz) then return nil end
	return { { px * PIECE, pz * PIECE, (px + 1) * PIECE, (pz + 1) * PIECE, "carpet", 4, tint = OLIVE } }
end
Office.ceiling = { 138, 126, 108 }
return Office
