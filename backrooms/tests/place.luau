-- lune run tests/place.luau
local load = require("./load")
local Place = load("shared/Place")
local r = Random and Random.new(5) or nil
local rnd = function() return math.random() end
math.randomseed(5)
local t0, worst, n, longest = os.clock(), 0, 0, 0
for k = 1, 500 do
	local people = k > 400 -- the last hundred are for people, who do go into the pool rooms
	local a = load.dry(function() return math.random(0, Place.squares - 1) end)
	if people then a = Place.spot(math.random(60, 71), math.random(36, 47)) end
	local list = Place.around(a[1], a[2], 15, 150, people)
	local b = list[math.random(#list)]
	local c0 = os.clock()
	local way, len = Place.way(a[1], a[2], b[1], b[2], people)
	worst = math.max(worst, os.clock() - c0)
	assert(way, "no way between two spots")
	local x, z = a[1], a[2]
	for _, p in way do
		assert(Place.clear(x, z, p[1], p[2], 1.2), "the way goes through a wall")
		if not people then for t = 0, 1, 0.02 do assert(not Place.wet(x + (p[1] - x) * t, z + (p[2] - z) * t), "he goes through a pool room") end end
		x, z = p[1], p[2]
	end
	assert(math.abs(x - b[1]) + math.abs(z - b[2]) < 3, "stops short")
	n += #way; longest = math.max(longest, len)
end
print(string.format("500 ways found, all clear of walls, none of his through a pool room. %.1f corners each, longest %.0f studs, %.2f ms each, slowest %.1f ms", n / 500, longest, (os.clock() - t0) / 500 * 1000, worst * 1000))
local Beat = load("shared/Beat")
for _, k in { "walk", "run" } do
	local s, dt = 0, 1 / 60
	for i = 1, 60 * 20 do s += Beat.covers(k, i * dt, dt) end
	print(k, string.format("%.1f studs in 20 s = %.2f studs/s; first step lands after %.2f s; may stop at %.2f, %.2f", s, s / 20, Beat[k].length + Beat[k].steps[1] - Beat[k].lead, Beat.nextStop(k, 0), Beat.nextStop(k, 3)))
end
