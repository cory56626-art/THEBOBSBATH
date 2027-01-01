--!strict
--!native
-- Rooms with something in them.  Nearly every ordinary piece of the building has one, in a corner where two walls meet, and in each there is ONE thing wrong: a chair halfway in the wall,
-- a door in the ceiling.  Never two, and nothing else is strange about it.  There are sixteen; further on you find one you have seen before.
-- Each is drawn for the north west corner of a 12 stud square, x to the east and z to the south, and turned to fit the corner it lands in.  Plain numbers only, in studs.
-- What is in the way is a low box (Place), so everybody walks round it and sees over it.  Rooms decides where, client Halls puts them up.  The shapes are those of the pile (tools/finds_shapes.py)
local Middles = require(script.Parent.Middles)
local Scenes = { list = {} :: { any }, at = {} :: { any } } -- at: where they all ended up: name, x, z, which way the corner opens
local C, H = 12, 9.15
local PI = math.pi
local OAK, WALNUT, IRON, LINEN = { 168, 132, 90 }, { 104, 74, 50 }, { 70, 70, 72 }, { 196, 190, 172 }

type Put = { stand: any, thing: any, wood: any, soft: any, low: any, light: any }
-- bottle: where one could stand, if there is one here (server Bottles)
local function scene(name: string, draw: (Put) -> (), bottle: { number }?) table.insert(Scenes.list, { name = name, draw = draw, bottle = bottle or { 10.3, 0, 0.75 } }) end

-- a table or a desk: its top, and what it stands on
local function desk(p: Put, x0: number, z0: number, x1: number, z1: number, y: number)
	p.wood(x0, z0, x1, z1, y + 2.55, y + 2.75, OAK)
	p.wood(x0 + 0.1, z0 + 0.15, x0 + 1.5, z1 - 0.15, y, y + 2.55, WALNUT)
	p.wood(x1 - 0.3, z0 + 0.15, x1 - 0.1, z1 - 0.15, y, y + 2.55, WALNUT)
	p.wood(x0 + 1.5, z0 + 0.2, x1 - 0.3, z0 + 0.35, y + 0.9, y + 2.55, WALNUT)
end
local function table_(p: Put, x0: number, z0: number, x1: number, z1: number, y: number, up: boolean?)
	local s = up and -1 or 1
	local function bar(a: number, b: number, c: number, d: number, e: number, f: number) local g, h = y + s * e, y + s * f p.wood(a, b, c, d, math.min(g, h), math.max(g, h), OAK) end
	bar(x0, z0, x1, z1, 2.4, 2.6)
	for _, q in { { x0 + 0.15, z0 + 0.15 }, { x1 - 0.4, z0 + 0.15 }, { x0 + 0.15, z1 - 0.4 }, { x1 - 0.4, z1 - 0.4 } } do bar(q[1], q[2], q[1] + 0.25, q[2] + 0.25, 0, 2.4) end
end
local function lamp(p: Put, x: number, z: number, on: boolean)
	p.stand("Torch", x, 0, z, 0)
	p.stand("Bowl", x, 0, z, 0, on and { glow = true } or nil)
	if on then p.light(x, 6.3, z, 0.5, 20, { 1, 0.82, 0.55 }, 1) end
end

scene("The chair in the wall", function(p)
	p.stand("Ladder", 0.35, 0, 3.4, PI / 2)
	p.stand("Ladder", 2.2, 0, 7.4, PI / 2)
	p.low(0.3, 2.3, 1.5, 4.5, 3.4)
	p.low(1.1, 6.3, 3.2, 8.5, 3.4)
end)
scene("The table on the ceiling", function(p)
	-- there is one under it that is just the same
	table_(p, 1.6, 1.6, 5.2, 4.2, 0)
	p.stand("Ladder", 3.4, 0, 5.4, 0)
	table_(p, 1.6, 1.6, 5.2, 4.2, H - 0.03, true)
	local m = Middles.Ladder
	p.thing("Ladder", 3.4, H - 0.03 - m[2], 5.4 + m[3], 0, 0, PI)
	p.low(1.6, 1.6, 5.2, 6.5, 3.4)
end, { 4.5, 2.6, 2.2 })
scene("The desk in the floor", function(p)
	desk(p, 1.4, 1.2, 6.6, 3.6, -1.85)
	p.stand("Ladder", 4.2, -1.85, 4.7, 0)
	p.low(1.4, 1.2, 6.6, 5.7, 1.7)
end, { 2.2, 0.9, 2.2 })
scene("The bed in the wall", function(p)
	-- only the foot of it is in here
	p.wood(2.2, 0.28, 5.8, 3.9, 0.5, 1.1, WALNUT)
	p.wood(2.2, 3.75, 5.8, 3.95, 0, 2.3, WALNUT)
	p.soft(2.3, 0.28, 5.7, 3.72, 1.1, 1.85, LINEN)
	p.low(2.2, 0.3, 5.8, 4, 2.3)
	lamp(p, 7.4, 1.4, true)
	p.low(6.8, 0.8, 8, 2, 5.6)
end)
scene("The door in the ceiling", function(p)
	-- and somebody has put a chair under it
	local m = Middles.Frame
	p.thing("Frame", 4, H - 0.18, 4.2, 0, PI / 2, 0)
	p.thing("Leaf", 4, H - 0.12, 4.2 + m[2] - Middles.Leaf[2], 0, PI / 2, 0)
	p.stand("Ladder", 4, 0, 5.6, 0.5)
	p.low(2.9, 4.5, 5.1, 6.7, 3.4)
end)
scene("Nothing but lamps", function(p)
	for i = 0, 3 do for j = 0, 2 do
		if i + j < 5 then lamp(p, 1.5 + i * 1.9 + (j % 2) * 0.5, 1.5 + j * 1.9, i == 1 and j == 1) end
	end end
	p.low(0.7, 0.7, 8.4, 6.2, 5.6)
end)
scene("Seven stools", function(p)
	-- all of them facing the wall
	for i = 0, 6 do p.stand("Stool", 1.5 + i * 1.5, 0, 2.5, 0) end
	p.low(0.8, 1.6, 11.2, 3.5, 4)
end, { 11.2, 0, 0.8 })
scene("The television", function(p)
	-- it is on, and turned to the wall.  The chair has been watching the back of it
	p.stand("Chest", 3.6, 0, 1.9, PI)
	p.stand("Telly", 3.6, 2.68, 1.8, 0)
	p.stand("Tube", 3.6, 2.68, 1.8, 0, { glow = true })
	p.light(3.6, 4, 0.75, 0.55, 15, { 0.55, 0.72, 1 }, 1)
	p.stand("Club", 3.6, 0, 7.3, 0)
	p.low(1.7, 0.9, 5.5, 2.9, 4.6)
	p.low(1.9, 5.9, 5.3, 8.7, 2.7)
end)
scene("The sofa on its end", function(p)
	p.thing("Sofa", 2, 3.3, 2, PI * 0.25, 0, PI / 2)
	p.low(0.3, 0.3, 4.2, 4.2, 6.6)
end)
scene("Too many drawers", function(p)
	-- they go on through the ceiling
	for k = 0, 3 do p.stand("Chest", 3 + (k % 2) * 0.18, k * 2.69, 1.35 + (k % 3) * 0.06, PI + (k - 1.5) * 0.06) end
	p.low(1, 0.3, 5, 2.5, 9)
end)
scene("The big chair", function(p)
	p.stand("Ladder", 3.4, 0, 3, PI * 0.9, { scale = 2.35, r = 5 })
	p.stand("Ladder", 7.6, 0, 2, PI * 0.9)
	p.low(0.9, 0.4, 5.9, 5.4, 8)
	p.low(6.5, 0.9, 8.7, 3.1, 3.4)
end)
scene("The ring of chairs", function(p)
	-- as if they were all listening to what comes from behind the others
	for k = 0, 5 do
		local a = k * PI / 3
		p.stand("Ladder", 4.1 + math.sin(a) * 2.3, 0, 4.1 + math.cos(a) * 2.3, a + PI)
	end
	p.low(0.8, 0.8, 7.4, 7.4, 3.4)
end)
scene("The long table", function(p)
	table_(p, 1.2, 1.1, 11.2, 2.7, 0)
	p.stand("Ladder", 10.4, 0, 3.7, 0)
	p.low(1.2, 1.1, 11.2, 2.7, 2.6)
	p.low(9.4, 2.7, 11.4, 4.7, 3.4)
end, { 6.4, 2.6, 1.8 })
scene("The one in the corner", function(p)
	-- a good chair, a lamp to read by, and nothing to look at but the corner
	p.stand("Recliner", 2.7, 0, 2.7, PI * 0.25)
	p.stand("Cushions", 2.7, 0, 2.7, PI * 0.25)
	p.stand("Cord", 2.7, 0, 2.7, PI * 0.25)
	lamp(p, 5.9, 1.5, true)
	p.low(0.6, 0.6, 4.8, 4.8, 3.6)
	p.low(5.3, 0.9, 6.5, 2.1, 5.6)
end)
scene("The small room", function(p)
	-- a whole living room that would fit a cat
	local S = { scale = 0.36, r = 2 }
	p.stand("Sofa", 2.6, 0, 1.1, PI, S)
	p.stand("Club", 1.3, 0, 2.6, -PI * 0.5, S)
	p.stand("Telly", 2.6, 0, 3.7, 0, S)
	p.stand("Case", 4.6, 0, 0.75, PI, S)
	p.stand("Inside", 4.6, 0, 0.75, PI, S)
	p.stand("Torch", 0.9, 0, 0.9, 0, S)
	p.stand("Bowl", 0.9, 0, 0.9, 0, S)
	p.low(0.4, 0.4, 5.3, 4.2, 2)
end)
scene("The long sofa", function(p)
	-- it comes out of the wall, and nobody has found the other end
	p.stand("Sofa", 0.6, 0, 2.1, PI)
	p.stand("Sofa", 5.4, 0, 2.1, PI)
	p.stand("Club", 9.6, 0, 7, PI * 0.15)
	p.low(0.3, 0.6, 8.8, 3.6, 2.9)
	p.low(8, 5.5, 11.2, 8.5, 2.7)
end)

-- puts number n into the square whose north west corner is x0, z0.  turn: 0 to 3, which of its corners the walls are in: NW, NE, SE, SW
function Scenes.build(n: number, x0: number, z0: number, turn: number): { solids: { any }, lows: { any }, lamps: { any } }
	local solids, lows, lamps = {}, {}, {}
	local function at(x: number, z: number): (number, number)
		x, z = x - C / 2, z - C / 2
		for _ = 1, turn do x, z = -z, x end
		return x0 + C / 2 + x, z0 + C / 2 + z
	end
	local function box(a: number, b: number, c: number, d: number): any
		local p, q = at(a, b)
		local r, s = at(c, d)
		return { math.min(p, r), math.min(q, s), math.max(p, r), math.max(q, s) } :: any
	end
	local function thing(shape: string, x: number, y: number, z: number, yaw: number, tip: number?, roll: number?, more: { [string]: any }?)
		local px, pz = at(x, z)
		local r = more and more.r or 4
		local b = { px - r, pz - r, px + r, pz + r, kind = "thing", shape = shape, x = px, y = y, z = pz, yaw = yaw - turn * PI / 2, tip = tip or 0, roll = roll or 0, solid = false } :: any
		if more then for k, v in more do b[k] = v end end
		table.insert(solids, b)
	end
	Scenes.list[n].draw({
		thing = thing,
		stand = function(shape: string, x: number, y: number, z: number, yaw: number, more: { [string]: any }?)
			local m, k = Middles[shape], more and more.scale or 1
			local c, s = math.cos(yaw), math.sin(yaw)
			thing(shape, x + (m[1] * c + m[3] * s) * k, y + m[2] * k, z + (-m[1] * s + m[3] * c) * k, yaw, 0, 0, more)
		end,
		wood = function(a: number, b: number, c: number, d: number, y0: number, y1: number, color: { number })
			local q = box(a, b, c, d)
			q.kind, q.y0, q.y1, q.color, q.mask = "wood", y0, y1, color, 15
			table.insert(solids, q)
		end,
		soft = function(a: number, b: number, c: number, d: number, y0: number, y1: number, color: { number })
			local q = box(a, b, c, d)
			q.kind, q.y0, q.y1, q.tint, q.mask = "soft", y0, y1, color, 15
			table.insert(solids, q)
		end,
		low = function(a: number, b: number, c: number, d: number, y1: number)
			local q = box(a, b, c, d)
			q.low, q.y1 = true, y1
			table.insert(lows, q)
			local g = table.clone(q)
			g.kind, g.low, g.y0, g.y1, g.mask = "guard", nil, 0, 9, 0
			table.insert(solids, g)
		end,
		light = function(x: number, y: number, z: number, power: number, range: number, color: { number }, far: number)
			local px, pz = at(x, z)
			table.insert(lamps, { px, pz, 1, y = y, glow = { power = power, range = range, color = color, far = far, round = true } } :: any)
		end,
	})
	-- two in five have a bottle of Almond Water
	local q = Scenes.list[n].bottle
	local has = ((x0 // C) * 31 + (z0 // C) * 17) % 5 < 2
	local bx, bz = at(q[1], q[3])
	table.insert(Scenes.at, { name = Scenes.list[n].name, x = x0 + C / 2, z = z0 + C / 2, turn = turn, bottle = has and { bx, q[2], bz, 0.4 - turn * PI / 2 } or nil })
	return { solids = solids, lows = lows, lamps = lamps }
end
return Scenes
