--!strict
--!native
-- Places to find in the yellow rooms, each once in the whole building:
--   pits     a floor of square holes with narrow bridges, and at the far end a door with green light behind it (Room 14D, Kane Pixels' "Pitfalls")
--   green    where you wake up when you fall into one of them: the same rooms, a bit greener, with a chute high in the wall (Room 14D-22A)
--   arches   a long pale room with a row of arches down one side (a photo of the building the first Backrooms picture was taken in)
--   heap     a wide room with all the furniture in one pile in the middle (Furniture Pile Room, the film of 2026)
--   court    a courtyard indoors: yellow walls full of black windows, a white garden fence, and no bottom
-- Each is a rectangle of 12 stud squares inside an ordinary piece of the building.  Plain numbers only, in studs, from its own north west corner.
-- Rooms lays them out, client Halls and server Build put them up.  The shapes are made by tools/finds_shapes.py
local Middles = require(script.Parent.Middles)
local Finds = {}
local PIECE, C, H = 144, 12, 9.15
local OPEN, WALL, GATE = 0, 1, 3 -- as in Rooms
local GATE0, GATE1 = 6, 11.712 -- where in its square a way in is
local WEST, EAST, NORTH, SOUTH = 1, 2, 4, 8

export type Find = any
local list: { Find } = {}
local by: { [number]: Find } = {}
Finds.list = list
-- name, which piece, which squares of it, and the ways in: which side, which square
local function find(name: string, px: number, pz: number, i0: number, j0: number, i1: number, j1: number, gates: { { number } }): Find
	local f: Find = {
		name = name, px = px, pz = pz, i0 = i0, j0 = j0, i1 = i1, j1 = j1, gates = gates,
		x = px * PIECE + i0 * C, z = pz * PIECE + j0 * C, w = (i1 - i0) * C, d = (j1 - j0) * C,
		walls = {}, pillars = {}, lows = {}, solids = {}, lamps = {},
	}
	f.lit = function(_: number, _: number): number return 1 end
	table.insert(list, f)
	by[px * 1000 + pz] = f
	Finds[name] = f
	return f
end
function Finds.of(px: number, pz: number): Find? return by[px * 1000 + pz] end
-- which of them you are in, if any
function Finds.at(x: number, z: number): Find?
	local f = by[x // PIECE * 1000 + z // PIECE]
	return f and x > f.x and z > f.z and x < f.x + f.w and z < f.z + f.d and f or nil
end

local function state(f: Find, side: number, k: number): number
	for _, g in f.gates do if g[1] == side and g[2] == k then return GATE end end
	return WALL
end
-- which of the squares between the rooms of this piece (V, H as in Rooms) are fixed.  put(kind, i, j, state)
function Finds.plan(f: Find, put: (number, number, number, number) -> ())
	for i = f.i0, f.i1 - 1 do
		for j = f.j0, f.j1 - 1 do
			if i < f.i1 - 1 then put(1, i, j, OPEN) end
			if j < f.j1 - 1 then put(2, i, j, OPEN) end
		end
	end
	for j = f.j0, f.j1 - 1 do
		if f.i0 > 0 then put(1, f.i0 - 1, j, state(f, WEST, j - f.j0)) end
		if f.i1 < 12 then put(1, f.i1 - 1, j, state(f, EAST, j - f.j0)) end
	end
	for i = f.i0, f.i1 - 1 do
		if f.j0 > 0 then put(2, i, f.j0 - 1, state(f, NORTH, i - f.i0)) end
		if f.j1 < 12 then put(2, i, f.j1 - 1, state(f, SOUTH, i - f.i0)) end
	end
end
-- the same where one of them reaches the next piece.  out: what is between piece px, pz and the next one east (1) or south (2)
function Finds.edge(px: number, pz: number, kind: number, out: { number })
	local a, b = by[px * 1000 + pz], by[(px + (kind == 1 and 1 or 0)) * 1000 + pz + (kind == 2 and 1 or 0)]
	if a and kind == 1 and a.i1 == 12 then for j = a.j0, a.j1 - 1 do out[j + 1] = state(a, EAST, j - a.j0) end end
	if a and kind == 2 and a.j1 == 12 then for i = a.i0, a.i1 - 1 do out[i + 1] = state(a, SOUTH, i - a.i0) end end
	if b and kind == 1 and b.i0 == 0 then for j = b.j0, b.j1 - 1 do out[j + 1] = state(b, WEST, j - b.j0) end end
	if b and kind == 2 and b.j0 == 0 then for i = b.i0, b.i1 - 1 do out[i + 1] = state(b, NORTH, i - b.i0) end end
end
-- the middle of every way in, and which way is out
function Finds.ways(f: Find): { { number } }
	local out = {}
	for _, g in f.gates do
		local m = g[2] * C + (GATE0 + GATE1) / 2
		if g[1] == WEST then table.insert(out, { f.x, f.z + m, -1, 0 })
		elseif g[1] == EAST then table.insert(out, { f.x + f.w, f.z + m, 1, 0 })
		elseif g[1] == NORTH then table.insert(out, { f.x + m, f.z, 0, -1 })
		else table.insert(out, { f.x + m, f.z + f.d, 0, 1 }) end
	end
	return out
end

-- WHAT THEY ARE MADE OF
local function box(f: Find, to: { any }, kind: string, x0: number, z0: number, x1: number, z1: number, more: { [string]: any }?): any
	local b: any = { f.x + x0, f.z + z0, f.x + x1, f.z + z1, kind = kind, mask = 15 }
	if more then for k, v in more do b[k] = v end end
	table.insert(to, b)
	return b
end
-- something flat with a picture on it, from y0 up to y1.  tint: what the picture is multiplied by.  Nobody bumps into it: something else is there for that
local function panel(f: Find, pic: string, x0: number, z0: number, x1: number, z1: number, y0: number, y1: number, mask: number, more: { [string]: any }?): any
	local b = box(f, f.solids, "panel", x0, z0, x1, z1, more)
	b.pic, b.y0, b.y1, b.mask, b.ghost = pic, y0, y1, mask, true
	return b
end
local function wood(f: Find, x0: number, z0: number, x1: number, z1: number, y0: number, y1: number, color: { number })
	box(f, f.solids, "wood", x0, z0, x1, z1, { y0 = y0, y1 = y1, color = color })
end
local function dark(f: Find, x0: number, z0: number, x1: number, z1: number, y0: number, y1: number) box(f, f.solids, "dark", x0, z0, x1, z1, { y0 = y0, y1 = y1 }) end
-- it stops you and him, and nobody can see through it, but what you see there is something else
local function block(f: Find, x0: number, z0: number, x1: number, z1: number, y1: number) box(f, f.walls, "guard", x0, z0, x1, z1, { y0 = 0, y1 = y1 }) end
-- the same, but everybody sees over it
local function low(f: Find, x0: number, z0: number, x1: number, z1: number, y1: number, guard: boolean?)
	table.insert(f.lows, { f.x + x0, f.z + z0, f.x + x1, f.z + z1, low = true, y1 = y1 })
	if guard ~= false then box(f, f.solids, "guard", x0, z0, x1, z1, { y0 = 0, y1 = math.max(y1, 9) }) end
end
-- a shape, by its middle
local function thing(f: Find, shape: string, x: number, y: number, z: number, yaw: number, tip: number?, roll: number?, more: { [string]: any }?): any
	local r = more and more.r or 4
	local b = box(f, f.solids, "thing", x - r, z - r, x + r, z + r, more)
	b.shape, b.x, b.y, b.z, b.yaw, b.tip, b.roll, b.solid = shape, f.x + x, y, f.z + z, yaw, tip or 0, roll or 0, false
	return b
end
-- a shape, by the spot it stands on (Middles)
local function stand(f: Find, shape: string, x: number, y: number, z: number, yaw: number, more: { [string]: any }?): any
	local m = Middles[shape]
	local c, s = math.cos(yaw), math.sin(yaw)
	return thing(f, shape, x + m[1] * c + m[3] * s, y + m[2], z - m[1] * s + m[3] * c, yaw, 0, 0, more)
end
-- a light.  glow: how strong, how far, what colour, and from how far off you see it.  Without a size it is only light
local function light(f: Find, x: number, y: number, z: number, power: number, range: number, color: { number }, far: number, w: number?, d: number?)
	table.insert(f.lamps, { f.x + x, f.z + z, 1, y = y, glow = { power = power, range = range, color = color, far = far, round = not w }, w = w, d = d })
end
-- other wallpaper on the inside of one side of it, from a to b, with the ways in left open
local function lining(f: Find, side: number, a: number, b: number, pic: string, more: { [string]: any }?)
	local at = a
	local function put(to: number)
		if to - at < 0.05 then return end
		local p, q = 0.3, 0.42
		if side == WEST then panel(f, pic, p, at, q, to, 0, H, EAST, more)
		elseif side == EAST then panel(f, pic, f.w - q, at, f.w - p, to, 0, H, WEST, more)
		elseif side == NORTH then panel(f, pic, at, p, to, q, 0, H, SOUTH, more)
		else panel(f, pic, at, f.d - q, to, f.d - p, 0, H, NORTH, more) end
	end
	local holes = {}
	for _, g in f.gates do if g[1] == side then table.insert(holes, g[2] * C) end end
	table.sort(holes)
	for _, h in holes do
		if h + GATE0 >= a and h + GATE1 <= b then
			put(h + GATE0)
			at = h + GATE1
		end
	end
	put(b)
end

-- THE PITS.  Five across and seven deep, bridges 2 wide.  You come in at the south end; the door is at the other
do
	local f = find("pits", 8, 4, 3, 2, 8, 9, { { WEST, 6 }, { SOUTH, 3 } })
	local ACROSS, ALONG, WIDE = 11.6, 9, 2 -- from one bridge to the next, and how wide they are
	local FAR = 5.4 -- the far wall
	local NEAR = FAR + 7 * ALONG + WIDE
	f.deep = -44
	local DIM = { 216, 216, 196 }
	f.floors = {
		{ 0, 0, f.w, FAR + WIDE, "carpet", 4, tint = DIM }, { 0, NEAR - WIDE, f.w, f.d, "carpet", 4, tint = DIM },
	}
	f.pits = {}
	for i = 0, 5 do table.insert(f.floors, { i * ACROSS, FAR + WIDE, i * ACROSS + WIDE, NEAR - WIDE, "carpet", 4, tint = DIM }) end
	for i = 0, 4 do
		for j = 0, 6 do
			local x, z = i * ACROSS + WIDE, FAR + WIDE + j * ALONG
			if j < 6 then table.insert(f.floors, { x, z + ALONG - WIDE, x + ACROSS - WIDE, z + ALONG, "carpet", 4, tint = DIM }) end
			table.insert(f.pits, { f.x + x, f.z + z, f.x + x + ACROSS - WIDE, f.z + z + ALONG - WIDE })
			-- the one in the middle looks as if it wasn't there.  It is only carpet
			if i == 2 and j == 3 then box(f, f.solids, "flap", x - 0.1, z - 0.1, x + ACROSS - WIDE + 0.1, z + ALONG - WIDE + 0.1, { y0 = -0.08, y1 = -0.02 }) end
		end
	end
	-- it gets dark down there
	for _, y in { 1.8, 3.6, 5.6, 8, 11, 15, 21, 30 } do box(f, f.solids, "murk", 0.4, FAR, f.w - 0.4, NEAR, { y0 = -y - 0.05, y1 = -y }) end
	-- the wall you come round, the far wall, and the niche with the door
	table.insert(f.walls, { f.x + 27, f.z + 75, f.x + 28.2, f.z + f.d })
	local NICHE0, NICHE1, BACK, DOOR, OPENS = 4.4, 16.4, 1.5, 10.4, 1.92
	table.insert(f.walls, { f.x + 0.3, f.z + 0.3, f.x + NICHE0, f.z + FAR })
	table.insert(f.walls, { f.x + NICHE1, f.z + 0.3, f.x + f.w - 0.3, f.z + FAR })
	table.insert(f.walls, { f.x + NICHE0, f.z + 0.3, f.x + DOOR - OPENS, f.z + BACK })
	table.insert(f.walls, { f.x + DOOR + OPENS, f.z + 0.3, f.x + NICHE1, f.z + BACK })
	box(f, f.solids, "shine", DOOR - OPENS, 0.32, DOOR + OPENS, 0.42, { y0 = 0, y1 = 8.48, color = { 92, 244, 124 } })
	-- a door like all the others (Rooms hangs it), and it stands open
	local leaf = { f.x + DOOR - OPENS, f.z + BACK - 0.6, f.x + DOOR + OPENS, f.z + BACK, state = 1, hinge = -1, wide = 96 }
	table.insert(f.walls, leaf)
	light(f, DOOR, 4.2, BACK + 1.2, 0.4, 11, { 0.25, 1, 0.45 }, 2)
	f.lamps[#f.lamps].behind = leaf -- it comes through the door
	f.door = { f.x + DOOR, f.z + BACK, 1.75 } -- its middle, and half as wide as it is
end

-- UNDER THEM
do
	local f = find("green", 6, 8, 3, 3, 9, 9, { { WEST, 3 }, { SOUTH, 4 }, { EAST, 1 } })
	local TINT = { 230, 236, 202 }
	for _, side in { WEST, EAST } do lining(f, side, 0.42, f.d - 0.42, "wall", { tint = TINT }) end
	for _, side in { NORTH, SOUTH } do lining(f, side, 0.3, f.w - 0.3, "wall", { tint = TINT }) end
	for _, p in { { 14, 17, 1.35 }, { 25.5, 38, 1.35 }, { 47, 21, 1.35 }, { 58, 34, 0.9 }, { 37.5, 52, 1.35 }, { 12, 55, 0.9 }, { 61, 60, 1.35 }, { 55, 8, 0.9 } } do
		table.insert(f.pillars, { f.x + p[1] - p[3], f.z + p[2] - p[3], f.x + p[1] + p[3], f.z + p[2] + p[3], tint = TINT })
	end
	-- a way through on one side only
	table.insert(f.walls, { f.x + 0.3, f.z + 29.4, f.x + 16, f.z + 30.6, tint = TINT })
	table.insert(f.walls, { f.x + 47, f.z + 44, f.x + 48.2, f.z + f.d - 0.3, tint = TINT })
	-- the chute you came out of
	local X = 33
	dark(f, X - 1.9, 0.42, X + 1.9, 0.46, 4.9, 8.5)
	for _, q in { { -2.15, 2.15, 8.5, 8.75 }, { -2.15, 2.15, 4.65, 4.9 }, { -2.15, -1.9, 4.9, 8.5 }, { 1.9, 2.15, 4.9, 8.5 } } do wood(f, X + q[1], 0.42, X + q[2], 0.62, q[3], q[4], { 132, 134, 92 }) end
	f.under = { f.x + X, f.z + 6.5, math.pi } -- where you wake up, and which way you look
	f.mood = { ambient = { 0.3, 0.303, 0.245 }, fog = { 0.1, 0.108, 0.067 }, gone = 250, contrast = 0.07, hush = 0 }
	local on = { [2] = 1, [7] = 2, [16] = 1, [21] = 1, [31] = 1, [29] = 2 }
	f.lit = function(i: number, j: number): number return on[i * 6 + j] or 0 end
end

-- THE ARCHES run down the east side of a long room; behind them there is a narrow one, lit
do
	local f = find("arches", 3, 2, 4, 2, 8, 10, { { SOUTH, 1 }, { NORTH, 3 }, { EAST, 5 } })
	local X, FIRST, BAY = 36, 3, 9
	f.floors = { { 0, 0, X, f.d, "beige", 4 }, { X, 0, f.w, f.d, "carpet", 4 } }
	local PAINT = { u = 6 }
	lining(f, WEST, 0.42, f.d - 0.42, "plaster", PAINT)
	lining(f, NORTH, 0.3, X, "plaster", PAINT)
	lining(f, SOUTH, 0.3, X, "plaster", PAINT)
	for _, y in { 5.1, 7.0 } do wood(f, 0.42, 0.5, 0.58, f.d - 0.5, y, y + 0.11, { 78, 68, 58 }) end
	for _, y in { 0.28, 0.78 } do wood(f, 0.5, 0.42, X - 0.5, 0.56, y, y + 0.2, { 162, 150, 126 }) end
	for _, e in { { 0.3, FIRST }, { f.d - FIRST, f.d - 0.3 } } do box(f, f.walls, "panel", X - 0.45, e[1], X + 0.45, e[2], { pic = "plaster", u = 6, y0 = 0, y1 = H }) end
	for k = 0, 10 do
		local z = FIRST + BAY * k
		box(f, f.pillars, "panel", X - 0.62, z - 0.62, X + 0.62, z + 0.62, { pic = "plaster", u = 6, y0 = 0, y1 = H, tint = { 250, 238, 226 } })
		-- the first and the last are open all the way up: that is how you get to the other side
		if k > 0 and k < 9 then
			stand(f, "Arches", X, 0, z + BAY / 2, 0, { r = 4.6 })
			low(f, X - 0.45, z + 0.6, X + 0.45, z + BAY - 0.6, 3.6)
		end
	end
	f.mood = { ambient = { 0.33, 0.315, 0.275 }, fog = { 0.14, 0.13, 0.1 }, gone = 330, contrast = 0.07, hush = 0 }
	stand(f, "Can", 3.1, 0, 63, 0.4, { foot = { 1.9, 1.9 } })
	stand(f, "Bucket", 5.7, 0, 62.4, 2.2, { foot = { 0.9, 0.9 } })
	stand(f, "Label", 5.7, 0, 62.4, 0)
	low(f, 1.6, 61.4, 4.7, 64.6, 3.1)
	low(f, 4.9, 61.6, 6.5, 63.2, 1.8)
	-- one row of lamps down the middle; the narrow room has all of its own
	f.lit = function(i: number, j: number): number return i == 3 and 1 or i == 1 and (j % 2 == 0 and 1 or j == 5 and 0 or -1) or -1 end
end

-- THE HEAP: chairs, sofas, cupboards, a television and a lamp, right up to the ceiling.  Behind it the room goes on in the dark
do
	local f = find("heap", 2, 5, 3, 3, 10, 9, { { SOUTH, 1 }, { EAST, 4 }, { WEST, 0 }, { NORTH, 5 } })
	local BACK, A, B = 24, 4, 38
	table.insert(f.walls, { f.x + 0.3, f.z + BACK - 0.3, f.x + A, f.z + BACK + 0.3 })
	table.insert(f.walls, { f.x + B, f.z + BACK - 0.3, f.x + f.w - 0.3, f.z + BACK + 0.3 })
	table.insert(f.pillars, { f.x + B - 1.2, f.z + BACK - 1.6, f.x + B + 1.6, f.z + BACK + 1.6 })
	panel(f, "wall", A, BACK - 0.3, B - 1.2, BACK + 0.3, 7.5, H, NORTH + SOUTH)
	box(f, f.walls, "panel", 26, 13.4, B + 6, 14.6, { pic = "wall", y0 = 0, y1 = 5.4, tint = { 214, 206, 186 } })
	box(f, f.walls, "panel", 20, 5.6, 42, 6.6, { pic = "wall", y0 = 0, y1 = 7.4, tint = { 70, 58, 44 } })
	f.lit = function(_: number, j: number): number return j >= 2 and 1 or -1 end
	-- no light back there, and everything in it is darker for it
	local GLOOM = { tint = { 126, 108, 84 } }
	lining(f, WEST, 0.42, BACK - 0.3, "wall", GLOOM)
	lining(f, EAST, 0.42, BACK - 0.3, "wall", GLOOM)
	lining(f, NORTH, 0.3, f.w - 0.3, "wall", GLOOM)
	panel(f, "wall", B + 1.6, BACK - 0.42, f.w - 0.42, BACK - 0.3, 0, H, NORTH, GLOOM)
	panel(f, "wall", 0.42, BACK - 0.42, A, BACK - 0.3, 0, H, NORTH, GLOOM)
	box(f, f.solids, "roof", 0, 0, f.w, BACK - 0.3, { y0 = H - 0.05, y1 = H, pale = true })
	f.floors = { { 0, BACK, f.w, f.d, "carpet", 4 }, { 0, 0, f.w, BACK, "carpet", 4, tint = { 150, 134, 112 } } }
	-- shape, where its middle is, and how it is turned: yaw, tip, roll.  x to the right and z towards you, as you come in from the south
	local MX, MZ = 46, 50
	-- two shapes that belong together, each in its own colour
	local function pair(one: string, two: string, x: number, y: number, z: number, yaw: number, tip: number, roll: number, second: boolean?)
		if not second then thing(f, one, MX + x, y, MZ + z, yaw, tip, roll) end
		local a, b = Middles[one], Middles[two]
		local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
		dx, dy = dx * math.cos(roll) - dy * math.sin(roll), dx * math.sin(roll) + dy * math.cos(roll)
		dy, dz = dy * math.cos(tip) - dz * math.sin(tip), dy * math.sin(tip) + dz * math.cos(tip)
		dx, dz = dx * math.cos(yaw) + dz * math.sin(yaw), -dx * math.sin(yaw) + dz * math.cos(yaw)
		thing(f, two, MX + x + dx, y + dy, MZ + z + dz, yaw, tip, roll)
	end
	for _, q: any in {
		{ "Stool", 4.3, 1.62, 4.3, 2.8, 0.42, -0.36 },
		{ "Ladder", 0.2, 1.73, 3.3, 0.30 }, { "Ladder", 0.22, 3.18, 3.36, 0.36, 0.05, 0.02 }, { "Sofa", 1.9, 3.35, 0.1, 3.05, 0, 1.52 }, { "Chest", -0.5, 1.36, 0.6, 3.2 },
		{ "Cupboard", -0.4, 4.5, 0.2, 1.68 }, { "Trunk", -2.0, 1.36, 0.9, 2.9 }, { "Chest", -2.5, 3.35, -0.2, 3.3, 0, 0.55 }, { "Ladder", 1.7, 7.0, -0.9, 3.4, 0.12, -0.06 },
		{ "Stool", 3.3, 5.3, 1.6, 0.5, 0.2, 0.95 }, { "Ladder", 7.5, 6.95, 0.35, 0.45, 0.1, -0.5 }, { "Club", 12.0, 1.3, -1.6, 2.62 },
		{ "Crate", 1.4, 1.94, -3.0, 1.35 }, { "Case", -1.7, 2.5, -2.7, 2.2 }, { "Chest", 5.6, 1.36, -3.1, 0.12 }, { "Cupboard", 1.6, 5.6, -3.0, 0.25, 0.04, 0 },
		{ "Ladder", -1.2, 6.6, -1.5, 1.1, 0.1, 2.9 },
	} do
		thing(f, q[1], MX + q[2], q[3], MZ + q[4], q[5], q[6], q[7])
	end
	pair("Crate", "Strap", 5.9, 1.94, -0.3, 0.10, 0, 0)
	pair("Case", "Inside", 5.7, 5.14, -0.4, 3.24, 0, 1.571)
	pair("Recliner", "Cushions", 3.2, 2.05, 2.2, 3.05, -0.02, 0.05)
	pair("Recliner", "Cord", 3.2, 2.05, 2.2, 3.05, -0.02, 0.05, true)
	pair("Recliner", "Cushions", 4.9, 4.3, -2.9, 0.4, 0.25, 0.1)
	pair("Telly", "Tube", 5.3, 7.42, 0.2, 3.45, 0.06, 0.16)
	-- the lamp leans out of the top of it
	pair("Torch", "Bowl", 2.9, 5.75, 0.9, 0, 0, -0.22)
	block(f, MX - 3.9, MZ - 3.6, MX + 8.3, MZ + 1.3, 9)
	block(f, MX - 1.2, MZ + 1.3, MX + 5.1, MZ + 4.3, 9)
	low(f, MX + 10, MZ - 3.9, MX + 13.2, MZ - 0.5, 2.6)
end

-- THE COURTYARD.  72 wide and 144 long.  A path runs round three sides of a hole; the walls go up to where one lamp hangs, and down
do
	local f = find("court", 7, 1, 0, 0, 6, 12, { { NORTH, 0 }, { EAST, 9 }, { EAST, 10 } })
	local FACE, STOREY = 1.35, 10.5 -- how far the front of the walls stands from the edge; a row of windows
	local TOP = STOREY * 5
	local LEFT, RIGHT, NEAR = 12, 57, 129 -- the hole: its west, east and south edge.  North of it is the wall
	local PROUD, STEP = 66, 56 -- the east wall stands further in, from the far end to here
	local DOWN = -42
	f.top, f.hole = TOP, true
	-- the lamps don't hum here.  It is quiet
	f.mood = { ambient = { 0.27, 0.262, 0.158 }, fog = { 0.05, 0.048, 0.014 }, gone = 330, contrast = 0.09, hush = 1 }
	f.floors = { { 0, 0, LEFT, f.d, "carpet", 4 }, { LEFT, NEAR, f.w, f.d, "carpet", 4 }, { RIGHT, 0, f.w, NEAR, "carpet", 4 } }
	f.lit = function(_: number, _: number): number return -1 end
	-- a row of windows: which way the wall looks, along it from the first middle, how many.  portal: which of them has a doorway at the foot
	local function windows(yaw: number, x: number, z: number, dx: number, dz: number, n: number, portal: { [number]: boolean }, down: number)
		for k = 0, n - 1 do
			local a, b = x + dx * k * 12, z + dz * k * 12
			local m = { r = 6, far = true }
			stand(f, "Windows4", a, STOREY, b, yaw, m)
			stand(f, portal[k] and "Portal" or "Windows1", a, 0, b, yaw, m)
			if k >= down then stand(f, "Windows4", a, DOWN, b, yaw, { r = 6, far = true, down = true }) end
		end
	end
	local ME = 8.856 -- the middle of a way in, in its square
	-- the far wall
	windows(math.pi, ME, FACE, 1, 0, 5, { [0] = true }, 1)
	panel(f, "olive", FACE, 0.4, ME - 6, FACE, 0, TOP, SOUTH)
	panel(f, "olive", ME + 54, 0.4, PROUD, FACE, 0, TOP, SOUTH)
	panel(f, "olive", LEFT, 0.4, ME + 6, FACE, DOWN, 0, SOUTH)
	dark(f, 0, 0.3, ME + 6, 0.37, STOREY, TOP)
	dark(f, ME + 6, 0.3, f.w, 0.37, DOWN, TOP)
	block(f, 0.3, 0.3, ME - 2.8, FACE, STOREY)
	block(f, ME + 2.8, 0.3, f.w - 0.3, FACE, STOREY)
	-- the east wall: four windows long where it stands out, then back
	windows(math.pi / 2, PROUD, 8, 0, 1, 4, {}, 9)
	panel(f, "olive", PROUD, FACE, PROUD + 1, 2, 0, TOP, WEST)
	panel(f, "olive", PROUD, 50, PROUD + 1, STEP, 0, TOP, WEST + SOUTH)
	panel(f, "olive", PROUD + 1, STEP - 0.4, f.w - 0.3, STEP, 0, TOP, SOUTH)
	dark(f, PROUD + 0.99, FACE, PROUD + 1.03, STEP - 0.4, 0, TOP)
	block(f, PROUD, FACE, f.w - 0.3, STEP, STOREY)
	local E = f.w - FACE
	windows(math.pi / 2, E, 8 * C + ME - 36, 0, 1, 6, { [4] = true, [5] = true }, 9)
	panel(f, "olive", E, STEP, E + 1, 8 * C + ME - 42, 0, TOP, WEST)
	panel(f, "olive", E, 10 * C + ME + 6, E + 1, f.d - FACE, 0, TOP, WEST)
	dark(f, f.w - 0.37, STEP, f.w - 0.3, f.d, STOREY, TOP)
	dark(f, f.w - 0.37, STEP, f.w - 0.3, 9 * C + ME - 6, 0, STOREY)
	block(f, E, STEP, f.w - 0.3, 9 * C + ME - 2.8, STOREY)
	block(f, E, 9 * C + ME + 2.8, f.w - 0.3, 10 * C + ME - 2.8, STOREY)
	block(f, E, 10 * C + ME + 2.8, f.w - 0.3, f.d - 0.3, STOREY)
	-- the wall behind you
	windows(0, ME, f.d - FACE, 1, 0, 5, {}, 9)
	panel(f, "olive", FACE, f.d - FACE, ME - 6, f.d - 0.4, 0, TOP, NORTH)
	panel(f, "olive", ME + 54, f.d - FACE, E, f.d - 0.4, 0, TOP, NORTH)
	dark(f, 0, f.d - 0.37, f.w, f.d - 0.3, 0, TOP)
	block(f, 0.3, f.d - FACE, f.w - 0.3, f.d - 0.3, STOREY)
	-- the west wall has nothing on it but one tall opening, with more windows on the side of it
	local O0, O1, OY, OT, IN = 40, 60, 14.25, 45.75, -11
	panel(f, "olive", 0.4, FACE, FACE, O0, 0, TOP, EAST)
	panel(f, "olive", 0.4, O1, FACE, f.d - FACE, 0, TOP, EAST)
	panel(f, "olive", 0.4, O0, FACE, O1, 0, OY, EAST)
	panel(f, "olive", 0.4, O0, FACE, O1, OT, TOP, EAST)
	stand(f, "Windows3", FACE - 6, OY, O0, math.pi, { r = 6, far = true })
	panel(f, "olive", IN - 1, O0 - 0.5, FACE - 12, O0, OY, OT, SOUTH)
	dark(f, IN, O0 - 1.04, FACE - 0.1, O0 - 1, OY, OT)
	-- a hair in front of the walls they meet, or they show through each other (tests/fight.py)
	panel(f, "olive", IN - 1, O1 - 0.02, FACE - 0.02, O1 + 0.5, OY, OT, NORTH)
	wood(f, IN - 0.98, O0, FACE - 0.02, O1, OY - 0.1, OY + 0.02, { 92, 88, 34 })
	wood(f, IN - 0.98, O0, FACE - 0.02, O1, OT - 0.02, OT + 0.1, { 40, 38, 16 })
	panel(f, "olive", IN - 1, O0, IN, O1, OY, OT, EAST)
	block(f, 0.3, FACE, FACE, f.d - FACE, STOREY)
	-- the ledge above the first row, on the walls with windows
	local LEDGE = { 118, 112, 50 }
	wood(f, FACE, FACE, PROUD, FACE + 1, STOREY - 0.1, STOREY + 0.75, LEDGE)
	wood(f, PROUD - 1, FACE + 1, PROUD, STEP + 1, STOREY - 0.1, STOREY + 0.75, LEDGE)
	-- down the hole
	panel(f, "olive", LEFT - 0.5, FACE, LEFT + 0.02, NEAR, DOWN, -0.06, EAST)
	panel(f, "olive", RIGHT - 0.02, FACE, RIGHT + 0.5, NEAR, DOWN, -0.06, WEST)
	panel(f, "olive", LEFT - 0.5, NEAR - 0.02, RIGHT + 0.5, NEAR + 0.5, DOWN, -0.06, NORTH)
	for y = 7, 37, 6 do box(f, f.solids, "murk", LEFT, FACE, RIGHT, NEAR, { y0 = -y - 0.05, y1 = -y }) end
	dark(f, LEFT, FACE, RIGHT, NEAR, DOWN - 1, DOWN)
	-- the fence, and the board it stands on
	local W0, E0, S0 = LEFT - 0.55, RIGHT + 0.55, NEAR + 0.55
	local KERB = { 104, 98, 50 }
	wood(f, LEFT - 0.9, FACE, LEFT + 0.05, S0 + 0.35, -0.2, 0.12, KERB)
	wood(f, RIGHT - 0.05, FACE, RIGHT + 0.9, S0 + 0.35, -0.2, 0.12, KERB)
	wood(f, LEFT + 0.05, NEAR - 0.05, RIGHT - 0.05, S0 + 0.35, -0.2, 0.12, KERB)
	local P = { r = 3.2, far = true }
	local n = 21
	for k = 0, n - 1 do
		local z = FACE + (S0 - FACE) * (k + 0.5) / n
		stand(f, "Pickets", W0, 0, z, math.pi / 2, P)
		stand(f, "Pickets", E0, 0, z, -math.pi / 2, P)
	end
	for k = 0, 7 do stand(f, "Pickets", W0 + (E0 - W0) * (k + 0.5) / 8, 0, S0, math.pi, P) end
	low(f, W0 - 0.25, 0.3, E0 + 0.25, S0 + 0.25, 3.7)
	-- the ceiling, and the shaft in it
	local X0, X1, Z0, Z1, UP = 17, 53, 5, 46, TOP + 21
	local function roof(x0: number, z0: number, x1: number, z1: number, y: number) box(f, f.solids, "roof", x0, z0, x1, z1, { y0 = y, y1 = y + 1 }) end
	roof(0, 0, f.w, Z0, TOP)
	roof(0, Z1, f.w, f.d, TOP)
	roof(0, Z0, X0, Z1, TOP)
	roof(X1, Z0, f.w, Z1, TOP)
	for k = 0, 2 do stand(f, "Windows2", X0 + 6 + 12 * k, TOP, Z0, math.pi, { r = 6, far = true }) end
	dark(f, X0, Z0 - 1.04, X1, Z0 - 1, TOP, UP)
	panel(f, "olive", X0 - 0.5, Z0, X0 + 0.02, Z1, TOP + 0.03, UP, EAST) -- (in the ceiling, not level with it: tests/fight.py)
	panel(f, "olive", X1 - 0.02, Z0, X1 + 0.5, Z1, TOP + 0.03, UP, WEST)
	panel(f, "olive", X0, Z1 - 0.02, X1, Z1 + 0.5, TOP + 0.03, UP, NORTH)
	roof(X0, Z0, X1, Z1, UP)
	local TRIM = { 112, 106, 44 }
	wood(f, X0 - 1.6, Z0 - 1.6, X1 + 1.6, Z0, TOP - 0.35, TOP, TRIM)
	wood(f, X0 - 1.6, Z1, X1 + 1.6, Z1 + 1.6, TOP - 0.35, TOP, TRIM)
	wood(f, X0 - 1.6, Z0, X0, Z1, TOP - 0.35, TOP, TRIM)
	wood(f, X1, Z0, X1 + 1.6, Z1, TOP - 0.35, TOP, TRIM)
	-- one lamp you can see, and what little light there is besides
	light(f, 9.5, TOP - 0.1, 48, 1.35, 60, { 1, 0.98, 0.8 }, 5, 9, 5.5)
	light(f, 32, 34, 104, 0.46, 60, { 1, 0.97, 0.7 }, 5)
	light(f, 54, 15, 118, 0.32, 40, { 1, 0.97, 0.7 }, 5)
	light(f, 34, 26, 40, 0.27, 60, { 1, 0.97, 0.75 }, 5)
end

-- the carpet of one piece, if it isn't one big sheet: x0, z0, x1, z1, picture, studs to one picture.  deep: how far down it goes, for the pits
function Finds.floors(px: number, pz: number): { any }?
	local f = Finds.of(px, pz)
	if not f or not f.floors then return nil end
	if f.sheets then return f.sheets end
	local x, z, out = px * PIECE, pz * PIECE, {}
	local function put(x0: number, z0: number, x1: number, z1: number) if x1 > x0 and z1 > z0 then table.insert(out, { x0, z0, x1, z1, "carpet", 4, plain = true }) end end
	put(x, z, x + PIECE, f.z)
	put(x, f.z + f.d, x + PIECE, z + PIECE)
	put(x, f.z, f.x, f.z + f.d)
	put(f.x + f.w, f.z, x + PIECE, f.z + f.d)
	for _, q in f.floors do table.insert(out, { f.x + q[1], f.z + q[2], f.x + q[3], f.z + q[4], q[5], q[6], plain = q[5] ~= "beige", deep = f.deep, tint = q.tint }) end
	f.sheets = out
	return out
end

-- are you falling?  Then the green room is where you wake up
function Finds.fell(x: number, y: number, z: number): boolean
	if y > -14 then return false end
	local f = Finds.at(x, z)
	return f ~= nil and f.name == "pits"
end
-- have you walked into the green light?
function Finds.through(x: number, z: number): boolean
	local d = Finds.pits.door
	return math.abs(x - d[1]) < d[3] and z < d[2] + 1.3 and z > d[2] - 2
end
return Finds
