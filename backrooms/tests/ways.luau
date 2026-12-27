-- lune run tests/ways.luau : is the map in his head right?
local load = require("./load")
local Place = load("shared/Place")
local t0 = os.clock()
local Ways = load("server/Ways")
print(string.format("%d squares unpacked in %.0f ms", Ways.count, (os.clock() - t0) * 1000))
math.randomseed(4)
local off, n, big = 0, 0, 0
for _ = 1, 300 do
	local a, b = math.random(Ways.count), math.random(Ways.count)
	local _, len = Place.way(Ways.x[a], Ways.z[a], Ways.x[b], Ways.z[b])
	if len < 250 then local e = Ways.far(a, b) - len off += math.abs(e) big = math.max(big, math.abs(e)) n += 1 end
	assert(Ways.far(a, b) == Ways.far(b, a) and Ways.sees(a, b) == Ways.sees(b, a))
end
local few, most, lone = 99, 0, 0
for a = 1, Ways.count do local k = #Ways.near[a] few = math.min(few, k) most = math.max(most, k) if k == 0 then lone += 1 end end
print(string.format("against the real way: off by %.1f studs usually, %.1f at most. Every square has %d to %d neighbours, %d have none", off / n, big, few, most, lone))
local t1 = os.clock()
for _ = 1, 100 do local a, b = math.random(Ways.count), math.random(Ways.count) local r = Ways.route(a, b, function(m) return Ways.sees(m, b) and 3 or 1 end) assert(r[#r] == b or a == b) end
print(string.format("a sneaky route: %.2f ms", (os.clock() - t1) * 10))
