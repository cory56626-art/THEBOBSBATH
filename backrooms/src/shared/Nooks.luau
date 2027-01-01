--!strict
--!native
-- Crawl spaces.  A wall that has been boxed in, and at the foot of it a hole you only get into on your knees.  Somebody has been living in there: a lantern that still burns, a mattress.
-- Nothing that is as tall as what runs about out here gets in after you.  Three or four in every ordinary piece of the building, mostly where you can see the hole from some way off.
-- Each is drawn for the north west corner of a 12 stud square, with walls to the north and the west of it and the hole to the south, and then turned, or turned and mirrored.
-- Plain numbers only, in studs.  Rooms decides where, client Halls puts them up, Place knows what it means to be in one.
local Nooks = { all = {} :: { any }, hole = 3.9 } -- hole: how high it is (the same as Rooms.hole, and the same kind of wall over it)
local C, H = 12, 9.15
local IN, SIDE, FRONT, OUT = 5.9, 6.5, 9, 9.6 -- how wide it is inside and outside, and how deep
local FROM, TO = 0.85, 5.35 -- the hole itself
local IRON, BRASS, WOOL = { 46, 48, 44 }, { 120, 98, 58 }, { { 120, 112, 96 }, { 98, 104, 92 }, { 122, 100, 84 } }
Nooks.past = { 9.9, 5.6 } -- the middle of what is left of the square

-- x0, z0: the north west corner of the square.  turn: 0 to 3.  flip: mirrored first, so the hole is to the east
function Nooks.build(x0: number, z0: number, turn: number, flip: boolean, kind: number): { solids: { any }, box: any, lamps: { any } }
	local solids: { any }, lamps: { any } = {}, {}
	local function at(x: number, z: number): (number, number)
		if flip then x, z = z, x end
		x, z = x - C / 2, z - C / 2
		for _ = 1, turn do x, z = -z, x end
		return x0 + C / 2 + x, z0 + C / 2 + z
	end
	local function box(a: number, b: number, c: number, d: number): any
		local p, q = at(a, b)
		local r, s = at(c, d)
		return { math.min(p, r), math.min(q, s), math.max(p, r), math.max(q, s) } :: any
	end
	local function put(kind_: string, a: number, b: number, c: number, d: number, y0: number, y1: number, color: { number }?)
		local q = box(a, b, c, d)
		q.kind, q.y0, q.y1, q.color, q.tint, q.mask = kind_, y0, y1, color, color, 15
		table.insert(solids, q)
		return q
	end
	local px, pz = at((FROM + TO) / 2, OUT)
	local qx, qz = at((FROM + TO) / 2, OUT + 1)
	local ox, oz = math.round(qx - px), math.round(qz - pz)
	put("partition", IN, 0.3, SIDE, OUT, 0, H)
	put("partition", 0.3, FRONT, FROM, OUT, 0, H)
	put("partition", TO, FRONT, IN, OUT, 0, H)
	local lid = put("lid", 0.3, 0.3, IN, OUT, Nooks.hole, H)
	lid.ox, lid.oz = ox, oz
	-- what was left in there
	if kind % 3 ~= 2 then
		put("soft", 0.5, 0.6, 2.9, 6.2, 0, 0.32, WOOL[kind % #WOOL + 1])
		put("soft", 0.75, 0.7, 2.6, 1.9, 0.32, 0.62, WOOL[(kind + 1) % #WOOL + 1])
	end
	local lx, lz = 4.85, 1.25
	put("wood", lx - 0.26, lz - 0.26, lx + 0.26, lz + 0.26, 0, 0.14, IRON)
	put("bright", lx - 0.17, lz - 0.17, lx + 0.17, lz + 0.17, 0.14, 0.62, { 255, 190, 108 })
	put("wood", lx - 0.24, lz - 0.24, lx + 0.24, lz + 0.24, 0.62, 0.72, IRON)
	put("wood", lx - 0.05, lz - 0.2, lx + 0.05, lz + 0.2, 0.84, 0.9, BRASS)
	for _, s in { -0.2, 0.14 } do put("wood", lx - 0.05, lz + s, lx + 0.05, lz + s + 0.06, 0.72, 0.84, BRASS) end
	local gx, gz = at(lx - 1.2, 0.75)
	-- it shines out of the hole, so you can see from some way off that there is one.  battery: nobody can turn it off
	table.insert(lamps, { gx, gz, 1, y = 1.5, battery = true, ox = ox, oz = oz, glow = { power = 1.6, range = 23, color = { 1, 0.7, 0.38 }, far = 1, cone = { 0.55, 0.8 } } } :: any)
	local b = box(0.3, 0.3, SIDE, OUT)
	-- door: the middle of the hole, and which way is out.  from, to: where the hole is along that side
	b.nook, b.door_ = true, { px, pz, ox, oz }
	local ax, az = at(FROM, OUT)
	local bx, bz = at(TO, OUT)
	b.from, b.to = ox ~= 0 and math.min(az, bz) or math.min(ax, bx), ox ~= 0 and math.max(az, bz) or math.max(ax, bx)
	b.edge = ox ~= 0 and px or pz
	local mx, mz = at((0.3 + IN) / 2, 3)
	b.back = { mx, mz } -- the far end of it
	table.insert(Nooks.all, b)
	return { solids = solids, box = b, lamps = lamps }
end
return Nooks
