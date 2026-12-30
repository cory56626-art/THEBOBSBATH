-- lune run tests/circle.luau : can you beat him by running rings round him in an open spot, or by dodging past?  You must not
local load = require("./load")
local Place, Brain, Pace = load("shared/Place"), load("server/Brain"), load("shared/Pace")
local R = { NextNumber = function(_, a, b) return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end }
math.randomseed(8)
local times, never = {}, 0
for k = 1, 40 do
	local s = Place.spot(math.random(0, Place.squares - 1), math.random(0, Place.squares - 1))
	local b = Brain.new(s[1], s[2], 0, 0, R) -- he has to have seen you first
	local me = { id = 1, speed = Pace.run }
	local rad, a, way = 6 + k % 4 * 2, math.random() * 6.28, k % 2 == 0 and 1 or -1
	repeat -- somewhere he can see you: he only comes for what he sees
		a += 0.7
		me.x, me.z = Place.push(b.x + math.cos(a) * rad, b.z + math.sin(a) * rad, 1)
	until Place.clear(me.x, me.z, b.x, b.z)
	b.yaw = Brain.toward(me.x - b.x, me.z - b.z)
	local got = nil
	for i = 1, 30 * 15 do
		local now = i / 30
		b:update(now, { me })
		if b.mode == "catch" or b.mode == "run" and (me.x - b.x) ^ 2 + (me.z - b.z) ^ 2 < Brain.TOUCH ^ 2 then got = now break end
		-- always a quarter turn ahead of him, at full speed
		local ang = math.atan2(me.z - b.z, me.x - b.x) + way * 0.8
		local tx, tz = b.x + math.cos(ang) * rad, b.z + math.sin(ang) * rad
		local dx, dz = tx - me.x, tz - me.z
		local l = math.max(0.01, math.sqrt(dx * dx + dz * dz))
		me.vx, me.vz = dx / l * Pace.run, dz / l * Pace.run
		me.x, me.z = Place.push(me.x + me.vx / 30, me.z + me.vz / 30, 1)
	end
	if got then table.insert(times, got) else never += 1 end
end
table.sort(times)
print(string.format("running rings round him: he got you %d of 40 times, after %.1f s usually, %.1f s at most", #times, times[#times // 2 + 1] or -1, times[#times] or -1))
assert(never == 0, "you can beat him by running in circles")
