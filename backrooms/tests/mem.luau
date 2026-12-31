-- lune run tests/mem.luau : how much memory he needs over many games
local load = require("./load")
local g0 = gcinfo()
local Place, Brain, Ways, Roam = load("shared/Place"), load("server/Brain"), load("server/Ways"), load("server/Roam")
local function show(w) print(string.format("%-28s %6.1f MB", w, gcinfo() / 1024)) end
show("loaded")
for i = 0, Place.squares - 1, 3 do for j = 0, Place.squares - 1, 3 do Place.spot(i, j) end end
show("whole map worked out")
local t0 = os.clock()
while not Ways.study(0.5) and os.clock() - t0 < 25 do end
show("study")
local R = { NextNumber = function(_, a, b) return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end }
local s = load.dry(function() return math.random(12, Place.squares - 13) end)
local b, roam = Brain.new(s[1], s[2], 0, 0, R), Roam.new(R)
local me = { id = 1, x = 0, z = 0, vx = 0, vz = 0, speed = 12 }
t0 = os.clock()
local last, moved, most = 0, 0, 0
for i = 1, 30 * 60 * 90 do
	local now = i / 30
	if i % 600 == 1 then local q = load.dry(function() return math.random(12, Place.squares - 13) end) me.x, me.z = q[1], q[2] end
	if b.mode == "catch" and now - b.since > 2 then me.x, me.z = 30, 30 end
	b:update(now, { me })
	if roam:step(b, now, { me }, 0.002) then local f = load.away(me) b:gone(f[1], f[2], now) roam:spare(1, now) moved += 1 end
	most = math.max(most, gcinfo() / 1024)
	if os.clock() - last > 10 then last = os.clock() show(string.format("minute %.1f, moved %d", now / 60, moved)) end
	if os.clock() - t0 > 45 then break end
end
print(string.format("%.0f MB at most", most))
assert(most < 400, "too much")
