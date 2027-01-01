-- lune run tests/stains.luau : the old blood.  A handful of places, far apart, on carpet, in nobody's way, never in a wall; flat squares, and never two at the same height where they meet
local load = require("./load")
local Stains, Place, Rooms, Ground, Office = load("shared/Stains"), load("shared/Place"), load("shared/Rooms"), load("shared/Ground"), load("shared/Office")
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local t0 = os.clock()
local list = Stains.list()
local took = os.clock() - t0
check(#list == Stains.MANY, "%d places (%.0f ms to find them)", #list, took * 1000)
local near, dark, office, squares, trails, wide, high, walls, flat = 1e9, 0, 0, 0, 0, 0, 0, 0, 0
for i, s in list do
	for j = 1, i - 1 do near = math.min(near, math.sqrt((s.x - list[j].x) ^ 2 + (s.z - list[j].z) ^ 2)) end
	if Rooms.dead(s.x // 144, s.z // 144) then dark += 1 end
	if Office.inside(s.x, s.z) then office += 1 end
	if s.trail > 0 then trails += 1 end
	squares += #s.squares
	for k, q in s.squares do
		wide, high = math.max(wide, q[3]), math.max(high, q[4])
		if k <= 9 and not Place.clear(s.x, s.z, q[1], q[2], 0.05) then walls += 1 end
		for l = 1, k - 1 do local o = s.squares[l] if math.abs(o[1] - q[1]) < (o[3] + q[3]) / 2 and math.abs(o[2] - q[2]) < (o[3] + q[3]) / 2 and math.abs(o[4] - q[4]) < 0.0055 then flat += 1 end end
	end
	print(string.format("  %.0f %.0f  piece %d %d  %s  %d squares, trail of %d", s.x, s.z, s.x // 144, s.z // 144, Ground.at(s.x, s.z), #s.squares, s.trail))
end
check(near > 150, "the nearest two are %.0f studs apart", near)
check(dark >= 4 and office == 1, "%d where it is always dark, %d in the office", dark, office)
check(trails >= 2 and trails <= 4, "%d have a trail that ends at a wall", trails)
check(squares < 200 and wide < 1.8 and high < 0.07, "%d squares in all, the widest %.1f studs, none higher than %.3f", squares, wide, high)
check(walls == 0, "none of a puddle behind a wall (%d)", walls)
check(flat == 0, "no two at the same height where they meet (%d)", flat)
print(bad == 0 and "all right" or bad .. " WRONG")
if bad > 0 then require("@lune/process").exit(1) end
