--!strict
--!native
-- The street: a road with street lamps in one enormous yellow room, and at the end of it, back under the low ceiling, the front of a house with its lawn.
-- Three pieces of the building in a row, going south: two of the big room, one with the house.  Behind the house front there are only more yellow rooms.
-- It is all flat and open and Remainder does come here.  What stands about in it is low: you have to walk round it, but everybody sees over it.
-- Plain numbers only, in studs.  Rooms lays it out, client Halls and server Build put it up.
local Street = { px = 4, pz = 5, halls = 2 }
local PIECE, H = 144, 9.15
local TOP = H + 39 -- the ceiling of the big room, a whole number of wallpapers above the doorways
Street.top = TOP
local X0, Z0 = Street.px * PIECE, Street.pz * PIECE -- its corner on the map
local LONG = Street.halls * PIECE
local X1, Z1 = X0 + PIECE, Z0 + LONG -- the end of the road; the yard starts there
local MID = X0 + PIECE / 2 -- the middle of the road
local ROAD, KERB = 11, 11.7
local LINE, IN = 0.3, 0.95 -- the big room's own wall stands against the thin yellow one, from here to here (as far as the pillars on it stick out)
Street.area = { X0, Z0, X1, Z1 } -- the big room
Street.yard = { X0, Z1, X1, Z1 + PIECE }

function Street.of(px: number, pz: number): string?
	if px ~= Street.px or pz < Street.pz or pz > Street.pz + Street.halls then return nil end
	return pz < Street.pz + Street.halls and "hall" or "yard"
end
function Street.inside(x: number, z: number): boolean return x > X0 and x < X1 and z > Z0 and z < Z1 end

-- the ways in, by squares of 12 from the north or west corner of the big room.  Two pieces long, so 24 of them down a side
local WEST, EAST = { 2, 7, 12, 16, 21 }, { 4, 9, 14, 18, 22 }
local NORTH, SOUTH = { 2, 9 }, { 1, 10 }
local OPEN, WALL, GATE = 0, 1, 3 -- as in Rooms
local GATE0, GATE1 = 6, 11.712 -- where in its square a way in is
Street.doors = {} :: { { number } } -- x, z, which way is out
for _, k in WEST do table.insert(Street.doors, { X0, Z0 + k * 12 + 8.856, -1, 0 }) end
for _, k in EAST do table.insert(Street.doors, { X1, Z0 + k * 12 + 8.856, 1, 0 }) end
for _, k in NORTH do table.insert(Street.doors, { X0 + k * 12 + 8.856, Z0, 0, -1 }) end
for _, k in SOUTH do table.insert(Street.doors, { X0 + k * 12 + 8.856, Z1, 0, 1 }) end

-- what is between a piece and the next one, if either is the big room.  kind 1: the next one east, 2: south
function Street.gates(px: number, pz: number, kind: number): { number }?
	local a, b = Street.of(px, pz) == "hall", Street.of(px + (kind == 1 and 1 or 0), pz + (kind == 2 and 1 or 0)) == "hall"
	if not a and not b then return nil end
	local out = table.create(12, WALL)
	if a and b then return table.create(12, OPEN) end
	local list = kind == 1 and (a and EAST or WEST) or (a and SOUTH or NORTH)
	local from = kind == 1 and (pz - Street.pz) * 12 or 0
	for _, k in list do
		if k >= from and k < from + 12 then out[k - from + 1] = GATE end
	end
	if kind == 2 and a then out[6], out[7] = OPEN, OPEN end -- the road goes through
	return out
end

-- THE YARD.  The house front stands along z = FRONT, from the west wall to CORNER; right of it (as you come: left) a hallway leads past it
local ROWS = 5 -- of squares: how deep the yard is
local FRONT, CORNER, DOOR0, DOOR1 = ROWS * 12, 96, 14, 18.4
Street.rows = ROWS
local WINDOW0, WINDOW1, SILL, LINTEL, HEAD = 36, 66, 2.55, 7.65, 8.5
-- which of the squares between the rooms of this piece (V, H as in Rooms) are fixed.  put(kind, i, j, state)
function Street.plan(put: (number, number, number, number) -> ())
	for i = 0, 11 do
		for j = 0, ROWS - 1 do
			if i < 11 then put(1, i, j, OPEN) end
			if j < ROWS - 1 then put(2, i, j, OPEN) end
		end
	end
	for i = 0, 7 do put(2, i, ROWS - 1, i == 1 and 4 or WALL) end
	put(2, 8, ROWS - 1, OPEN)
	for j = ROWS, 11 do
		put(1, 7, j, WALL)
		if j < 11 then put(2, 8, j, OPEN) end
	end
end
Street.door = { DOOR0 - 12, DOOR1 - 12 } -- state 4: the house door, from here to here in its square

type Low = { any } -- x0, z0, x1, z1, low = true: too low to hide behind, too big to walk through
type Thing = any -- kind = "thing": shape, x, y, z, yaw, tip, roll, color, solid
local things: { [number]: { Thing } } = {}
local lows: { [number]: { Low } } = {}
local lamps: { [number]: { any } } = {}
for pz = Street.pz, Street.pz + Street.halls do things[pz], lows[pz], lamps[pz] = {}, {}, {} end
local function piece(z: number): number return math.clamp(z // PIECE, Street.pz, Street.pz + Street.halls) end
local function thing(shape: string, x: number, y: number, z: number, yaw: number, color: { number }, more: { [string]: any }?): Thing
	local t: Thing = { kind = "thing", shape = shape, x = x, y = y, z = z, yaw = yaw, tip = 0, roll = 0, color = color, r = 3 }
	if more then for k, v in more do t[k] = v end end
	table.insert(things[piece(z)], t)
	return t
end
-- guard: it has no body of its own that stops you, so it gets one nobody sees
local function low(x0: number, z0: number, x1: number, z1: number, y1: number, open: boolean?)
	table.insert(lows[piece((z0 + z1) / 2)], { x0, z0, x1, z1, low = true, y1 = y1, guard = not open })
end
-- something long and narrow lying at an angle, as a few straight boxes
local function slant(x: number, z: number, yaw: number, long: number, wide: number, y1: number)
	local n = math.max(1, math.round(long / wide))
	local c, s = math.cos(yaw), math.sin(yaw)
	local h = wide / 2 * math.min(1.16, math.abs(c) + math.abs(s))
	for k = 1, n do
		local d = ((k - 0.5) / n - 0.5) * long
		local a = math.max(0, math.abs(d) + h - long / 2) * 0.5 * math.sign(d)
		local px, pz = x + s * (d - a), z + c * (d - a)
		low(px - h, pz - h, px + h, pz + h, y1, true)
	end
end

-- street lamps down both sides, never two opposite each other
local METAL = { 118, 114, 100 }
for k, z in { 34, 61, 88, 115, 142, 169, 196, 223, 250, 270 } do
	local west = k % 2 == 0
	local side = west and -1 or 1
	local x = MID + side * 17.5
	-- the middle of the shape is 4.175 out along its arm and 8.255 up (tools/street_shapes.py)
	thing("Post", x - side * 4.175, 8.255, Z0 + z, west and 0 or math.pi, METAL, { r = 7, solid = false })
	low(x - 0.34, Z0 + z - 0.34, x + 0.34, Z0 + z + 0.34, 15)
	local at = Z0 + z
	table.insert(lamps[piece(at)], { x - side * 8.75, at, 1, y = 16.14, post = true })
end

-- about twenty fridges across the road, as if somebody had tipped them out.  x, z from the middle of the heap, which way round, and how: 0 on its back, 1 on its side, 2 standing.
-- The heap can be walked round on both sides, and through in places
local FRIDGE, BACK = { 255, 255, 255 }, 1.52 -- the enamel is a picture and brings its own white
local HEAP = 112 -- studs down the road
for _, f in {
	{ -6.7, -2.0, -1.15, 0 }, { -17.9, 7.1, 1.00, 0 }, { -14.0, 5.1, -2.31, 0 }, { 4.5, 4.5, 0.22, 0 }, { 1.3, -1.8, -1.15, 0 }, { 12.1, 2.6, 0.68, 0 }, { 9.2, -3.6, -2.15, 0 },
	{ 15.7, -1.3, 0.10, 0 }, { -7.4, 5.8, -2.25, 0 }, { -12.3, -4.1, 2.89, 0 }, { -18.7, -2.4, -2.86, 0 }, { 18.0, 7.9, -1.95, 0 }, { 9.6, 5.6, 2.40, 1 }, { 13.7, 10.8, -3.08, 1 },
	{ 18.7, -3.1, -1.44, 1 }, { -12.5, 1.0, -0.36, 1 }, { -1.4, 4.3, -2.12, 1 }, { -4.6, 1.5, -2.64, 1 }, { 6.9, -0.8, -2.80, 2 }, { 18.5, 3.0, -0.71, 2 },
} do
	local x, z, yaw, how = MID + f[1], Z0 + HEAP + f[2], f[3], f[4]
	if how == 0 then
		thing("Fridge", x, BACK, z, yaw, FRIDGE, { tip = math.pi / 2, r = 3.6, foot = { 2.9, 6 } })
		slant(x, z, yaw, 6, 2.9, 3)
	elseif how == 1 then
		thing("Fridge", x, 1.45, z, yaw, FRIDGE, { roll = math.pi / 2, r = 3.6, foot = { 6, 2.8 } })
		slant(x, z, yaw + math.pi / 2, 6, 2.8, 2.9)
	else
		thing("Fridge", x, 3.06, z, yaw, FRIDGE, { foot = { 2.9, 2.8 } })
		slant(x, z, yaw, 2.9, 2.9, 6)
	end
end
-- two that landed on top of others
thing("Fridge", MID - 6.7, 4.55, Z0 + HEAP - 2.0, -1.03, FRIDGE, { tip = math.pi / 2, r = 3.6 })
thing("Fridge", MID + 12.1, 4.48, Z0 + HEAP + 2.6, -1.05, FRIDGE, { roll = math.pi / 2, r = 3.6 })

-- black boxes standing about on the carpet, nobody knows what for
local BLACK = { 30, 28, 25 }
for _, b in { { 27, 158, 0.1 }, { 33, 154.5, -0.3 }, { 34.5, 162, 0.5 }, { 29.5, 166.5, 0.05 }, { 36, 170.5, -0.12 }, { 38, 206, 0.3 }, { 33.5, 210.5, -0.2 }, { -46, 66, 0.4 }, { -42.5, 71, -0.1 } } do
	local x, z = MID + b[1], Z0 + b[2]
	thing("Block", x, 2.1, z, b[3], BLACK, { foot = { 3, 3 } })
	slant(x, z, b[3], 3, 3, 4.2)
end

-- a stop sign with nothing written on it, where the road leaves the big room
do
	local x, z = MID - 15.2, Z1 - 5
	thing("Pole", x, 3.9, z - 0.035, 0, { 132, 128, 116 }, { solid = false })
	thing("Rim", x, 6.75, z - 0.14, 0, { 216, 208, 188 }, { solid = false })
	thing("Plate", x, 6.75, z - 0.175, 0, { 168, 26, 18 }, { solid = false })
	low(x - 0.3, z - 0.3, x + 0.3, z + 0.3, 7.8)
end

-- the yard: lawns, the house's lantern, its door standing open, a garden chair, a wire fence that keeps nobody out
local boards: { any } = {} -- more boxes for the yard's piece
local WHITE, GREEN = { 206, 200, 184 }, { 17, 26, 21 }
do
	local function at(shape: string, x: number, y: number, z: number, yaw: number, color: { number }, more: any?) return thing(shape, X0 + x, y, Z1 + z, yaw, color, more) end
	for _, l in { { "LawnA", 46.9, 42.7, 47 }, { "LawnB", 121.6, 18.9, 23 }, { "LawnC", 23.15, 7.15, 23 } } do
		at(l[1] :: any, l[2] :: any, 0.08, l[3] :: any, 0, { 255, 255, 255 }, { solid = false, r = l[4], flat = true })
	end
	-- the door opens outward and stands against the lantern's side
	local yaw = math.rad(98)
	local hx, hz = DOOR0 + 0.05, FRONT - 0.98
	at("Door", hx + math.cos(yaw) * 2.05 - math.sin(yaw) * 0.116, 4.4, hz - math.sin(yaw) * 2.05 - math.cos(yaw) * 0.116, yaw, GREEN, { solid = false })
	at("Pane", hx + math.cos(yaw) * 2.05, 4.71, hz - math.sin(yaw) * 2.05, yaw, { 6, 8, 7 }, { solid = false, glass = true })
	low(X0 + hx - 0.7, Z1 + hz - 4.1, X0 + hx + 0.1, Z1 + hz, 8)
	at("Lantern", 25.4, 6.15, FRONT - 0.8 - 0.337, 0, { 24, 22, 18 }, { solid = false })
	at("Flame", 25.4, 6.093, FRONT - 0.8 - 0.42, 0, { 255, 214, 142 }, { solid = false, glow = true })
	table.insert(lamps[Street.pz + Street.halls], { X0 + 25.4, Z1 + FRONT - 0.8 - 0.42, 1, y = 6.1, lantern = true })
	at("Chair", 28.6, 1.687 + 0.2, FRONT - 3.0, 0.22, WHITE, { solid = false })
	low(X0 + 27.5, Z1 + FRONT - 4.2, X0 + 29.7, Z1 + FRONT - 0.8, 3.4)

	local function board(kind: string, x0: number, z0: number, x1: number, z1: number, y0: number, y1: number, mask: number, more: any?)
		local b = { X0 + x0, Z1 + z0, X0 + x1, Z1 + z1, kind = kind, y0 = y0, y1 = y1, mask = mask } :: any
		if more then for k, v in more do b[k] = v end end
		table.insert(boards, b)
	end
	local F0, F1 = FRONT - 0.8, FRONT - 0.3 -- the boards are half a stud thick, on the yellow wall
	board("boards", 0.3, F0, DOOR0, F1, 0, H, 6)
	board("boards", DOOR0, F0, DOOR1, F1, HEAD, H, 4)
	board("boards", DOOR1, F0, WINDOW0, F1, 0, H, 5)
	board("boards", WINDOW0, F0, WINDOW1, F1, 0, SILL, 4)
	board("boards", WINDOW0, F0, WINDOW1, F1, LINTEL, H, 4)
	board("boards", WINDOW1, F0, CORNER + 0.8, F1, 0, H, 4)
	board("boards", CORNER + 0.3, F1, CORNER + 0.8, PIECE - 0.3, 0, H, 2)
	-- white wood: the corner, round the door, round the window and between its panes
	local function wood(x0: number, z0: number, x1: number, z1: number, y0: number, y1: number, color: { number }?) board("wood", x0, z0, x1, z1, y0, y1, 15, { color = color or WHITE }) end
	wood(CORNER + 0.45, F0 - 0.1, CORNER + 0.9, F0 + 0.5, 0, H)
	for _, x in { DOOR0 - 0.36, DOOR1 } do wood(x, F0 - 0.12, x + 0.36, F0 + 0.1, 0, HEAD + 0.36) end
	wood(DOOR0, F0 - 0.12, DOOR1, F0 + 0.1, HEAD, HEAD + 0.36)
	board("wood", DOOR0, F0 + 0.1, DOOR0 + 0.08, FRONT + 0.3, 0, HEAD, 15, { color = WHITE })
	board("wood", DOOR1 - 0.08, F0 + 0.1, DOOR1, FRONT + 0.3, 0, HEAD, 15, { color = WHITE })
	board("wood", DOOR0, F0 + 0.1, DOOR1, FRONT + 0.3, HEAD, H, 15, { color = WHITE })
	local DARK = { 62, 56, 46 }
	wood(WINDOW0 - 0.3, F0 - 0.16, WINDOW1 + 0.3, F0 + 0.1, SILL - 0.3, SILL)
	wood(WINDOW0 - 0.3, F0 - 0.10, WINDOW1 + 0.3, F0 + 0.1, LINTEL, LINTEL + 0.3)
	wood(WINDOW0 - 0.3, F0 - 0.10, WINDOW0, F0 + 0.1, SILL, LINTEL)
	wood(WINDOW1, F0 - 0.10, WINDOW1 + 0.3, F0 + 0.1, SILL, LINTEL)
	for k = 1, 3 do
		local x = WINDOW1 - (WINDOW1 - WINDOW0) * (k == 1 and 0.4 or k == 2 and 0.54 or 0.8)
		wood(x - 0.1, F0 + 0.02, x + 0.1, F0 + 0.28, SILL, LINTEL, DARK)
	end
	board("window", WINDOW0, F0 + 0.25, WINDOW1, F1, SILL, LINTEL, 4)
	-- a slab under the chair and two flat steps to the door
	board("slab", 11.6, FRONT - 4.7, 32, F0, 0, 0.2, 15)
	board("slab", 12.4, FRONT - 3.6, 20, F0, 0.2, 0.32, 15)
	board("slab", DOOR0 + 0.08, F0, DOOR1 - 0.08, FRONT + 0.3, 0, 0.32, 15)
	-- the fence: posts, a rail along the top, and wire
	local HIGH = 4.2
	local function fence(x0: number, z0: number, x1: number, z1: number, posts: number)
		local along = x1 > x0
		for k = 0, posts do
			local x, z = x0 + (x1 - x0) * k / posts, z0 + (z1 - z0) * k / posts
			if k > 0 or along then at("Stake", x, 2.36, z, 0, { 176, 174, 164 }, { solid = false }) end
		end
		if along then
			board("rail", x0, z0 - 0.07, x1, z0 + 0.07, HIGH - 0.1, HIGH + 0.04, 15, { color = { 176, 174, 164 } })
			board("wire", x0, z0 - 0.02, x1, z0 + 0.02, 0.06, HIGH, 12)
			low(X0 + x0 - 0.15, Z1 + z0 - 0.15, X0 + x1 + 0.15, Z1 + z0 + 0.15, HIGH)
		else
			board("rail", x0 - 0.07, z0, x0 + 0.07, z1, HIGH - 0.1, HIGH + 0.04, 15, { color = { 176, 174, 164 } })
			board("wire", x0 - 0.02, z0, x0 + 0.02, z1, 0.06, HIGH, 3)
			low(X0 + x0 - 0.15, Z1 + z0 - 0.15, X0 + x0 + 0.15, Z1 + z1 + 0.15, HIGH)
		end
	end
	at("Stake", 105.5, 2.36, 7, 0, { 176, 174, 164 }, { solid = false })
	fence(105.5, 7, 105.5, 22, 2)
	fence(105.5, 22, 126.5, 22, 3)
end
-- a square one where the path bends
Street.pillar = { X0 + 107, Z1 + 31, X0 + 111.6, Z1 + 35.6 }

-- the walls of the big room, and what else blocks the way in it
function Street.walls(px: number, pz: number): ({ any }, { any }, { any })
	local z0, z1 = pz * PIECE, (pz + 1) * PIECE
	local walls = {}
	-- one side: a wall from a to b with holes.  how: where it stands; bit: which side of it you see
	local function side(list: { number }, from: number, to: number, put: (number, number, number) -> ())
		local at = from
		for _, k in list do
			local a, b = k * 12 + GATE0, k * 12 + GATE1
			if a >= from and b <= to then
				put(at, a, 1)
				put(a, b, 0)
				at = b
			end
		end
		put(at, to, 1)
	end
	local function box(x0: number, za: number, x1: number, zb: number, mask: number, whole: number)
		if x1 - x0 < 0.05 or zb - za < 0.05 then return end
		-- over a way in there is only the upper part, which blocks nothing (solids)
		if whole == 1 then table.insert(walls, { x0, za, x1, zb, kind = "tall", y0 = 0, y1 = TOP, mask = mask }) end
	end
	side(WEST, z0 - Z0, z1 - Z0, function(a, b, w) box(X0 + LINE, Z0 + a, X0 + IN, Z0 + b, 14, w) end)
	side(EAST, z0 - Z0, z1 - Z0, function(a, b, w) box(X1 - IN, Z0 + a, X1 - LINE, Z0 + b, 13, w) end)
	if z0 == Z0 then side(NORTH, 0, PIECE, function(a, b, w) box(X0 + a, Z0 + LINE, X0 + b, Z0 + IN, 11, w) end) end
	if z1 == Z1 then
		local list = { SOUTH[1], 5, SOUTH[2] }
		side({ list[1] }, 0, 60.288, function(a, b, w) box(X0 + a, Z1 - IN, X0 + b, Z1 - LINE, 7, w) end)
		side({ list[3] }, 83.712, PIECE, function(a, b, w) box(X0 + a, Z1 - IN, X0 + b, Z1 - LINE, 7, w) end)
	end
	return walls, {}, lamps[pz]
end
function Street.low(px: number, pz: number): { Low }? return Street.of(px, pz) and lows[pz] or nil end
function Street.lamps(pz: number): { any } return lamps[pz] end

-- everything in it that blocks nothing in the plan: what is over the ways in, and all the things standing about
local done: { [number]: { any } } = {}
function Street.solids(px: number, pz: number): { any }
	local kind = Street.of(px, pz)
	if not kind then return {} end
	if done[pz] then return done[pz] end
	local out: { any } = {}
	for _, t in things[pz] do
		t[1], t[2], t[3], t[4] = t.x - t.r, t.z - t.r, t.x + t.r, t.z + t.r
		table.insert(out, t)
	end
	for _, b in lows[pz] do
		if b.guard then table.insert(out, { b[1], b[2], b[3], b[4], kind = "guard", y0 = 0, y1 = math.max(b.y1, 6) }) end
	end
	if kind == "yard" then
		for _, b in boards do table.insert(out, b) end
	else
		local function head(x0: number, z0: number, x1: number, z1: number, mask: number)
			table.insert(out, { x0, z0, x1, z1, kind = "head", y0 = H, y1 = TOP, mask = mask })
		end
		local from = (pz - Street.pz) * 12
		for _, k in WEST do if k >= from and k < from + 12 then head(X0 + LINE, Z0 + k * 12 + GATE0, X0 + IN, Z0 + k * 12 + GATE1, 2) end end
		for _, k in EAST do if k >= from and k < from + 12 then head(X1 - IN, Z0 + k * 12 + GATE0, X1 - LINE, Z0 + k * 12 + GATE1, 1) end end
		if from == 0 then for _, k in NORTH do head(X0 + k * 12 + GATE0, Z0 + LINE, X0 + k * 12 + GATE1, Z0 + IN, 8) end end
		if pz == Street.pz + Street.halls - 1 then
			for _, k in SOUTH do head(X0 + k * 12 + GATE0, Z1 - IN, X0 + k * 12 + GATE1, Z1 - LINE, 4) end
			head(X0 + 60.288, Z1 - IN, X0 + 83.712, Z1 - LINE, 4)
		end
	end
	done[pz] = out
	return out
end

-- what you walk on, and the ceiling of the big room: x0, z0, x1, z1, picture, studs to one picture, how high its top is
function Street.floors(px: number, pz: number): { any }?
	local kind = Street.of(px, pz)
	if not kind then return nil end
	local z0, z1 = pz * PIECE, (pz + 1) * PIECE
	if kind == "hall" then
		return {
			{ X0, z0, MID - KERB, z1, "mustard", 4 }, { MID - KERB, z0, MID - ROAD, z1, "concrete", 12 }, { MID - ROAD, z0, MID + ROAD, z1, "asphalt", 8 },
			{ MID + ROAD, z0, MID + KERB, z1, "concrete", 12 }, { MID + KERB, z0, X1, z1, "mustard", 4 },
		}
	end
	return { { X0, z0, X1, z0 + FRONT, "concrete", 12 }, { X0, z0 + FRONT, X1, z1, "carpet", 4 } }
end

-- how far into the big room you are, 0 outside it, 1 inside: the light is another one there (client Mood)
Street.window = { X0 + WINDOW0, X0 + WINDOW1, Z1 + FRONT - 0.55, SILL, LINTEL } -- x0, x1, z, y0, y1: the black glass
return Street
