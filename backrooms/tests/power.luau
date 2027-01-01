-- lune run tests/power.luau : how dark is it where, where the breaker boxes hang, hours of blackouts, and how far off he sees you in the dark
local load = require("./load")
local Power, Rooms, Place, Finds = load("shared/Power"), load("shared/Rooms"), load("shared/Place"), load("shared/Finds")
local Switch, Brain = load("server/Switch"), load("server/Brain")
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local dead, lit, n, none = 0, 0, 0, {}
for k = 1, Power.count do
	local i, j = (k - 1) // 10, (k - 1) % 10
	if Power.never(k) then dead += 1 end
	local b = Power.box(k)
	if b then
		local front = Place.clear(b.x + b.nx * 1.6, b.z + b.nz * 1.6, b.x + b.nx * 4, b.z + b.nz * 4, 1.4)
		local wall = not Place.clear(b.x + b.nx * 0.5, b.z + b.nz * 0.5, b.x - b.nx * 0.9, b.z - b.nz * 0.9)
		-- and the wall is there behind the whole box
		local wide = not Place.clear(b.x + b.nx * 0.5 + b.nz * 0.8, b.z + b.nz * 0.5 + b.nx * 0.8, b.x - b.nx * 0.9 + b.nz * 0.8, b.z - b.nz * 0.9 + b.nx * 0.8) and not Place.clear(b.x + b.nx * 0.5 - b.nz * 0.8, b.z + b.nz * 0.5 - b.nx * 0.8, b.x - b.nx * 0.9 - b.nz * 0.8, b.z - b.nz * 0.9 - b.nx * 0.8)
		if not front or not wall or not wide or Power.at(b.x + b.nx, b.z + b.nz) ~= k then check(false, "the box of %d,%d: room in front %s, on a wall %s %s", i, j, tostring(front), tostring(wall), tostring(wide)) end
	elseif not Power.always(k) and not Power.never(k) then table.insert(none, i .. "," .. j) end
	for _, l in Rooms.at(i, j).lamps do n += 1 if l[3] > 0 then lit += 1 end end
end
check(dead > 3 and dead < 15 and #none <= 2, "%d pieces never have power; no breaker box in %s (the street has the one of the house)", dead, table.concat(none, " "))
local h, c = {}, os.clock()
math.randomseed(1)
for _ = 1, 4000 do local v = Power.level(math.random() * 1440, math.random() * 1440) local q = v < 0.05 and 1 or v < 0.7 and 2 or 3 h[q] = (h[q] or 0) + 1 end
check(h[1] > 700 and h[1] < 1300 and h[3] > 1700, "dark in %.0f%% of the place, half dark in %.0f%%, light in %.0f%% (%d%% of the lamps work); asking costs %.3f ms", h[1] / 40, h[2] / 40, h[3] / 40, lit / n * 100, (os.clock() - c) / 4)
-- three hours with three people in it
local function rng(s) local function r() s = (s * 1103515245 + 12345) % 2147483648 return s / 2147483648 end return { NextNumber = function(_, a, b) return a + (b - a) * r() end, NextInteger = function(_, a, b) return a + math.floor(r() * (b - a + 1)) end } end
local R = rng(5)
local sw = Switch.new(R, 0)
local people = { { id = 1, x = 700, z = 1200 }, { id = 2, x = 900, z = 300 }, { id = 3, x = 200, z = 200 } }
local off, times, all, was, longest, since, pool = { 0, 0, 0 }, { 0, 0, 0 }, 0, {}, 0, {}, false
for i = 1, 3 * 3600 * 2 do
	local now = i / 2
	if i % 40 == 0 then for _, p in people do local list = Place.around(p.x, p.z, 50, 170) local s = list[R:NextInteger(1, #list)] p.x, p.z = s[1], s[2] end end
	sw:step(now, people)
	local out = 0
	for k = 1, 100 do
		if Power.out(k) then
			out += 1
			since[k] = since[k] or now
			longest = math.max(longest, now - since[k])
			if Power.always(k) or Power.never(k) then pool = true end
		else since[k] = nil end
	end
	if out > 60 and not was.all then all += 1 end
	was.all = out > 60
	for q, p in people do
		local o = Power.out(Power.at(p.x, p.z))
		if o then off[q] += 0.5 if not was[q] then times[q] += 1 end end
		was[q] = o
	end
end
local sum, part = times[1] + times[2] + times[3], (off[1] + off[2] + off[3]) / (9 * 3600)
check(part > 0.12 and part < 0.4, "the lights are off where somebody is %.0f%% of the time, %.1f times in ten minutes", part * 100, sum / 54)
check(all >= 5 and all <= 14, "everywhere at once: %d times in three hours", all)
check(longest < 130, "never longer than %.0f s in a row", longest)
check(not pool, "never in the pool rooms")
-- the breaker
local k = Power.at(700, 700)
while not Power.box(k) do k += 1 end
local b = Power.box(k)
sw:off(k, 20000, 20100) check(Power.out(k), "off")
check(sw:fix(k, 20005) and not Power.out(k), "somebody throws the breaker: on")
check(not sw:off(k, 20020, 20100) and not Power.out(k), "and it holds for a while")
check(not sw:fix(k, 20021), "nothing to do for somebody who tries again")
local text = Power.text() sw:off(k, 21000, 21100) local dark = Power.text() Power.read(text, 21001) check(not Power.out(k), "the line of text says all of it") Power.read(dark, 21002) check(Power.out(k), "both ways") Power.read(text, 21003)
check(Power.glow(k, 0.5, 21003.1) == 0 and Power.glow(k, 0.5, 21006) == 1, "a lamp takes a moment to come back")
-- how far off he sees somebody down a long straight way
local at for i = 14, 100 do for j = 40, 100 do local s = Place.spot(i, j) if not at and not Place.wet(s[1], s[2]) and Place.clear(s[1], s[2], s[1], s[2] - 150) and not Place.wet(s[1], s[2] - 150) then at = s end end end
local him = Brain.new(at[1], at[2], 0, 0, R)
him.mode = "halt"
local function far(lit_, torch, run)
	him.mode, him.who = run and "run" or "halt", run and 1 or 0
	local best = 0
	for d = 2, 150 do
		him.since = -50 -- looking round: try every way his head points
		for t = 0, 60 do if him:sees({ id = 1, x = at[1], z = at[2] - d, speed = 0, lit = lit_, torch = torch }, t * 0.1) then best = d break end end
	end
	return best
end
local a, b_, c_, d_, e_ = far(1), far(0), far(0, true), far(0, false, true), far(0.3)
check(a == 150 and c_ == 150, "in the light he sees you from as far as the way goes (%d), and your flashlight in the dark too (%d)", a, c_)
check(b_ >= 12 and b_ <= 18, "in the dark from %d studs", b_)
check(d_ > b_ and d_ <= 34, "while he is after you from %d", d_)
check(e_ > b_ and e_ < 120, "where it is half dark from %d", e_)
print(bad == 0 and "all right" or bad .. " WRONG")
if bad > 0 then require("@lune/process").exit(1) end
