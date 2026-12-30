-- lune run tests/prints.luau : wet footprints.  Who leaves them, how many, and does he follow them?
local load = require("./load")
local Place, Brain, Ways, Pools, Wet, Rooms = load("shared/Place"), load("server/Brain"), load("server/Ways"), load("shared/Pools"), load("shared/Wet"), load("shared/Rooms")
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function rng(s) local function n() s = (s * 1103515245 + 12345) % 2147483648 return s / 2147483648 end return { NextNumber = function(_, a, b) return a + (b - a) * n() end, NextInteger = function(_, a, b) return a + math.floor(n() * (b - a + 1)) end } end
-- out of the water, so long on the dry tiles, then away over the carpet
local function leave(dry)
	local f, list = Wet.new(), {}
	Wet.step(f, 0, 1 / 60, 0, 0, -2.7)
	for i = 1, dry * 60 do Wet.step(f, i / 60, 1 / 60, 0, 0, 0) end
	for i = 1, 60 * 12 do local p = Wet.step(f, dry + i / 60, 1 / 60, i * 23 / 60, 0, nil) if p then table.insert(list, p) end end
	return list, dry + 12
end
local l, now = leave(1)
check(#l >= 20 and #l <= 26, "straight out of the water: %d prints, the last one %.0f studs away", #l, l[#l].x)
check(l[1].wet > l[#l].wet and l[1].side ~= l[2].side and math.abs(l[1].z + l[2].z) < 0.01 and l[1].z ~= 0, "left and right, each fainter: %.2f to %.2f", l[1].wet, l[#l].wet)
check(Wet.shows(l[1], l[1].t + 5) > 0.7 and Wet.shows(l[1], l[1].t + Wet.LASTS + 0.1) == 0, "gone after %d s", Wet.LASTS)
check(#leave(14) == 0, "dry feet leave nothing")
local half = #leave(6) check(half > 6 and half < 18, "half dry: %d", half)
local f = Wet.new() check(Wet.step(f, 0, 1, 50, 50, nil) == nil and Wet.step(f, 1, 1, 90, 50, nil) == nil, "never been in the water: nothing")
Wet.step(f, 2, 1, 90, 50, -1.5) check(Wet.step(f, 3, 1, 500, 50, nil) == nil and Wet.step(f, 4, 1, 510, 50, nil) == nil, "put somewhere else: nothing on the way")

-- the same games twice: somebody comes out of a pool room and walks off round some corners while he is somewhere near.  Does he see them within 40 s?
local found, followed, n = { 0, 0 }, 0, tonumber(require("@lune/process").env.N or "36")
local cost, most = 0, 0
for g = 1, n do
	local R = rng(g * 31 + 5)
	local w = Pools.ways[R:NextInteger(1, #Pools.ways)]
	local ox, oz = w[1] + w[3] * 4, w[2] + w[4] * 4
	local there = Place.around(ox, oz, 90, 150)
	local to = there[R:NextInteger(1, #there)]
	local path = Place.way(ox, oz, to[1], to[2]) or {}
	if #path < 2 then continue end
	local near = Place.around(ox, oz, 26, 60)
	local s for _ = 1, 40 do s = near[R:NextInteger(1, #near)] if not Place.clear(s[1], s[2], ox, oz) then break end end
	for with = 1, 2 do
		local r = rng(g * 77 + 1)
		local b = Brain.new(s[1], s[2], 0, 0, r)
		b.mode, b.count = "walk", 2
		while not Ways.warm(b.x, b.z, 1) do end
		local feet, prints = Wet.new(), {}
		feet.wet, feet.x, feet.z = 1, ox, oz
		b.prints = with == 1 and prints or nil
		local me, i, saw = { id = 1, x = ox, z = oz, speed = 12 }, 1, false
		b.wait = 1e9
		local away = 0
		for k = 1, 30 * 44 do
			local t = k / 30
			local p = path[i]
			if p then
				local dx, dz = p[1] - me.x, p[2] - me.z
				local d = math.sqrt(dx * dx + dz * dz)
				if d < 0.6 then i += 1 else me.x += dx / d * 0.4 me.z += dz / d * 0.4 me.vx, me.vz = dx / d * 12, dz / d * 12 end
			else me.vx, me.vz = 0, 0 end
			local q = Wet.step(feet, t, 1 / 30, me.x, me.z, nil)
			if q then table.insert(prints, q) end
			local c = os.clock()
			b:update(t, t > 7 and { me } or {}) -- he is looking the other way for the first seconds
			c = os.clock() - c cost += c most = math.max(most, c)
			if b.why:find("footprints") and with == 1 and not saw and not b.told then b.told = true followed += 1 end
			if b.mode == "run" then found[with] += 1 break end
			saw = b.mode == "run"
		end
	end
end
print(string.format("%d times: with footprints he finds you %d times, without %d; he followed them %d times.  %.2f ms at most", n, found[1], found[2], followed, most * 1000))
check(followed > n * 0.25 and found[1] > found[2], "he uses them")
print("wrong " .. bad)
