-- lune run tests/kill.luau : ends hundreds of lives all over the place and checks that every one of them works
local load = require("./load")
local Place, Kill, Beat = load("shared/Place"), load("shared/Kill"), load("shared/Beat")
math.randomseed(11)
local PART = tonumber(require("@lune/process").env.PART or "0")
if PART > 0 then math.randomseed(PART * 31) end
local n, t0, worst, none, squeezed, wall = PART > 0 and 60 or 200, os.clock(), 0, 0, 0, 0
local bend = {}
local seen, long, lens, off, scores = {}, {}, {}, 0, {}
for k = 1, n do
	-- somebody runs from one place to another and is caught on the way
	local a = load.dry(function() return math.random(0, Place.squares - 1) end)
	if k % 4 == 0 then -- right by a doorway of the pool rooms
		local w = load("shared/Pools").ways[math.random(#load("shared/Pools").ways)]
		local near = Place.around(w[1], w[2], 0, 22)
		a = near[math.random(#near)]
	end
	local list = Place.around(a[1], a[2], k % 4 == 0 and 3 or 15, k % 4 == 0 and 30 or 130)
	local b = list[math.random(#list)]
	local way = Place.way(a[1], a[2], b[1], b[2])
	local px, pz, hx, hz = a[1], a[2], a[1], a[2] + 5
	if way and #way > 0 then
		local i = math.random(#way)
		local p, q = way[i - 1] or a, way[i]
		local t = math.random()
		px, pz = Place.push(p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t, 1)
		hx, hz = p[1], p[2]
	end
	local x, z, yaw = Place.face(px, pz, hx, hz, 0)
	local last = os.clock()
	local p = Kill.plan(x, z, yaw, function() local c = os.clock() worst = math.max(worst, c - last) last = c end)
	assert(not Place.wet(p.lx, p.lz), "the camera lands in a pool room")
	if p.score < -5 then squeezed += 1 end
	table.insert(long, p.done) table.insert(scores, p.score)
	table.insert(lens, math.sqrt((p.lx - p.bx) ^ 2 + (p.lz - p.bz) ^ 2))
	-- he moves like something alive: no jumps, no walls, and the last step lands on the lens
	local ox, oz, oy = nil, nil, nil
	local gone, dark = nil, 0
	for i = 0, math.floor(p.done * 60) do
		local u = i / 60
		local hx_, hz_, y, clip, t, from = Kill.at(p, u)
		assert(hx_ == hx_ and hz_ == hz_ and y == y, "not a number")
		if ox then
			local d = math.sqrt((hx_ - ox) ^ 2 + (hz_ - oz) ^ 2)
			assert(d < 0.6, string.format("jumps %.2f at %.2f", d, u))
			local dy = math.abs((y - oy + math.pi) % (2 * math.pi) - math.pi)
			assert(dy < math.rad(12), string.format("spins %.0f degrees at %.2f of %.2f %.2f %.2f %s", math.deg(dy), u, p.gone, p.again, p.stomp, clip))
			assert(not Place.wet(hx_, hz_), "he drags you into a pool room")
			if clip ~= "kill" and not Place.clear(hx_, hz_, hx_, hz_, 0.35) then wall += 1 end
		end
		ox, oz, oy = hx_, hz_, y
		if u > Kill.GO and u < p.stomp and not Place.clear(p.lx, p.lz, hx_, hz_) then dark += 1 / 60 gone = gone or u end
	end
	if gone then table.insert(seen, dark) else none += 1 end
	local e = p.stomp
	local fx, fz, fy = Kill.at(p, e)
	local toe = 2.03 + 0.35
	off = math.max(off, math.sqrt((fx - math.sin(fy) * toe + math.cos(fy) * 0.34 - p.lx) ^ 2 + (fz - math.cos(fy) * toe - math.sin(fy) * 0.34 - p.lz) ^ 2))
	table.insert(bend, p.bend or 0)
	local at = Beat.at("run", e - p.again, p.from)
	assert(math.abs(at - Beat.run.steps[2]) < 0.01, "the stomp misses its step")
end
table.sort(bend) print(string.format("bent %.2f usually, 9 in 10 under %.2f, most %.2f", bend[#bend//2], bend[math.floor(#bend*.9)], bend[#bend]))
table.sort(seen) table.sort(long) table.sort(lens) table.sort(scores)
local mid = function(t) return t[#t // 2 + 1] or -1 end
print(string.format("%d kills: %.1f s each (%.1f to %.1f). camera %.1f studs from you (%.1f at least). out of sight for %.1f s (%.1f to %.1f), never out of sight %d times, squeezed in %d times, brushes a wall in %d frames. foot misses the lens by %.2f studs at most. planning: %.0f ms each, %.1f ms in one go at most. score %.1f, worst %.1f",
	n, mid(long), long[1], long[#long], mid(lens), lens[1], mid(seen), seen[1] or -1, seen[#seen] or -1, none, squeezed, wall, off, (os.clock() - t0) / n * 1000, worst * 1000, mid(scores), scores[1]))
