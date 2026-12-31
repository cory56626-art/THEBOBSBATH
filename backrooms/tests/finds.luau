-- lune run tests/finds.luau : the places to find (PART=1 to 3).
-- 1 you can walk all of it and out again by every way in, there is no spot where he can't get at you, and there is a floor under all of it but the pits.
-- 2 you stand still somewhere in it and he comes.  3 rings round the pile and the courtyard: he must not get stuck
local process = require("@lune/process")
local load = require("./load")
local Place, Finds, Rooms, Brain, Pace, Spots = load("shared/Place"), load("shared/Finds"), load("shared/Rooms"), load("server/Brain"), load("shared/Pace"), load("server/Spots")
local R = { NextNumber = function(_, a, b) return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end }
local part = tonumber(process.env.PART)
local G = Place.grid
local function low(f, x, z) -- how far from the nearest low thing
	local best = math.huge
	for _, b in f.lows do best = math.min(best, math.max(b[1] - x, x - b[3], b[2] - z, z - b[4])) end
	return best
end
-- what he can walk to on his own grid, from a way in
local function his(f)
	local seen, list = {}, {}
	local w = Finds.ways(f)[1]
	local i0, j0 = (w[1] + w[3] * 5) // G.step, (w[2] + w[4] * 5) // G.step
	table.insert(list, { i0, j0 })
	seen[i0 * G.nz + j0 + 1] = true
	for _, s in list do
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local i, j = s[1] + d[1], s[2] + d[2]
			local k, x, z = i * G.nz + j + 1, (i + 0.5) * G.step, (j + 0.5) * G.step
			if not seen[k] and x > f.x - 30 and x < f.x + f.w + 30 and z > f.z - 30 and z < f.z + f.d + 30 and G.free(k) then
				seen[k] = true
				table.insert(list, { i, j })
			end
		end
	end
	return seen
end
if not part or part == 1 then
	for _, f in Finds.list do
		-- a person is 1 stud to each side.  Flood from the first way in
		local S = 0.5
		local nx, nz = f.w / S, f.d / S
		local seen, list = {}, {}
		local function try(i, j)
			local k = i * nz + j
			if i < 0 or j < 0 or i >= nx or j >= nz or seen[k] then return end
			local x, z = f.x + (i + 0.5) * S, f.z + (j + 0.5) * S
			seen[k] = Place.clear(x, z, x, z, 1) and 1 or 2
			if seen[k] == 1 then table.insert(list, { i, j, x, z }) end
		end
		local ways = Finds.ways(f)
		local function at(w) return math.floor((w[1] - w[3] * 2.6 - f.x) / S), math.floor((w[2] - w[4] * 2.6 - f.z) / S) end
		try(at(ways[1]))
		assert(#list == 1, f.name .. ": the first way in is shut")
		local mine = f.name ~= "pits" and his(f) or nil
		local worst, tight = 0, 0
		for _, s in list do
			for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do try(s[1] + d[1], s[2] + d[2]) end
			if mine then
				local c = G.cell(s[3], s[4])
				local d = math.sqrt((((c - 1) // G.nz + 0.5) * G.step - s[3]) ^ 2 + (((c - 1) % G.nz + 0.5) * G.step - s[4]) ^ 2)
				if not mine[c] then d = 99 end
				if d > 3.4 then tight += 1 end
				if d > worst then worst = d if d > 6 then print(string.format("   %s: at %.1f, %.1f he is %.1f away", f.name, s[3] - f.x, s[4] - f.z, d)) end end
			end
		end
		for _, w in ways do
			local i, j = at(w)
			assert(seen[i * nz + j] == 1, f.name .. ": a way in you can't get to from the others")
			-- and out through it into the yellow rooms
			assert(Place.clear(w[1] - w[3] * 2.6, w[2] - w[4] * 2.6, w[1] + w[3] * 1.6, w[2] + w[4] * 1.6, 1), f.name .. ": a way in that is blocked")
		end
		-- wherever the game may put you or him (Place.spot) is one of those spots
		local spots = 0
		for i = f.x // 12, (f.x + f.w) // 12 - 1 do for j = f.z // 12, (f.z + f.d) // 12 - 1 do
			local q = Place.spot(i, j)
			if Place.wet(q[1], q[2]) or Finds.at(q[1], q[2]) ~= f then continue end
			spots += 1
			assert(seen[math.floor((q[1] - f.x) / S) * nz + math.floor((q[2] - f.z) / S)] == 1, string.format("%s: you can wake up at %.1f, %.1f, and that is no place to stand", f.name, q[1] - f.x, q[2] - f.z))
		end end
		-- the floor
		local sheets, holes, n = Finds.floors(f.px, f.pz), 0, 0
		if sheets then
			for x = 0.25, 143.75, 0.5 do for z = 0.25, 143.75, 0.5 do
				local X, Z, on = f.px * 144 + x, f.pz * 144 + z, 0
				for _, q in sheets do if X > q[1] and X < q[3] and Z > q[2] and Z < q[4] then on += 1 end end
				n += 1
				assert(on < 2, string.format("%s: two floors in one spot, %.1f %.1f", f.name, x, z))
				if on == 0 then
					holes += 1
					-- nothing under it: then it is a pit, or something keeps you out
					local pit = false
					for _, q in f.pits or {} do if X > q[1] and X < q[3] and Z > q[2] and Z < q[4] then pit = true end end
					assert(pit or not Place.clear(X, Z, X, Z, 1), string.format("%s: no floor where you can walk, %.1f %.1f", f.name, X - f.x, Z - f.z))
				end
			end end
		end
		print(string.format("%-7s %d ways in, %d spots to stand in; %d where you can wake up; %d where he needs his long arms, the worst %.1f studs from where he can stand; no floor under %d of %d", f.name, #ways, #list, spots, tight, worst, holes, n))
		assert(worst < 6.2, f.name .. ": a spot he can't reach")
	end
	-- the pits: over every one of them you fall, on every bridge you don't, and the door can be reached without falling
	local p = Finds.pits
	assert(#p.pits == 35, "not 35 pits")
	for _, q in p.pits do assert(Finds.fell((q[1] + q[3]) / 2, -15, (q[2] + q[4]) / 2) and not Finds.fell((q[1] + q[3]) / 2, 3, (q[2] + q[4]) / 2), "you don't fall") end
	local function over(x, z) for _, q in p.pits do if x > q[1] and x < q[3] and z > q[2] and z < q[4] then return true end end return false end
	local S, seen, list, door = 0.25, {}, { { p.x + 45, p.z + 80 } }, false
	for _, s in list do
		if Finds.through(s[1], s[2]) then door = true break end
		for _, d in { { S, 0 }, { -S, 0 }, { 0, S }, { 0, -S } } do
			local x, z = s[1] + d[1], s[2] + d[2]
			local k = math.round(x * 4) * 10000 + math.round(z * 4)
			if not seen[k] and not over(x, z) and x > p.x and x < p.x + p.w and z > p.z and z < p.z + p.d and Place.clear(x, z, x, z, 1) then seen[k] = true table.insert(list, { x, z }) end
		end
	end
	assert(door, "nobody can get to the green light")
	assert(not Finds.fell(100, -40, 100), "falling anywhere else is not the pits")
	-- where you come out: on a floor, out of every wall, not in another pit and not in another door
	local u = Finds.green.under
	for _, s in { { x = u[1], z = u[2], name = "under the pits" }, table.unpack(Spots.beyond) } do
		assert(Place.clear(s.x, s.z, s.x, s.z, 1) and not over(s.x, s.z) and not Finds.through(s.x, s.z), s.name .. ": you come out in a wall")
	end
	print(string.format("35 pits, the door can be reached, %d places behind it", #Spots.beyond))
end
if not part or part == 2 then
	math.randomseed(5)
	for _, f in Finds.list do
		if f.name == "pits" then continue end
		local mine = his(f)
		local slow, sum, n = 0, 0, 0
		for k = 1, 24 do
			local x, z
			repeat x, z = f.x + 1 + math.random() * (f.w - 2), f.z + 1 + math.random() * (f.d - 2) until Place.clear(x, z, x, z, 1) and mine[G.cell(x, z)] and (k % 3 == 0 or #f.lows == 0 or low(f, x, z) < 6)
			local hx, hz
			repeat local a, d = math.random() * 6.28, 16 + math.random() * 40 hx, hz = Place.push(x + math.cos(a) * d, z + math.sin(a) * d, 1.8) until Place.clear(hx, hz, x, z) and mine[G.cell(hx, hz)] and Place.clear(hx, hz, hx, hz, 1.5)
			local b = Brain.new(hx, hz, Brain.toward(x - hx, z - hz), 0, R)
			local _, far = Place.way(hx, hz, x, z)
			local me, got = { id = 1, x = x, z = z, vx = 0, vz = 0, speed = Pace.run }, nil
			for i = 1, 30 * 25 do
				b:update(i / 30, { me })
				if b.mode == "catch" then got = i / 30 break end
			end
			if not got then print(string.format("  %s: NOT CAUGHT standing at %.1f, %.1f: he is at %.1f, %.1f, %s", f.name, x - f.x, z - f.z, b.x - f.x, b.z - f.z, b.mode)) end
			assert(got, "he can't get at somebody standing still")
			slow = math.max(slow, got - far / 25) sum += got - far / 25 n += 1
		end
		print(string.format("%-7s %d people stood still in it, he got all of them; %.1f s longer than walking there takes, %.1f at most", f.name, n, sum / n, slow))
	end
end
if not part or part == 3 then
	math.randomseed(8)
	for _, r in { { "heap", 48.2, 50, 11, 11 }, { "court", 34.5, 65, 29, 72 } } do
		local f = Finds[r[1]]
		local cx, cz, rx, rz = f.x + r[2], f.z + r[3], r[4], r[5]
		local times, lost, still = {}, 0, 0
		for k = 1, 8 do
			local way = k % 2 == 0 and 1 or -1
			local a = math.random() * 6.28
			local function on(t) return Place.push(cx + math.clamp(math.cos(t) * 1.5, -1, 1) * rx, cz + math.clamp(math.sin(t) * 1.5, -1, 1) * rz, 1) end
			local me = { id = 1, speed = Pace.run }
			me.x, me.z = on(a)
			local hx, hz = on(a - way * 1.0)
			hx, hz = Place.push(hx, hz, 1.8)
			local b = Brain.new(hx, hz, Brain.toward(me.x - hx, me.z - hz), 0, R)
			local got, lx, lz, stuck = nil, hx, hz, 0
			for i = 1, 30 * 30 do
				local now = i / 30
				b:update(now, { me })
				if b.mode == "catch" then got = now break end
				if b.mode == "run" and (b.x - lx) ^ 2 + (b.z - lz) ^ 2 < 0.0004 then stuck += 1 still = math.max(still, stuck) else stuck = 0 end
				lx, lz = b.x, b.z
				a += way * Pace.run / 30 / math.sqrt((math.sin(a) * rx) ^ 2 + (math.cos(a) * rz) ^ 2 + 40)
				local tx, tz = on(a)
				local dx, dz = tx - me.x, tz - me.z
				local l = math.max(0.01, math.sqrt(dx * dx + dz * dz))
				local v = math.min(Pace.run, l * 30)
				me.vx, me.vz = dx / l * v, dz / l * v
				me.x, me.z = Place.push(me.x + me.vx / 30, me.z + me.vz / 30, 1)
			end
			if got then table.insert(times, got) else lost += 1 end
		end
		table.sort(times)
		print(string.format("rings round the %s: he got you %d of 8 times, after %.1f s usually; he stood still %.1f s at most while running", r[1], #times, times[#times // 2 + 1] or -1, still / 30))
		assert(still < 45, "he gets stuck")
	end
end
