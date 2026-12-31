-- lune run tests/street.luau : the street and the house (PART=1 to 3).
-- 1 everybody gets everywhere, and there is no spot among the things standing about where he can't get at you.  2 you stand still somewhere in it and he comes.
-- 3 rings round the fridges: he must not lose, and must not get stuck
local process = require("@lune/process")
local load = require("./load")
local Place, Street, Rooms, Brain, Pace = load("shared/Place"), load("shared/Street"), load("shared/Rooms"), load("server/Brain"), load("shared/Pace")
local R = { NextNumber = function(_, a, b) return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end }
local part = tonumber(process.env.PART)
local A, Y = Street.area, Street.yard
local function low(x, z) -- how far from the nearest low thing
	local best = math.huge
	for pz = Street.pz, Street.pz + Street.halls do for _, b in Street.low(Street.px, pz) do
		best = math.min(best, math.max(b[1] - x, x - b[3], b[2] - z, z - b[4]))
	end end
	return best
end
-- what he can walk to on his own grid, from the middle of the road.  A free square he can't get to is a trap: he would try for it for ever
local G = Place.grid
local his = {}
do
	local i0, j0 = (A[1] + 72) // G.step, (A[2] + 30) // G.step
	local list = { { i0, j0 } }
	his[i0 * G.nz + j0 + 1] = true
	for _, s in list do
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local i, j = s[1] + d[1], s[2] + d[2]
			local k = i * G.nz + j + 1
			if not his[k] and (i + 0.5) * G.step > A[1] - 24 and (i + 0.5) * G.step < A[3] + 24 and (j + 0.5) * G.step > A[2] - 24 and (j + 0.5) * G.step < Y[4] + 24 and G.free(k) then
				his[k] = true
				table.insert(list, { i, j })
			end
		end
	end
end
if not part or part == 1 then
	local traps = 0
	for pz = Street.pz, Street.pz + Street.halls do for _, b in Street.low(Street.px, pz) do
		for i = (b[1] - 6) // G.step, (b[3] + 6) // G.step do for j = (b[2] - 6) // G.step, (b[4] + 6) // G.step do
			local k = i * G.nz + j + 1
			if G.free(k) and his[k] == nil then his[k] = false traps += 1 print(string.format("  a trap at %.1f, %.1f", (i + 0.5) * G.step - A[1], (j + 0.5) * G.step - A[2])) end
		end end
	end end
	assert(traps == 0, "he would try to get in there for ever")
	-- a person is 1 stud to each side.  Flood from the middle of the road
	local S, x0, z0 = 0.5, A[1], A[2]
	local nx, nz = 144 / S, 432 / S
	local seen, list = {}, {}
	local function try(i, j)
		local k = i * nz + j
		if i < 0 or j < 0 or i >= nx or j >= nz or seen[k] then return end
		local x, z = x0 + (i + 0.5) * S, z0 + (j + 0.5) * S
		seen[k] = Place.clear(x, z, x, z, 1) and 1 or 2
		if seen[k] == 1 then table.insert(list, { i, j, x, z }) end
	end
	try(144, 60)
	assert(#list == 1, "the test starts in a wall")
	local worst, at, n, tight = 0, nil, 0, 0
	for _, s in list do
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do try(s[1] + d[1], s[2] + d[2]) end
		if low(s[3], s[4]) < 6 then
			n += 1
			-- how near can he get?
			local c = Place.grid.cell(s[3], s[4])
			local cx, cz = ((c - 1) // Place.grid.nz + 0.5) * Place.grid.step, ((c - 1) % Place.grid.nz + 0.5) * Place.grid.step
			local d = math.sqrt((cx - s[3]) ^ 2 + (cz - s[4]) ^ 2)
			if not his[c] then d = 99 end
			if d > 3.4 then tight += 1 end
			if d > worst then worst, at = d, s end
		end
	end
	print(string.format("%d spots to stand in, %d of them beside something; %d where he needs his long arms, the worst %.1f studs from where he can stand (%.0f, %.0f from the corner)", #list, n, tight, worst, at[3] - x0, at[4] - z0))
	assert(worst < 6.2, "a spot he can't reach")
	for _, w in Street.doors do
		local x, z = w[1] + w[3] * 4, w[2] + w[4] * 4
		local way, far = Place.way(x, z, Street.pillar[1] - 9, Street.pillar[2] - 60)
		assert(way and far < 700, "a way in that leads nowhere")
	end
	-- through the house door and out behind it
	assert(Place.way(Y[1] + 16.2, Y[2] + 50, Y[1] + 16.2, Y[2] + 66), "he can't go into the house")
	local _, d = Place.way(Y[1] + 16.2, Y[2] + 50, Y[1] + 16.2, Y[2] + 66)
	print(string.format("%d ways in; from the lawn through the door of the house: %.0f studs", #Street.doors, d))
	assert(d < 24, "not through the door")
end
if not part or part == 2 then
	math.randomseed(3)
	local slow, sum, n = 0, 0, 0
	for k = 1, 60 do
		local x, z
		repeat
			local f = math.random()
			if f < 0.6 then x, z = A[1] + 72 + (math.random() - 0.5) * 40, A[2] + 112 + (math.random() - 0.5) * 48 else x, z = A[1] + 4 + math.random() * 136, A[2] + 4 + math.random() * 336 end
		until Place.clear(x, z, x, z, 1) and his[G.cell(x, z)] and low(x, z) < (k % 4 == 0 and 60 or 5)
		local hx, hz
		repeat local a, d = math.random() * 6.28, 30 + math.random() * 50 hx, hz = Place.push(x + math.cos(a) * d, z + math.sin(a) * d, 1.8) until Place.clear(hx, hz, x, z) and not Place.wet(hx, hz)
		local b = Brain.new(hx, hz, Brain.toward(x - hx, z - hz), 0, R)
		local me, got, far = { id = 1, x = x, z = z, vx = 0, vz = 0, speed = Pace.run }, nil, math.sqrt((hx - x) ^ 2 + (hz - z) ^ 2)
		for i = 1, 30 * 20 do
			b:update(i / 30, { me })
			if b.mode == "catch" then got = i / 30 break end
		end
		if not got then print(string.format("  NOT CAUGHT standing at %.1f, %.1f: he is %.1f off, %s", x - A[1], z - A[2], math.sqrt((b.x - x) ^ 2 + (b.z - z) ^ 2), b.mode)) end
		assert(got, "he can't get at somebody standing still")
		slow = math.max(slow, got - far / 25) sum += got - far / 25 n += 1
	end
	print(string.format("%d people stood still in it, he got all of them; %.1f s longer than the straight line takes, %.1f at most", n, sum / n, slow))
end
if not part or part == 3 then
	math.randomseed(8)
	local times, lost = {}, 0
	for k = 1, 24 do
		-- round the heap, or round a few black boxes
		local cx, cz = A[1] + 72 - 2, A[2] + 112
		local rad, way = 24, k % 2 == 0 and 1 or -1
		if k > 16 then cx, cz, rad = A[1] + 72 + 32, A[2] + 162, 11 end
		local a = math.random() * 6.28
		local me = { id = 1, speed = Pace.run }
		me.x, me.z = Place.push(cx + math.cos(a) * rad, cz + math.sin(a) * rad, 1)
		local h = a - way * 1.1
		local hx, hz = Place.push(cx + math.cos(h) * (rad + 6), cz + math.sin(h) * (rad + 6), 1.8)
		local b = Brain.new(hx, hz, Brain.toward(me.x - hx, me.z - hz), 0, R)
		local got
		for i = 1, 30 * 30 do
			local now = i / 30
			b:update(now, { me })
			if b.mode == "catch" then got = now break end
			-- you run on, away from whichever side he comes from
			local mine, his = math.atan2(me.z - cz, me.x - cx), math.atan2(b.z - cz, b.x - cx)
			local d = (his - mine + math.pi) % (2 * math.pi) - math.pi
			local to = mine - math.sign(d) * 0.35
			local tx, tz = cx + math.cos(to) * rad, cz + math.sin(to) * rad
			local dx, dz = tx - me.x, tz - me.z
			local l = math.max(0.01, math.sqrt(dx * dx + dz * dz))
			me.vx, me.vz = dx / l * Pace.run, dz / l * Pace.run
			me.x, me.z = Place.push(me.x + me.vx / 30, me.z + me.vz / 30, 1)
		end
		if got then table.insert(times, got) else lost += 1 end
	end
	table.sort(times)
	print(string.format("rings round the fridges and the black boxes: he got you %d of 24 times, after %.1f s usually, %.1f at most", #times, times[#times // 2 + 1] or -1, times[#times] or -1))
	assert(lost == 0, "you can beat him by running round the fridges")
end
