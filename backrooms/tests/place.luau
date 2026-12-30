-- lune run tests/place.luau
local load = require("./load")
local Place = load("shared/Place")
local r = Random and Random.new(5) or nil
local rnd = function() return math.random() end
math.randomseed(5)
local t0, worst, n, longest = os.clock(), 0, 0, 0
for _ = 1, 400 do
	local a = Place.spot(math.random(0, Place.squares - 1), math.random(0, Place.squares - 1))
	local list = Place.around(a[1], a[2], 15, 150)
	local b = list[math.random(#list)]
	local c0 = os.clock()
	local way, len = Place.way(a[1], a[2], b[1], b[2])
	worst = math.max(worst, os.clock() - c0)
	assert(way, "no way between two spots")
	local x, z = a[1], a[2]
	for _, p in way do
		assert(Place.clear(x, z, p[1], p[2], 1.2), "the way goes through a wall")
		x, z = p[1], p[2]
	end
	assert(math.abs(x - b[1]) + math.abs(z - b[2]) < 3, "stops short")
	n += #way; longest = math.max(longest, len)
end
print(string.format("400 ways found, all clear of walls. %.1f corners each, longest %.0f studs, %.2f ms each, slowest %.1f ms", n / 400, longest, (os.clock() - t0) / 400 * 1000, worst * 1000))
local Beat = load("shared/Beat")
for _, k in { "walk", "run" } do
	local s, dt = 0, 1 / 60
	for i = 1, 60 * 20 do s += Beat.covers(k, i * dt, dt) end
	print(k, string.format("%.1f studs in 20 s = %.2f studs/s; first step lands after %.2f s; may stop at %.2f, %.2f", s, s / 20, Beat[k].length + Beat[k].steps[1] - Beat[k].lead, Beat.nextStop(k, 0), Beat.nextStop(k, 3)))
end
