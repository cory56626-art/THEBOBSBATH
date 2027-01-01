-- lune run tests/antics.luau [log] : the Familiar with somebody who goes along with it, and stops now and then.  Does it go on exploring and look round for them, wait when they stop and come up
-- to them, and does everything else happen (Antics) that people do without thinking?
local process = require("@lune/process")
local load = require("./load")
local Place, Familiar, Pace, Power, Nooks = load("shared/Place"), load("server/Familiar"), load("shared/Pace"), load("shared/Power"), load("shared/Nooks")
local function rng(s)
	local function n() s = (s * 1103515245 + 12345) % 2147483648 return s / 2147483648 end
	return { NextNumber = function(_, a, b) return a + (b - a) * n() end, NextInteger = function(_, a, b) return a + math.floor(n() * (b - a + 1)) end }
end
local R, dt = rng(tonumber(process.env.SEED or "4") * 7919), 1 / 30
local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
Familiar.PATIENCE = { 150, 160 }
local n = { bump = 0, freeze = 0, wiggle = 0, point = 0, pocket = 0, lost = 0, start = 0, lead = 0, wait = 0, back = 0, came = 0, look = 0, turned = 0, far = 0, run = 0 }
local all, bad, leads, jumps = 0, 0, 0, 0
local pushes, worst = 0, 0
for g = 1, 12 do
	local s = load.dry(function() return R:NextInteger(14, 90) end)
	while Familiar.off(s[1], s[2]) do s = load.dry(function() return R:NextInteger(14, 90) end) end
	local me = { id = 1, x = s[1], z = s[2], speed = 0, yaw = 0, torch = true, low = false, wet = false, tired = 0 }
	local f = Familiar.new(R)
	if not f:come(0, me, { me }) then continue end
	local way, step, stops, still, seenWait, waitAt = nil, 1, 20 + R:NextNumber(0, 10), 0, false, 0
	local was = {}
	for i = 1, 30 * 150 do
		local now = i * dt
		-- you: after it wherever it goes, and every so often you just stop
		if now > stops then still = now + R:NextNumber(5, 12) stops = now + R:NextNumber(24, 40) end
		local d = math.sqrt((f.x - me.x) ^ 2 + (f.z - me.z) ^ 2)
		if i % 9 == 0 then way, step = d > 7 and now > still and Place.way(me.x, me.z, f.x, f.z) or nil, 1 end
		me.speed, me.vx, me.vz = 0, 0, 0
		local p = way and way[step]
		if p then
			local dx, dz = p[1] - me.x, p[2] - me.z
			local l = math.sqrt(dx * dx + dz * dz)
			if l < 1 then step += 1 else
				local v = d > 18 and Pace.run or Pace.walk
				me.x += dx / l * v * dt me.z += dz / l * v * dt
				me.speed, me.vx, me.vz = v, dx / l * v, dz / l * v
				me.yaw = math.atan2(-dx, -dz)
			end
		else me.yaw = wrap(me.yaw + wrap(math.atan2(-(f.x - me.x), -(f.z - me.z)) - me.yaw) * 0.1) end
		me.lit = Power.level(me.x, me.z)
		if g % 3 == 0 and i == 30 * 60 then Power.set(Power.at(f.x, f.z), false, now) end
		if g % 3 == 0 and i == 30 * 90 then for k = 1, Power.count do if Power.out(k) then Power.set(k, true, now) end end end
		local x, z, yaw = f.x, f.z, f.yaw
		f:update(now, dt, { me })
		if f.mode ~= "here" then break end
		all += 1
		if math.sqrt((f.x - x) ^ 2 + (f.z - z) ^ 2) > 1.4 then jumps += 1 end
		if not Place.clear(f.x, f.z, f.x, f.z, 0.7) or Place.nook(f.x, f.z) then bad += 1 end
		local is = { bump = now < f.ahead, freeze = now < f.idle, wiggle = #f.taps > 0, point = f.sweep ~= nil, pocket = f.plan == "dead" and f.trip == "oh",
			lost = f.plan == "with" and f.hunt >= 2 and f.hunt <= 4, start = now < f.shock, lead = f.plan == "lead", wait = f.plan == "lead" and f.trip == "wait", back = f.plan == "lead" and f.trip == "go" and f.glances, look = f.plan == "lead" and f.trip == "see" }
		for k, v in is do if v and not was[k] then n[k] += 1 end end
		if is.lead then leads += 1 end
		-- you stood still, it waited, and then it is with you
		if is.wait and not was.wait then seenWait, waitAt = true, now end
		if seenWait and f.plan == "with" and d < 9 then n.came += 1 seenWait = false end
		if seenWait and f.plan == "lead" and f.trip == "go" then n.run += 1 seenWait = false end
		if process.args[1] and g == tonumber(process.args[1]) and i % 12 == 0 then
			local t = {} for k, v in is do if v then table.insert(t, k) end end table.sort(t)
			print(string.format("%5.1f %-5s %-5s d %3.0f it %4.1f you %4.1f %s%s yaw %4.0f to you %4.0f %s", now, f.plan, f.trip, d, f.speed, me.speed, f.torch and "L" or ".", f.low and "v" or " ", math.deg(f.yaw), math.deg(wrap(math.atan2(-(me.x - f.x), -(me.z - f.z)))), table.concat(t, " ")))
		end
		was = is
		-- nobody runs on the spot against somebody
		if f.speed > 8 and math.sqrt((f.x - x) ^ 2 + (f.z - z) ^ 2) < f.speed * dt * 0.25 then pushes += 1 if pushes * dt > worst then worst = pushes * dt end if process.env.DBG and math.abs(pushes * dt - 1.7) < 0.02 then print(string.format('STUCK game %d t %.1f plan %s/%s speed %.1f at %.1f %.1f you %.1f %.1f dir %.0f ahead %s shoved %.2f way %s step %s tail %s', g, now, f.plan, f.trip, f.speed, f.x, f.z, me.x, me.z, math.deg(f.dir), tostring(now < f.ahead), f.shoved, f.way and #f.way or '-', f.step, tostring(f.tail))) local q = f.way and f.way[f.step] if q then print('   next', q[1], q[2]) end end else pushes = 0 end
	end
end
local t = {} for k, v in n do table.insert(t, k .. " " .. v) end table.sort(t)
if worst > 1.6 then bad += 1 end
print(string.format("longest it runs on the spot against something: %.1f s", worst))
print(string.format("%.0f s with it: %s; exploring with you %.0f%% of the time; in a wall %d, jumps %d", all * dt, table.concat(t, ", "), 100 * leads / all, bad, jumps))
for _, k in { "bump", "freeze", "wiggle", "point", "pocket", "start", "lead", "wait", "back", "came", "look", "run" } do if n[k] == 0 then bad += 1 print("never: " .. k) end end
print(bad + jumps == 0 and "all right" or "WRONG")
if bad + jumps > 0 then process.exit(1) end
