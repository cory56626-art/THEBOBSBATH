-- lune run tests/familiar.luau [games] [seed] [log] : somebody of so-so skill wanders about, the Familiar comes along, and then it stops pretending.  How near does it stay, when does it
-- turn, how many get away, is it ever where it has no business, and what does it cost
local process = require("@lune/process")
local load = require("./load")
local Place, Familiar, Pace, Tall = load("shared/Place"), load("server/Familiar"), load("shared/Pace"), load("shared/Tall")
local Power, Nooks = load("shared/Power"), load("shared/Nooks")
-- HIDES=0.8: how often you make for a crawl space when it turns (one you could have seen on the way there).  Without it you only run
local HIDES = tonumber(process.env.HIDES or "0")
local hid, vanished, early, outside = 0, 0, 0, {}
local games, seed = tonumber(process.args[1] or "40"), tonumber(process.args[2] or "1")
local function rng(s)
	local function n() s = (s * 1103515245 + 12345) % 2147483648 return s / 2147483648 end
	return { NextNumber = function(_, a, b) return a + (b - a) * n() end, NextInteger = function(_, a, b) return a + math.floor(n() * (b - a + 1)) end }
end
local R = rng(seed * 7919)
local dt = 1 / 30
local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
local out = { turned = 0, caught = 0, away = 0, never = 0, nocome = 0 }
local waits, lasts, gaps, cost, most, calls, bad, waves, tiredAt = {}, {}, {}, 0, 0, 0, 0, 0, 0
local came, where = {}, {}
local worst = ""
local sought = 0
local did, lit, all, still, unseen, stares, left = {}, 0, 0, 0, 0, {}, 0 -- what it does with its time while it is your friend
for g = 1, games do
	local s = load.dry(function() return R:NextInteger(12, Place.squares - 13) end)
	while Familiar.off(s[1], s[2]) do s = load.dry(function() return R:NextInteger(12, Place.squares - 13) end) end
	local me = { id = 1, x = s[1], z = s[2], speed = 0, yaw = 0, torch = false, low = false, wet = false }
	local f = Familiar.new(R)
	if not f:come(0, me, { me }) then out.nocome += 1 continue end
	local way, step, pause, peek, wind, react, fear, met = nil, 1, 0, 0, Pace.fresh(), nil, Pace.calm(), nil
	local done, frozen = nil, false
	for i = 1, 30 * 260 do
		local now = i * dt
		-- you
		local hunted = (f.mode == "turn" or f.mode == "chase") and now - f.since > 0
		if f.mode == "turn" and not react then react = now + 0.45 end
		local flee = react and now > react and hunted
		local rush = Pace.fear(fear, now, f.mode == "chase" or f.mode == "turn")
		local can = Pace.breathe(wind, dt, flee and me.speed > 3, rush > 0)
		local speed = flee and (can and Pace.run + rush or Pace.jog) or Pace.walk
		-- into a crawl space: to the hole, down, and to the far end of it.  And there you stay
		if f.mode == "turn" and not me.plan then
			me.plan = "run"
			if R:NextNumber(0, 1) < HIDES then
				local best, pick = math.huge, nil
				for _, b in Nooks.all do
					local d = b.door_
					local far = math.sqrt((d[1] - me.x) ^ 2 + (d[2] - me.z) ^ 2)
					if far < 90 and far < best then
						-- not past it
						local w, long = Place.way(me.x, me.z, d[1] + d[3] * 2.2, d[2] + d[4] * 2.2)
						if w and long < 110 and ((w[1][1] - me.x) * (f.x - me.x) + (w[1][2] - me.z) * (f.z - me.z)) / math.max(1, math.sqrt((w[1][1] - me.x) ^ 2 + (w[1][2] - me.z) ^ 2)) / math.max(1, math.sqrt((f.x - me.x) ^ 2 + (f.z - me.z) ^ 2)) < 0.5 then best, pick = far, { b, w } end
					end
				end
				if pick then me.plan, me.hole, me.way, me.step = "hide", pick[1], pick[2], 1 end
			end
		end
		if me.plan == "hide" and flee and not me.nook then way, step = me.way, me.step or 1 end
		if flee and (not way or way.calm or step > #way) and me.plan ~= "hide" then
			local best, pick = -math.huge, nil
			local list = Place.around(me.x, me.z, 30, 100)
			for _ = 1, 9 do
				local q = list[R:NextInteger(1, #list)]
				if not q or Familiar.off(q[1], q[2]) then continue end
				local w, long = Place.way(me.x, me.z, q[1], q[2])
				if not w or long > 220 then continue end
				local a = math.atan2(w[1][1] - me.x, w[1][2] - me.z) - math.atan2(f.x - me.x, f.z - me.z)
				local score = long * 0.4 + math.sqrt((q[1] - f.x) ^ 2 + (q[2] - f.z) ^ 2) - 90 * math.max(0, math.cos(a)) + R:NextNumber(0, 25)
				if score > best then best, pick = score, w end
			end
			way, step = pick, 1
		elseif not flee and now > pause and (not way or step > #way) then
			local list = Place.around(me.x, me.z, 20, 90)
			local q = list[R:NextInteger(1, #list)]
			local w = not Familiar.off(q[1], q[2]) and Place.way(me.x, me.z, q[1], q[2]) or nil
			if w then w.calm = true end
			way, step, pause = w, 1, now + (w and 0 or 0.3)
		end
		local p = way and way[step]
		if me.plan == "hide" and flee and (step > #way or me.low_) then
			me.low_ = true
			local b = me.hole.back
			p = { b[1], b[2] }
			speed = Pace.crouch
			me.step = #way + 1
		end
		if f.mode == "stare" and not frozen and math.abs(wrap(math.atan2(-(f.x - me.x), -(f.z - me.z)) - me.yaw)) < 0.7 and now - (f.stared or now) > 0.4 then
			frozen = true
			pause = now + (R:NextNumber(0, 1) < 0.25 and 0 or R:NextNumber(1, 9))
			way = nil
		end
		if p and now > pause then
			local dx, dz = p[1] - me.x, p[2] - me.z
			local d = math.sqrt(dx * dx + dz * dz)
			local go = math.min(d, speed * dt)
			-- now and then you bump into something
			if flee and R:NextNumber(0, 1) < 0.01 then go = 0 end
			if me.low_ then
				if d > 0.05 then me.x += dx / d * go me.z += dz / d * go end
			elseif d < 1 then step += 1 me.step = step if step > #way and way.calm then pause = now + R:NextNumber(0, 4) end
			else me.x += dx / d * go me.z += dz / d * go me.yaw = wrap(me.yaw + wrap(math.atan2(-dx, -dz) - me.yaw) * 0.2) end
			me.speed = go / dt
		else me.speed = 0 end
		-- a look over your shoulder
		if now > peek then peek = now + R:NextNumber(5, 14) end
		if not flee and peek - now < 1.5 then me.yaw = wrap(me.yaw + wrap(math.atan2(-(f.x - me.x), -(f.z - me.z)) - me.yaw) * 0.3) end
		if i % 400 == 0 then me.torch = not me.torch end
		if i % 700 < 60 then me.low = not flee else me.low = false end
		me.nook = Place.nook(me.x, me.z)
		if me.nook then me.low = true end
		-- it
		local was, x, z = f.mode, f.x, f.z
		local c = os.clock()
		me.tired, me.lit = wind.tired, Power.level(me.x, me.z)
		me.vx, me.vz = -math.sin(me.yaw) * me.speed, -math.cos(me.yaw) * me.speed
		local low = f.low
		f:update(now, dt, { me })
		if f.low ~= low then waves += 1 end
		c = os.clock() - c
		cost += c if c > most then most = c worst = string.format("%s, %.2f s into it, blind %.1f", was, now - f.since, now - (f.saw or now)) end calls += 1
		if f.mode == "none" then
			if was == "chase" then vanished += 1 table.insert(outside, f.hid) done = "away" out.away += 1 if not me.nook then bad += 1 print("gone without anybody hiding") end end
			done = done or "never"
			break
		end
		if me.nook and f.shut and not me.counted then me.counted = true hid += 1 end
		if Familiar.off(f.x, f.z) then bad += 1 where["off limits while " .. f.mode] = (where["off limits while " .. f.mode] or 0) + 1 end
		if f.mode ~= "catch" and math.sqrt((f.x - x) ^ 2 + (f.z - z) ^ 2) > 1.4 then bad += 1 print("it jumped", was, f.mode) end
		if not Place.clear(f.x, f.z, f.x, f.z, 0.7) or Place.nook(f.x, f.z) then bad += 1 where["in a wall while " .. f.mode] = (where["in a wall while " .. f.mode] or 0) + 1 end
		local d = math.sqrt((f.x - me.x) ^ 2 + (f.z - me.z) ^ 2)
		if f.met and not met then met = now table.insert(came, now) end
		if f.mode == "here" then
			all += 1
			if f.hunt == 1 and not f.was_ then sought += 1 end
			f.was_ = f.hunt == 1
			did[f.plan] = (did[f.plan] or 0) + 1
			if f.torch then lit += 1 end
			if f.speed < 1 then still += 1 end
			if not Place.clear(f.x, f.z, me.x, me.z) then unseen += 1 end
		end
		if was == "stare" and f.mode == "turn" then table.insert(stares, now - f.stared) if now - f.stared < f.holds then left += 1 end end
		if f.mode == "stare" and was ~= "stare" then f.stared = now end
		if process.args[3] and g == 1 and i % 15 == 0 then print(string.format("%5.1f %-5s %-6s d %3.0f  it %4.1f  you %4.1f  %s %s%s  turned %4.0f", now, f.mode, f.mode == "here" and f.plan or "", d, f.speed, me.speed, f.torch and "LIGHT" or "     ", f.low and "down " or "", Place.clear(f.x, f.z, me.x, me.z) and "" or "(out of sight)", math.deg(f.yaw))) end
		if f.mode == "here" and met and now - met > 5 then
			table.insert(gaps, d)
		end
		if was ~= f.mode then
			if f.mode == "turn" then out.turned += 1 if f.chases == 1 then table.insert(waits, now) end
			elseif f.mode == "leave" and (was == "chase") then done = "away" table.insert(lasts, now - f.since) out.away += 1 break end
		end
		if f.mode == "chase" and d < 3.4 and not me.nook and Place.clear(f.x, f.z, me.x, me.z) then out.caught += 1 done = "caught" break end
	end
	if not done or done == "never" then out.never += 1 end
end
local function mid(t) table.sort(t) return #t > 0 and t[math.ceil(#t / 2)] or 0 end
print(string.format("%d visits: it turned in %d; caught %d, got away %d (%.0f%%); left without turning %d; couldn't come %d", games, out.turned, out.caught, out.away, 100 * out.away / math.max(1, out.away + out.caught), out.never, out.nocome))
print(string.format("says hello after %.0f s, turns after %.0f s (%.0f to %.0f)", mid(came), mid(waits), waits[1] or 0, waits[#waits] or 0))
table.sort(gaps)
print(string.format("how far off it stays: usually %.0f studs, nine times in ten under %.0f; ups and downs %.0f a visit", gaps[#gaps // 2 + 1] or 0, gaps[math.floor(#gaps * 0.9) + 1] or 0, waves / games))
print(string.format("%.3f ms a step, %.1f ms the longest (%s).  where it has no business, or jumps: %d", cost / calls * 1000, most * 1000, worst, bad))
local t = {}
for k, v in did do table.insert(t, string.format("%s %.0f%%", k, 100 * v / all)) end
print(string.format("as your friend: %s.  light on %.0f%%, stands still %.0f%%, out of your sight %.0f%%", table.concat(t, ", "), 100 * lit / all, 100 * still / all, 100 * unseen / all))
print(string.format("it loses you and looks for you %d times", sought))
print(string.format("it stares for %.1f s usually; %d of %d times because you went away", mid(stares), left, #stares))
if hid > 0 then table.sort(outside) print(string.format("%d times in a crawl space; gone from outside it %d times, after %.0f s (%.0f to %.0f)", hid, vanished, outside[#outside // 2 + 1] or 0, outside[1] or 0, outside[#outside] or 0)) end
for k, v in where do print("  " .. k, v) end
if bad > 0 then process.exit(1) end
