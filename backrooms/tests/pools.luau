-- lune run tests/pools.luau : he chases people who run into the pool rooms.  He never sets foot in there: he stops at the doorway, stands there, and goes away again
local load = require("./load")
local Place, Brain, Roam, Pools, Pace = load("shared/Place"), load("server/Brain"), load("server/Roam"), load("shared/Pools"), load("shared/Pace")
local PART = tonumber(require("@lune/process").env.PART or "1")
math.randomseed(PART * 5)
local R = { NextNumber = function(_, a, b) return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end }
local stood, gap, caught, tried, waits, turns, runs = 0, {}, 0, 0, {}, {}, {}
for k = 1, 60 do
	local w = Pools.ways[math.random(#Pools.ways)]
	-- which side is dry
	local out
	for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do if not Place.wet(w[1] + d[1] * 3, w[2] + d[2] * 3) and Place.clear(w[1] + d[1] * 3, w[2] + d[2] * 3, w[1] - d[1] * 3, w[2] - d[2] * 3) then out = d end end
	if not out then continue end
	-- somebody some way off the doorway, him behind them
	local list = Place.around(w[1] + out[1] * 14, w[2] + out[2] * 14, 0, 30)
	local s = list[math.random(#list)]
	local far = Place.around(s[1], s[2], 24, 60)
	local h
	for _ = 1, 80 do local q = far[math.random(#far)] if Place.clear(q[1], q[2], s[1], s[2]) and (q[1] - w[1]) ^ 2 + (q[2] - w[2]) ^ 2 > ((s[1] - w[1]) ^ 2 + (s[2] - w[2]) ^ 2) + 400 then h = q break end end
	if not h then continue end
	tried += 1
	local him, roam = Brain.new(h[1], h[2], Brain.toward(s[1] - h[1], s[2] - h[2]), 0, R), Roam.new(R)
	local me = { id = 1, x = s[1], z = s[2], vx = 0, vz = 0, speed = 0, wet = false }
	local in_ = { w[1] - out[1] * 20, w[2] - out[2] * 20 }
	local way, step = Place.way(me.x, me.z, in_[1], in_[2], true), 1
	local stop, went, begun, ran = nil, nil, nil, nil
	for i = 1, 60 * 45 do
		local now = i / 60
		-- they run the moment he does
		if him.mode == "run" then begun = begun or now end
		if begun and way and way[step] then
			local dx, dz = way[step][1] - me.x, way[step][2] - me.z
			local d = math.sqrt(dx * dx + dz * dz)
			if d < 0.7 then step += 1 me.vx, me.vz = 0, 0 else load.push(me, dx / d, dz / d, 0) me.vx, me.vz = dx / d * Pace.run, dz / d * Pace.run me.x += me.vx / 60 me.z += me.vz / 60 end
		else
			me.vx, me.vz = 0, 0
		end
		me.wet = Place.wet(me.x, me.z)
		local ox, oz = him.x, him.z
		him:update(now, { me })
		assert(not Place.wet(him.x, him.z), "he is in a pool room")
		if him.mode == "run" and not me.wet and (me.x - him.x) ^ 2 + (me.z - him.z) ^ 2 < Brain.TOUCH ^ 2 then him:catch(1, him.x, him.z, him.yaw, now) end
		assert(not (me.wet and him.mode == "catch"), "caught inside a pool room")
		if him.mode == "catch" then caught += 1 break end
		if him.why == "won't go in there" and not ran then ran = now table.insert(runs, math.sqrt((him.x - w[1]) ^ 2 + (him.z - w[2]) ^ 2)) end
		if him.why == "looks in after you" and not stop then
			stop = now stood += 1
			local d = math.sqrt((him.x - w[1]) ^ 2 + (him.z - w[2]) ^ 2)
			table.insert(gap, d)
			table.insert(turns, math.deg(math.abs(Brain.wrap(Brain.toward(-out[1], -out[2]) - him.yaw))))
		end
		if stop and him.mode ~= "rest" and not went then went = now table.insert(waits, now - stop) end
		if went and now - went > 12 then break end
		local jump = math.sqrt((him.x - ox) ^ 2 + (him.z - oz) ^ 2)
		assert(jump < 0.6, string.format("jumps %.2f during %s", jump, him.mode))
	end
end
table.sort(runs) table.sort(gap) table.sort(waits) table.sort(turns)
local function q(t, f) return t[math.clamp(math.ceil(#t * f), 1, math.max(1, #t))] or -1 end
print(string.format("%d chases to a pool room: caught before it %d, stood in the doorway %d; runs up to %.0f studs from it usually (%.0f to %.0f), then walks to %.1f studs (%.1f to %.1f), facing it within %.0f degrees usually (9 in 10 within %.0f), stands there %.1f s usually (%.1f to %.1f)", tried, caught, stood, q(runs, 0.5), runs[1] or -1, runs[#runs] or -1, q(gap, 0.5), gap[1] or -1, gap[#gap] or -1, q(turns, 0.5), q(turns, 0.9), q(waits, 0.5), waits[1] or -1, waits[#waits] or -1))
