-- lune run tests/still.luau [HOW MANY] [SEED] : the Still Life.  Where he stands, how he gets going, whole chases, and that he never leaves the office
local process = require("@lune/process")
local load = require("./load")
local Place, Office, Pace, Body, Grip, Ways = load("shared/Place"), load("shared/Office"), load("shared/Pace"), load("shared/Still"), load("shared/Grip"), load("server/Ways")
local Still, Hunt, Doors = load("server/Still"), load("server/Hunt"), load("shared/Doors")
local Random_ = Random or require("@lune/roblox").Random
local many, seed = tonumber(process.args[1]) or 30, tonumber(process.args[2]) or 1
local wrong = 0
local function check(ok, ...) local s = string.format(...) if ok then print("ok     " .. s) else wrong += 1 print("WRONG  " .. s) end end
math.randomseed(seed)
local random = { NextNumber = function(_, a, b) return a and a + (b - a) * math.random() or math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end }
local DT = 1 / 60
-- how he gets going
local u, far, at95 = 0, 0, nil
while u < 4 do far += Body.speed(u) * DT u += DT if not at95 and Body.speed(u) > Body.RUN * 0.999 then at95 = u end end
check(math.abs(Body.WAKE - 3) < 1e-9 and math.abs(at95 - 3) < 0.1 and math.abs(far - Body.dist(4)) < 0.4, "flat out (%.0f) after %.1f s, %.0f studs on by then", Body.RUN, at95, Body.dist(3))
check(Body.speed(0.5) < 6 and Body.speed(1.5) < 14, "and not at once: %.1f after half a second, %.1f after one and a half", Body.speed(0.5), Body.speed(1.5))
local all = Still.spots()
check(#all > 30, "%d places to stand in, all to be seen from %d studs away or more", #all, 84)
-- someone walks about the office and never looks at him closely
local function person(x, z) return { id = 1, x = x, z = z, speed = 0, yaw = 0, torch = false, low = false, wet = true, lit = 0.6, vx = 0, vz = 0 } end
local A = Office.area
local function somewhere() while true do local x, z = random:NextNumber(A[1] + 6, A[3] - 6), random:NextNumber(A[2] + 6, A[4] - 6) if Place.clear(x, z, x, z, 1.6) then return x, z end end end
-- walks a way at a speed.  true: still on it
local function go(p, speed)
	local w = p.way and p.way[p.step]
	while w and (w[1] - p.x) ^ 2 + (w[2] - p.z) ^ 2 < 1 do p.step += 1 w = p.way[p.step] end
	if not w then p.vx, p.vz, p.speed = 0, 0, 0 return false end
	local dx, dz = w[1] - p.x, w[2] - p.z
	local d = math.sqrt(dx * dx + dz * dz)
	local b = Place.gate(p.x, p.z, p.x + dx / d * 2.4, p.z + dz / d * 2.4)
	if b then Doors.set(b.door, Doors.OPEN * -Doors.side(b, p.x, p.z), 1) end
	p.vx, p.vz, p.speed = dx / d * speed, dz / d * speed, speed
	p.x, p.z = Place.push(p.x + p.vx * DT, p.z + p.vz * DT, 1)
	return true
end
local now = 0
local function inside(him) return him.x > A[1] + 1.5 and him.x < A[3] - 1.5 and him.z > A[2] + 1.5 and him.z < A[4] - 1.5 end
do
	local seen, first, popped, out, moves, woken, looks = 0, {}, 0, 0, 0, 0, {}
	for k = 1, 6 do
		local him = Still.new(random, now)
		local p = person(somewhere())
		local since, was = now, him.count
		local sight, saw = false, nil
		local t0 = now
		while now - t0 < 150 do
			now += DT
			if not p.way or not go(p, Pace.walk) then local x, z = somewhere() p.way, p.step = Place.way(p.x, p.z, x, z, A), 1 end
			local x, z = him.x, him.z
			local had = Place.clear(p.x, p.z, x, z)
			him:update(now, DT, { p })
			if him.mode ~= "stand" then woken += 1 him = Still.new(random, now) was = him.count continue end
			if him.count ~= was then moves += 1 was = him.count if had or Place.clear(p.x, p.z, him.x, him.z) then popped += 1 end end
			if not inside(him) then out += 1 end
			local s = Place.clear(p.x, p.z, him.x, him.z)
			if s and not sight then table.insert(looks, math.sqrt((p.x - him.x) ^ 2 + (p.z - him.z) ^ 2)) if not saw then saw = now - t0 table.insert(first, saw) end end
			sight = s
		end
	end
	table.sort(looks) table.sort(first)
	check(#looks > 0 and popped == 0 and out == 0, "15 minutes of walking about: there he stands %d times, %.0f studs away usually (%.0f to %.0f), the first time after %.0f s usually; he changed places %d times, seen doing it %d times; %d times somebody came too near", #looks, looks[#looks // 2 + 1], looks[1], looks[#looks], first[#first // 2 + 1] or -1, moves, popped, woken)
end
-- chases.  Somebody looks at him, and runs for a way out as soon as they understand
local function chase(how)
	local him = Still.new(random, now)
	local p
	for _ = 1, 400 do
		local s = all[random:NextInteger(1, #all)]
		him.x, him.z = s.x, s.z
		local x, z = somewhere()
		local d = math.sqrt((x - s.x) ^ 2 + (z - s.z) ^ 2)
		if d > 70 and d < 190 and Place.clear(x, z, s.x, s.z) then p = person(x, z) break end
	end
	if not p then return nil end
	now += 20
	him.calm = 0
	him:noticed(1, now, { p })
	local t0, fear, wind, closest, stuck, out, cuts, modes = now, Pace.calm(), Pace.fresh(), 999, 0, 0, 0, {}
	local plan, hid, slow = 0, nil, 0
	while now - t0 < 75 do
		now += DT
		local hx, hz = him.x, him.z
		him:update(now, DT, { p })
		modes[him.mode] = true
		if him.cut ~= 0 then cuts += 1 end
		if not inside(him) then out += 1 end
		local moved = math.sqrt((him.x - hx) ^ 2 + (him.z - hz) ^ 2)
		if him.mode == "run" and now - him.since > 1 and moved < 2 * DT then stuck += DT end
		local d = math.sqrt((p.x - him.x) ^ 2 + (p.z - him.z) ^ 2)
		closest = math.min(closest, d)
		if him.mode == "run" and d < Grip.TOUCH and Place.clear(p.x, p.z, him.x, him.z) then return { how = "caught", t = now - t0, d = closest, stuck = stuck, out = out, cuts = cuts, modes = modes } end
		if not Office.inside(p.x, p.z) then return { how = "out", t = now - t0, d = closest, stuck = stuck, out = out, cuts = cuts, modes = modes } end
		-- you
		local after = him.mode == "run"
		local rush = Pace.fear(fear, now, after)
		if now - t0 > 1.6 then
			if how == "lost" then
				-- doesn't know the place: away from him, on the way they are going, and out if they see a way out
				if now > plan then
					plan = now + 0.45
					local pick, way = nil, nil
					for _, w in Office.ways do
						local d = math.sqrt((w[1] - p.x) ^ 2 + (w[2] - p.z) ^ 2)
						if d < 60 and Place.clear(p.x, p.z, w[1] - w[3] * 2, w[2] - w[4] * 2) then pick = { w[1] + w[3] * 4, w[2] + w[4] * 4 } end
					end
					if pick then way = Place.way(p.x, p.z, pick[1], pick[2], true)
					else
						local best, here, v = -math.huge, Ways.at(p.x, p.z), math.sqrt(p.vx ^ 2 + p.vz ^ 2) + 0.01
						for _, n in Ways.near[here] do
							for _, m in Ways.near[n] do
								for _, q in Ways.near[m] do
									if not Ways.sees(here, q) and Ways.about(here, q) > 20 then continue end
									local dx, dz = Ways.x[q] - p.x, Ways.z[q] - p.z
									local l = math.sqrt(dx * dx + dz * dz) + 0.01
									local score = (dx * p.vx + dz * p.vz) / (l * v) * 14 + math.sqrt((Ways.x[q] - him.x) ^ 2 + (Ways.z[q] - him.z) ^ 2) + l + Place.reach(p.x, p.z, dx / l, dz / l, 50) * 0.3 + random:NextNumber(0, 6)
									if score > best then best, pick = score, q end
								end
							end
						end
						if pick then way = Place.way(p.x, p.z, Ways.x[pick], Ways.z[pick], A) end
					end
					p.way, p.step = way, 1
				end
				go(p, Pace.breathe(wind, DT, true, rush > 0) and Pace.run + rush or Pace.jog)
			elseif how == "out" or how == "turn" then
				if now > plan then
					plan = now + (how == "turn" and 0.5 or 99)
					local best, pick = math.huge, nil
					for _, w in Office.ways do
						local way, long = Place.way(p.x, p.z, w[1] + w[3] * 4, w[2] + w[4] * 4, true)
						if way then
							-- not past him
							local a = math.atan2(way[1][1] - p.x, way[1][2] - p.z) - math.atan2(him.x - p.x, him.z - p.z)
							local cost = long + (math.cos(a) > 0.6 and 200 or 0)
							if cost < best then best, pick = cost, way end
						end
					end
					p.way, p.step = pick, 1
				end
				local can = Pace.breathe(wind, DT, true, rush > 0)
				go(p, can and Pace.run + rush or Pace.jog)
			else
				-- round a few corners, and then down on the floor and still
				if not hid and now > plan then
					plan = now + 30
					local best, pick = -math.huge, nil
					for _ = 1, 24 do
						local x, z = somewhere()
						local way, long = Place.way(p.x, p.z, x, z, A)
						if way and long < 150 and long > 50 and not Place.clear(x, z, him.x, him.z) then
							local s = #way * 20 - long * 0.2 + math.sqrt((x - him.x) ^ 2 + (z - him.z) ^ 2) * 0.3
							if s > best then best, pick = s, way end
						end
					end
					p.way, p.step = pick, 1
				end
				if not hid and not go(p, Pace.breathe(wind, DT, true, rush > 0) and Pace.run + rush or Pace.jog) then hid = now end
				p.low = hid ~= nil
				if hid and him.mode == "stand" then return { how = "hid", t = now - t0, d = closest, stuck = stuck, out = out, cuts = cuts, modes = modes } end
			end
		end
	end
	return { how = "long", t = 75, d = closest, stuck = stuck, out = out, cuts = cuts, modes = modes }
end
do
	-- between a table and a wall, where he doesn't fit
	local p, s = person(A[1] + 127.5, A[2] + 53.5), nil
	local him = Still.new(random, now)
	for _, q in all do him.x, him.z = q.x, q.z if not s and (q.x - p.x) ^ 2 + (q.z - p.z) ^ 2 < 90 * 90 and him:sees(p) then s = q end end
	him.x, him.z = s.x, s.z
	him:wake(1, now, "test")
	local t, near = 0, 999
	while t < 25 and him.mode == "run" do t += DT now += DT him:update(now, DT, { p }) near = math.min(near, math.sqrt((p.x - him.x) ^ 2 + (p.z - him.z) ^ 2)) end
	check(him.mode ~= "run", "where he doesn't fit he gives up after %.0f s, %.1f studs away from you (%s)", t, near, him.why)
end
local STYLES = { out = { 0, 0.5 }, turn = { 0, 0.5 }, lost = { 0.3, 0.85 }, hide = { 0.2, 0.85 } } -- how many of them he may have
for _, how in process.args[3] and { process.args[3] } or { "out", "turn", "lost", "hide" } do
	local n, got, t, cuts, stuck, out, long, done = {}, 0, {}, 0, 0, 0, 0, 0
	local c0 = os.clock()
	for _ = 1, many do
		local r = chase(how)
		if r then
			done += 1
			n[r.how] = (n[r.how] or 0) + 1
			if r.how == "caught" then table.insert(t, r.t) end
			cuts += r.cuts > 0 and 1 or 0
			stuck = math.max(stuck, r.stuck)
			out += r.out
		end
	end
	table.sort(t)
	check(out == 0 and stuck < 1.5 and (n.caught or 0) >= done * STYLES[how][1] and (n.caught or 0) <= done * STYLES[how][2], "%s: %d chases, caught %d (after %.0f s usually), got out %d, hid until he gave up %d, still going %d; he cut them off in %d; stood still %.1f s at most, outside %d; %.1f s of computing", how, done, n.caught or 0, t[#t // 2 + 1] or 0, n.out or 0, n.hid or 0, n.long or 0, cuts, stuck, out, os.clock() - c0)
end
if wrong > 0 then error("no") end
print("all right")
