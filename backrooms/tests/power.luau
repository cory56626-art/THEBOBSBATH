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
-- hours of it, with Remainder coming by now and then.  Together: they walk about as one group; if not, everybody is somewhere else
local function rng(s) local function r() s = (s * 1103515245 + 12345) % 2147483648 return s / 2147483648 end return { NextNumber = function(_, a, b) return a + (b - a) * r() end, NextInteger = function(_, a, b) return math.floor(a + (b - a + 1) * r()) end } end
local R = rng(5)
local function hours(many, together, long)
	for k = 1, Power.count do if Power.out(k) then Power.set(k, true, 0) end end
	local sw, people = Switch.new(R, 0), {}
	local function near(p) local list = Place.around(p.x, p.z, 50, 170) local s = list[R:NextInteger(1, #list)] return s[1], s[2] end
	for i = 1, many do local p = { id = i, x = 700, z = 1200 } for _ = 1, together and 0 or 9 * i do p.x, p.z = near(p) end people[i] = p end
	local r = { off = 0, times = 0, all = 0, longest = 0, pool = false, news = 0, kinds = {} }
	local was, since, due, visits = {}, {}, {}, 0
	for i = 1, long * 2 do
		local now = i / 2
		if i % 40 == 0 then
			if together then
				local x, z = near(people[1])
				for _, p in people do p.x, p.z = x + R:NextNumber(-8, 8), z + R:NextNumber(-8, 8) end
			else for _, p in people do p.x, p.z = near(p) end end
		end
		-- he comes for one of them, two to four minutes after the last time (Roam)
		for _, p in people do due[p.id] = due[p.id] or now + R:NextNumber(150, 240) end
		sw:step(now, people)
		for _, p in people do
			if now > due[p.id] then
				visits += 1
				sw:before(p, now)
				for _, q in people do if q == p or together then due[q.id] = now + 80 + R:NextNumber(130, 210) end end
			end
		end
		local out = 0
		for k = 1, 100 do
			if Power.out(k) then
				out += 1
				since[k] = since[k] or now
				r.longest = math.max(r.longest, now - since[k])
				if Power.always(k) or Power.never(k) then r.pool = true end
			else since[k] = nil end
		end
		if out > 60 and not was.all then r.all += 1 end
		was.all = out > 60
		for q, p in people do
			local o = Power.out(Power.at(p.x, p.z))
			if o then r.off += 0.5 if not was[q] then r.times += 1 end end
			was[q] = o
		end
	end
	r.news, r.part, r.times = #sw.news, r.off / many / long, r.times / many
	r.visits = visits
	return r
end
local SESSION = 43 * 60 -- the user and their brother on 1 January: 28 of them, "a little excessive"
for _, t in { { 1, true }, { 2, true }, { 6, true }, { 2, false }, { 3, false } } do
	local r = hours(t[1], t[2], SESSION * 8)
	local times, news = r.times / 8, r.news / 8
	check(r.longest < 130 and not r.pool and r.part > 0.1 and r.part < 0.35, "%d people%s: off where they are %.0f%% of the time, never longer than %.0f s, never in the pool rooms", t[1], t[2] and " together" or ", each on their own", r.part * 100, r.longest)
	if t[2] then check(news > 8 and news < 15, "   43 minutes: it fails %.1f times (it was 28 for two), he comes %.1f times, and the whole building goes %.1f times", news, r.visits / 8, r.all / 8) else check(times < 16, "   43 minutes: dark round each of them %.1f times", times) end
end
-- the breaker
local k = Power.at(700, 700)
while not Power.box(k) do k += 1 end
local b = Power.box(k)
local sw = Switch.new(R, 0) sw:off(k, 20000, 20100) check(Power.out(k), "off")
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
