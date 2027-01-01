-- lune run tests/ends.luau SEED : kills people for 20 seconds, and looks where he stands when it is over.
local load = require("./load")
local Place, Brain, Kill = load("shared/Place"), load("server/Brain"), load("shared/Kill")
math.randomseed(tonumber(require("@lune/process").args[1] or "1") :: number)
local R = { NextNumber = function(_, a, b) return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end }
local n, close, t0 = 0, 0, os.clock()
local b
while os.clock() - t0 < 20 do
	local a = load.dry(function() return math.random(0, Place.squares - 1) end)
	local px, pz = Place.push(a[1] + math.random() * 14 - 7, a[2] + math.random() * 14 - 7, 1)
	local t = math.random() * 6.28
	local hx, hz = px + math.cos(t) * 6, pz + math.sin(t) * 6
	if Place.wet(px, pz) or Place.nook(px, pz) or not Place.clear(px, pz, px, pz, 1) or not Place.clear(px, pz, hx, hz) then continue end
	local x, z, yaw = Place.face(px, pz, hx, hz, 0)
	b = b or Brain.new(x, z, yaw, 0, R)
	local now = n * 20
	b:catch(1, x, z, yaw, now)
	b:update(now + 1.6, {})
	assert(b.mode == "catch", "it is over too soon")
	for _, t in { Kill.OVER - 0.1, Kill.OVER + 0.1, Kill.OVER + 1, Kill.OVER + 2, Kill.OVER + 4 } do
		b:update(now + t, {})
		if t < Kill.OVER then assert(b.mode == "catch" and b.x == x and b.z == z, "he walks off in the middle of it") continue end
		assert(b.mode == "done" and b.x == x and b.z == z, "it never ends")
		assert(Place.clear(b.x, b.z, b.x, b.z, 0.6), string.format("stands in a wall at %.2f %.2f, you %.2f %.2f, he came from %.2f %.2f%s", b.x, b.z, px, pz, hx, hz, Place.nook(b.x, b.z) and ", in a crawl space" or ""))
	end
	b:update(now + Kill.OVER + 14, {})
	assert(b.mode ~= "done" and b.mode ~= "catch", "he stands there for ever")
	if not Place.clear(b.x, b.z, b.x, b.z, 0.75) then close += 1 end
	n += 1
end
print(n, "kills, he never ends up in a wall; right up against one", close)
