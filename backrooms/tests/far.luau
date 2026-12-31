-- lune run tests/far.luau : he is put somewhere far from everything he has on his mind, so there is no way there that he can think of.
-- Until 31 December he then looked for one 60 times a second, 35 ms each time: a server can't take that.  He has to think of something nearer, and walk
local load = require("./load")
local Place, Brain = load("shared/Place"), load("server/Brain")
math.randomseed(3)
local R = { NextNumber = function(_, a, b) return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end }
local way, none, asked = Place.way, 0, 0
Place.way = function(...)
	local p, d = way(...)
	asked += 1
	if not p then none += 1 end
	return p, d
end
local worst, walked = 0, 0
for k = 1, 16 do
	local s = load.dry(function() return math.random(12, Place.squares - 13) end)
	local b = Brain.new(s[1], s[2], 0, 0, R)
	b.mind:learn(s[1], s[2])
	b.mind:blank(b.mind.at[1], 3)
	local f = load.away({ x = s[1], z = s[2] })
	b:gone(f[1], f[2], 0)
	b.wait = 0.2
	none, asked = 0, 0
	local t0 = os.clock()
	for i = 1, 60 * 12 do b:update(i / 60, {}) end
	local took = (os.clock() - t0) * 1000 / (60 * 12)
	worst = math.max(worst, took)
	local far = math.sqrt((b.x - f[1]) ^ 2 + (b.z - f[2]) ^ 2)
	walked += far > 6 and 1 or 0
	assert(none <= 3, string.format("no way found %d times of %d, %s (%s)", none, asked, b.mode, b.why))
end
print(string.format("16 times lost: he costs %.2f ms a tick at most, and went somewhere %d times", worst, walked))
assert(walked >= 12, "he just stands there")
