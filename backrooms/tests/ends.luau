-- lune run tests/ends.luau SEED : kills people for 40 seconds, and looks where he stands when it is over.
-- His last step may end with a shoulder in a wall (1 in 230); by then your screen is blue, and within 0.7 s he has to be out of it (Kill.at)
local load = require("./load")
local Place, Brain = load("shared/Place"), load("server/Brain")
math.randomseed(tonumber(require("@lune/process").args[1] or "1") :: number)
local R = { NextNumber = function(_, a, b) return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end }
local n, close, t0 = 0, 0, os.clock()
local b
while os.clock() - t0 < 40 do
	local a = load.dry(function() return math.random(0, Place.squares - 1) end)
	local px, pz = Place.push(a[1] + math.random() * 14 - 7, a[2] + math.random() * 14 - 7, 1)
	local t = math.random() * 6.28
	local hx, hz = px + math.cos(t) * 6, pz + math.sin(t) * 6
	if Place.wet(px, pz) or not Place.clear(px, pz, px, pz, 1) or not Place.clear(px, pz, hx, hz) then continue end
	local x, z, yaw = Place.face(px, pz, hx, hz, 0)
	b = b or Brain.new(x, z, yaw, 0, R)
	local now = n * 20
	b:catch(1, x, z, yaw, now)
	b:update(now + 1.6, {})
	local stomp = b.plan_.stomp
	for _, t in { stomp - 0.1, stomp + 0.75, stomp + 1, stomp + 2, stomp + 4 } do
		b:update(now + t, {})
		if t < stomp then continue end
		assert(b.mode ~= "catch", "it never ends")
		assert(Place.clear(b.x, b.z, b.x, b.z, 0.6), string.format("stands in a wall at %.2f %.2f, %.2f s after the end, %s", b.x, b.z, t - stomp, b.mode))
	end
	if not Place.clear(b.x, b.z, b.x, b.z, 0.75) then close += 1 end
	n += 1
end
print(n, "kills, he never ends up in a wall; right up against one", close)
