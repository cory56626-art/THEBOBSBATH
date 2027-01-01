-- lune run tests/ways.luau : is the map in his head right, and how long does it take him to look things up?
local load = require("./load")
local Place, Ways = load("shared/Place"), load("server/Ways")
math.randomseed(4)
local W = Place.squares * 12
local far, big, n, t, m, other = 0, 0, 0, 0, 0, 0
for _ = 1, 60 do
	local a
	repeat a = Ways.at(math.random() * W, math.random() * W) until not Place.wet(Ways.x[a], Ways.z[a])
	local c = os.clock() Ways.far(a, a) t += os.clock() - c m += 1
	for _ = 1, 12 do
		local b = Ways.some({ NextInteger = function(_, p, q) return math.random(p, q) end }, a, 16)
		local _, len = Place.way(Ways.x[a], Ways.z[a], Ways.x[b], Ways.z[b])
		assert(not Place.wet(Ways.x[b], Ways.z[b]), "he thinks of a pool room")
		if len < 235 then local e = Ways.far(a, b) - len far += math.abs(e) big = math.max(big, math.abs(e)) n += 1 end
		assert(Ways.sees(a, b) == Ways.sees(b, a), "he sees you but you don't see him")
		-- a way that goes round outside what he knows can look longer from one end
		if math.abs(Ways.far(a, b) - Ways.far(b, a)) > 2 then other += 1 end
		assert(Ways.sees(a, b) == Place.clear(Ways.x[a], Ways.z[a], Ways.x[b], Ways.z[b], nil, true)) -- as if every door were shut
		if a ~= b and Ways.far(a, b) < 255 then local r = Ways.route(a, b, function(k) return Ways.sees(k, b) and 3 or 1 end) assert(r[#r] == b, "the way doesn't get there") end
	end
end
assert(other < 60 * 12 * 0.03, other .. " ways are different there and back")
print(string.format("distances off by %.1f studs usually, %.0f at most (%d tried)", far / n, big, n))
print(string.format("a map of one square, from nothing: %.2f ms", t / m * 1000))
local x, z = 700, 700
local c, k = os.clock(), 0
repeat k += 1 until Ways.warm(x, z, 0.0015)
print(string.format("everything around him: %.0f ms, spread over %d frames", (os.clock() - c) * 1000, k))
c, k = os.clock(), 0
for i = 1, 60 do x += 25 / 60 repeat k += 1 until Ways.warm(x, z, 0.0015) end
print(string.format("while he runs: %.2f ms a frame", (os.clock() - c) * 1000 / 60))
