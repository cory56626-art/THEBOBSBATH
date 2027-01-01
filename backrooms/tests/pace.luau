-- lune run tests/pace.luau GAMES RUNS : somebody joins and explores (RUNS: how much of the time they run, 0 to 1).  How long until something happens, and how long is nothing going on?  PART=1 to 4
local process = require("@lune/process")
local load = require("./load")
local Place, Brain, Ways, Roam, Pace = load("shared/Place"), load("server/Brain"), load("server/Ways"), load("server/Roam"), load("shared/Pace")
local Power, Switch = load("shared/Power"), load("server/Switch")
local DARK = process.env.DARK ~= "0" -- with blackouts.  TORCH: how many people turn their flashlight on in the dark
local TORCH = tonumber(process.env.TORCH or "0.6")
local games, runs, part = tonumber(process.args[1] or "8"), tonumber(process.args[2] or "0.85"), tonumber(process.env.PART or "1")
local function rng(s) local function n() s = (s * 1103515245 + 12345) % 2147483648 return s / 2147483648 end return { NextNumber = function(_, a, b) return a + (b - a) * n() end, NextInteger = function(_, a, b) return a + math.floor(n() * (b - a + 1)) end } end
local HEAR, LONG, dt = 75, 60 * tonumber(process.env.MINUTES or "15"), 1 / 30 -- studs from which his steps mean something; seconds a game
local heard, seen, chased, quiet, chases, caught, away, plain, total, visits, stay, peace, runs_ = {}, {}, {}, 0, 0, 0, 0, 0, 0, 0, 0, {}, {}
local all_, out_, both, withhim = 0, 0, 0, 0
for g = 1, games do
	local R = rng((g + (part - 1) * games) * 977 + 11)
	local function dry() while true do local s = Place.spot(R:NextInteger(12, Place.squares - 13), R:NextInteger(12, Place.squares - 13)) if not Place.wet(s[1], s[2]) then return s end end end
	local s = dry()
	local me = { id = 1, x = s[1], z = s[2], vx = 0, vz = 0, speed = 0 }
	local function corner() return load.away(me) end
	local far = corner()
	local b, roam = Brain.new(far[1], far[2], 0, 0, R), Roam.new(R)
	roam:spare(1, R:NextNumber(Roam.QUIETEST, Roam.QUIET))
	for k = 1, Power.count do Power.set(k, true, 0) end
	local sw = Switch.new(R, 0)
	local bright, torch = 1, R:NextNumber(0, 1) < TORCH
	if DARK then roam.before = function(p, now) return sw:before(p, now) end end
	local way, step, replan, fast, here = nil, 1, 0, true, false
	local wind = Pace.fresh()
	local h, v, c, lastChase, asleep, fear, count, came, ended = nil, nil, nil, nil, 0, Pace.calm(), b.count, 0, nil
	for i = 1, LONG / dt do
		local now = i * dt
		local people = now > 4 and now > asleep and { me } or {}
		if DARK then
			sw:step(now, people)
			if i % 6 == 0 then bright = Power.level(me.x, me.z) end
			me.lit, me.torch = bright, torch and bright < 0.25
			all_ += dt if Power.out(Power.at(me.x, me.z)) then out_ += dt if here then both += dt end end if here then withhim += dt end
		end
		if not here then b.last = now else b:update(now, people) end
		local x0, z0 = b.x, b.z
		if here then stay += dt end
		if roam:step(b, now, people, 0.003) then
			here = false sw:over()
			if now > asleep and Place.clear(b.x, b.z, me.x, me.z) then plain += 1 end -- he may not vanish before your eyes either
			local s = corner()
			b:gone(s[1], s[2], now)
			count = b.count
			continue
		end
		if b.count ~= count then count = b.count if b.mode ~= "stand" then if not here then visits += 1 came = now end here = true end end
		if (b.x ~= x0 or b.z ~= z0) and Place.clear(b.x, b.z, me.x, me.z) then plain += 1 end
		if now < asleep then continue end
		local d = math.sqrt((me.x - b.x) ^ 2 + (me.z - b.z) ^ 2)
		if b.mode == "catch" then
			caught += 1 asleep = now + 9.5 way = nil fear = Pace.calm() lastChase = nil ended = now
			local list = Place.around(me.x, me.z, 50, 150)
			for _ = 1, 40 do local q = list[R:NextInteger(1, #list)] me.x, me.z = q[1], q[2] if not Place.wet(q[1], q[2]) and not Place.clear(q[1], q[2], b.x, b.z) then break end end
			continue
		end
		local hunted = here and b.mode == "run" and b.who == 1
		if hunted and not c then c = now end
		if hunted and not lastChase then lastChase = now chases += 1 if ended then table.insert(peace, now - ended) end elseif not hunted and lastChase then table.insert(runs_, now - lastChase) lastChase = nil ended = now away += 1 end
		if here and d < HEAR and b.mode ~= "stand" and b.mode ~= "rest" then h = h or now end
		if here and Place.clear(me.x, me.z, b.x, b.z) and d < 160 then v = v or now end
		if not (here and d < HEAR) then quiet += dt end
		total += dt
		local rush = Pace.fear(fear, now, hunted)
		if not way or step > #way or (hunted and now > replan) then
			replan = now + 2.5 fast = R:NextNumber(0, 1) < runs
			local list, best, pick = Place.around(me.x, me.z, 50, 170), -math.huge, nil
			for _ = 1, 8 do
				local q = list[R:NextInteger(1, #list)]
				if q and not Place.wet(q[1], q[2]) then
					local score = R:NextNumber(0, 60) + (hunted and ((q[1] - b.x) * (me.x - b.x) + (q[2] - b.z) * (me.z - b.z)) / math.max(1, d) or 0)
					if score > best then best, pick = score, q end
				end
			end
			way, step = pick and Place.way(me.x, me.z, pick[1], pick[2]), 1
		end
		local p = way and way[step]
		if p then
			local dx, dz = p[1] - me.x, p[2] - me.z
			local l = math.sqrt(dx * dx + dz * dz)
			local can = Pace.breathe(wind, dt, hunted or fast, rush > 0)
			local speed = not (hunted or fast) and Pace.walk or not can and Pace.jog or Pace.run + (hunted and rush or 0)
			if l < 1.2 then step += 1 else load.push(me, dx / l, dz / l, now) me.vx, me.vz = dx / l * speed, dz / l * speed me.x += me.vx * dt me.z += me.vz * dt end
			me.speed = speed
		end
	end
	for list, x in { [heard] = h or LONG, [seen] = v or LONG, [chased] = c or LONG } do table.insert(list, x) end
end
local function mid(l) table.sort(l) local never = 0 for _, x in l do if x >= LONG then never += 1 end end return string.format("%.0f s usually (%.0f to %.0f), never %d", l[math.ceil(#l / 2)], l[1], l[#l], never) end
print(string.format("%d games of %d s, running %.0f%%: he is near after %s | in sight after %s | first chase after %s", games, LONG, runs * 100, mid(heard), mid(seen), mid(chased)))
table.sort(peace)
table.sort(runs_)
local function half(l) return #l > 0 and string.format("%.0f s usually (%.0f to %.0f)", l[math.ceil(#l / 2)], l[1], l[#l]) or "never" end
print(string.format("   nothing near for %.0f%% of the time, he is somewhere here for %.0f%%.  %d visits, %.1f chases in ten minutes, caught %d, got away %d", quiet / total * 100, stay / (games * LONG) * 100, visits, chases / total * 600, caught, away))
print(string.format("   from the end of one chase to the next: %s.  A chase you get away from: %s.  Came or went in plain sight %d times", half(peace), half(runs_), plain))
if DARK then print(string.format("   the power is off round you %.0f%% of the time, and %.0f%% of the time he is here", out_ / all_ * 100, both / math.max(1, withhim) * 100)) end
