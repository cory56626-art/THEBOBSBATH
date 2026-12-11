-- Local tests without Roblox: the level, line of sight, paths, the body, the belief map and the habits.
--   LUAU=/path/to/luau tests/run.sh
local C = require("../src/ReplicatedStorage/PacerConfig")
local Level = require("../src/ReplicatedStorage/Level")
local Grid = require("../src/ReplicatedStorage/Grid")
local Nav = require("../src/ReplicatedStorage/Nav")
local Body = require("../src/ServerScriptService/Body")
local Belief = require("../src/ServerScriptService/Belief")
local Habits = require("../src/ServerScriptService/Habits")

local fails = 0
local function check(c: any, msg: string)
	if not c then
		fails += 1
		print("FAIL: " .. msg)
	end
end

local t0 = os.clock()
local data = Level.generate(C.SEED, C)
local data2 = Level.generate(C.SEED, C)
print(("level %dx%d cells (%d studs), generated in %.0f ms"):format(data.W, data.H, data.W * C.CELL,
	(os.clock() - t0) * 1000))
local same = true
for i = 1, #data.tiles do
	if data.tiles[i] ~= data2.tiles[i] then
		same = false
	end
end
check(same, "the same seed gives the same level")

local g = Grid.new(data)
local nav = Nav.new(g)
local kinds = {}
for _, r in data.rooms do
	kinds[r.kind] = (kinds[r.kind] or 0) + 1
end
local ks = {}
for k, n in kinds do
	table.insert(ks, k .. "=" .. n)
end
table.sort(ks)
print(("floor cells %d, cabinets %d, lights %d, spawns %d, rooms: %s"):format(#g.floors, #data.cabinets,
	#data.lights, #data.spawns, table.concat(ks, " ")))
check(#g.floors > 2500, "enough floor")
check(#data.cabinets >= 25, "enough cabinets to hide in")

-- every floor cell reachable from every other (flood from the first)
local field = nav:field(g:centerIdx(g.floors[1]))
local unreached = 0
for _, i in g.floors do
	if not field[i] then
		unreached += 1
	end
end
check(unreached == 0, "every floor cell is reachable (" .. unreached .. " not)")
for _, cab in data.cabinets do
	check(g:walkableIdx(cab.front), "cabinet has a floor cell in front")
	check(field[cab.idx] ~= nil, "cabinet reachable")
end

-- line of sight: blocked by a wall between neighbours, clear down an open row
local blocked = 0
for _, i in g.floors do
	local x, z = g:xz(i)
	if g:walkable(x + 2, z) and not g:walkable(x + 1, z) then
		local ax, az = g:center(x, z)
		local bx, bz = g:center(x + 2, z)
		check(not g:los(ax, az, bx, bz), "wall blocks sight")
		blocked += 1
	end
end
check(blocked > 50, "found walls to test")
local ax, az = g:centerIdx(g.floors[1])
check(g:los(ax, az, ax + 0.5, az + 0.5), "sight within a cell")

-- paths: random pairs all connect, and the smoothed path never cuts through a wall
local seed = 7
local function rnd(n: number): number
	seed = (seed * 1103515245 + 12345) % 2147483648
	return 1 + seed % n
end
local okPaths, t1 = 0, os.clock()
for _ = 1, 60 do
	local a, b = g.floors[rnd(#g.floors)], g.floors[rnd(#g.floors)]
	local sx, sz = g:centerIdx(a)
	local tx, tz = g:centerIdx(b)
	local p = nav:path(sx, sz, tx, tz, { radius = C.RADIUS })
	check(p ~= nil, "path found")
	if p then
		okPaths += 1
		local px, pz = sx, sz
		for _, w in p do
			check(g:los(px, pz, w[1], w[2]), "path segment has line of sight")
			px, pz = w[1], w[2]
		end
	end
end
print(("60 paths in %.0f ms"):format((os.clock() - t1) * 1000))

-- the body: follows a long path to the end without going through walls, at full speed
do
	local a, b = g.floors[1], g.floors[#g.floors]
	local sx, sz = g:centerIdx(a)
	local tx, tz = g:centerIdx(b)
	local body = Body.new(g, nav, C, sx, sz)
	check(body:moveTo(tx, tz), "body path")
	body.want = C.STAGES[4] * C.MPH
	local inWall, steps, slams, top = 0, 0, 0, 0
	while not body.arrived and steps < 20 * 60 do
		local s = body:step(1 / 20)
		if s > 0 then
			slams += 1
		end
		top = math.max(top, body.speed)
		if not g:walkable(g:cellOf(body.x, body.z)) then
			inWall += 1
		end
		steps += 1
	end
	print(("body: crossed the level in %.1f s, top speed %.0f studs/s (%.0f mph), %d slams"):format(steps / 20, top,
		top / C.MPH, slams))
	check(body.arrived, "body arrives")
	check(inWall == 0, "body never inside a wall (" .. inWall .. ")")
	check(top > 40, "body reaches chase speed on straights")
end

-- belief: spreads out, rules out what it sees, and a noise pulls it in
do
	local bel = Belief.new(g)
	local i = g.floors[500]
	bel:seen(i)
	bel:predict(3)
	local n = 0
	for _, v in bel.p do
		if v > 0 then
			n += 1
		end
	end
	check(n > 5, "belief spreads")
	local total = 0
	for _, v in bel.p do
		total += v
	end
	check(math.abs(total - 1) < 1e-6, "belief sums to one")
	bel:reset()
	local x, z = g:centerIdx(g.floors[900])
	bel:heard(x, z, 5)
	local peak, mass = bel:peak(3)
	check(peak ~= nil and mass > 0.6, ("a noise concentrates the belief (mass %.2f)"):format(mass))
	local px, pz = g:centerIdx(peak :: number)
	check(math.abs(px - x) < 12 and math.abs(pz - z) < 12, "the peak is where the noise was")
end

-- habits: saving and loading, and favourite places weigh more
do
	local h = Habits.new()
	local cab = data.cabinets[1]
	h:recordHide(cab.idx, 3)
	h:recordTurn("l")
	h:recordTurn("l")
	local h2 = Habits.new(h:data())
	check(h2:hideCount(cab.idx) == 3, "habits survive a save")
	local w = h2:weights(g)
	check(w[cab.idx] > 5, "a favourite cabinet weighs more")
	local pl, pr = h2:turnOdds()
	check(pl > pr, "turn odds lean left")
	h2:newSession(0.5)
	check(h2:hideCount(cab.idx) == 1.5, "habits fade between sessions")
end

if fails == 0 then
	print("ALL PASSED")
else
	print(fails .. " FAILED")
end
