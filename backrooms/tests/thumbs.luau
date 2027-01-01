-- lune run tests/thumbs.luau [CURVE.csv] : does the Familiar turn its head like somebody with a thumb on a screen?  Uneven, in several goes, with real stops in between, and it still gets there
local load = require("./load")
local Familiar = load("server/Familiar")
local R = { NextNumber = function(_, a, b) return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end }
math.randomseed(4)
local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
local f = Familiar.new(R)
local DT, rows = 1 / 60, {}
local still, moving, kinks, goes, arrive, late, dead = 0, 0, 0, 0, {}, 0, 0
local now, target, tip, since, there = 0, 0, 0, 0, true
local last, speed, run = f.yaw, 0, 0
for i = 1, 60 * 600 do
	now += DT
	if i % 210 == 0 then
		if not there then late += 1 end
		target, tip, since, there = R:NextNumber(-3.1, 3.1), R:NextNumber(-0.2, 0.2), now, false
		goes += 1
	end
	f:eyes(now, target, tip, 0.1)
	local v = wrap(f.yaw - last) / DT
	last = f.yaw
	assert(f.yaw == f.yaw and math.abs(f.pitch) < 1.3, "it looks nowhere")
	if math.abs(v) < 1e-4 then still += 1 else
		moving += 1
		if math.abs(v - speed) > 0.25 * math.max(math.abs(v), math.abs(speed)) then kinks += 1 end
		if speed == 0 then run += 1 end
	end
	if math.abs(speed) > 1.5 and math.abs(v) < 1e-4 then dead += 1 end -- from that fast to nothing in one frame
	speed = math.abs(v) < 1e-4 and 0 or v
	if not there and math.abs(wrap(target + f.offy - f.yaw)) < 0.3 then there = true table.insert(arrive, now - since) end
	if i < 1800 then table.insert(rows, string.format("%.3f,%.4f,%.4f,%.4f", now, target, f.yaw, f.pitch)) end
end
table.sort(arrive)
local mid = arrive[#arrive // 2]
print(string.format("%d turns: there after %.2f s usually, %.2f s at most, %d never; %.1f pushes each; dead still %.0f%% of the time; its speed jumps in %.0f%% of the frames it moves in; stops dead %d times", goes, mid, arrive[#arrive], late, run / goes, 100 * still / (still + moving), 100 * kinks / moving, dead))
assert(mid > 0.15 and mid < 0.9 and late < goes * 0.02, "it doesn't get there")
assert(still / (still + moving) > 0.5, "it never holds still")
assert(kinks / moving > 0.25, "too smooth")
local out = require("@lune/process").args[1]
if out then require("@lune/fs").writeFile(out, table.concat(rows, "\n")) end
