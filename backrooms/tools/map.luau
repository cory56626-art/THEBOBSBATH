-- lune run tools/map.luau [OUT.json] : checks the whole place (two ways out of everywhere, nothing you can see further than the game draws) and writes it down for drawing
local fs, process, serde = require("@lune/fs"), require("@lune/process"), require("@lune/serde")
local load = require("../tests/load")
local Rooms, Pools, Street, Finds = load("shared/Rooms"), load("shared/Pools"), load("shared/Street"), load("shared/Finds")
local N, P = Rooms.side, Rooms.pieces
local W = N * P
local t0, worst = os.clock(), 0
for px = 0, P - 1 do for pz = 0, P - 1 do local c = os.clock() Rooms.at(px, pz) worst = math.max(worst, os.clock() - c) end end
print(string.format("laid out in %.0f ms, one piece %.1f ms at most", (os.clock() - t0) * 1000, worst * 1000))
-- edges between squares
local E, adj = {}, {}
for k = 1, W * W do adj[k] = {} end
local function id(i, j) return i * W + j + 1 end
local walls, pillars, lamps, styles, solids, low_, wet = {}, {}, {}, {}, {}, {}, 0
-- into a pool room, or to the pits, is not a way on
local function pits(gi, gj) return Rooms.wet((gi + 0.5) * Rooms.cell, (gj + 0.5) * Rooms.cell) end
local function through(q, gi, gj, hi, hj) return q ~= 1 and (hi >= W or hj >= W or not pits(gi, gj) and not pits(hi, hj)) end
for px = 0, P - 1 do for pz = 0, P - 1 do
	local m = Rooms.at(px, pz)
	styles[m.style] = (styles[m.style] or 0) + 1
	for _, b in m.walls do table.insert(walls, b) end
	for _, b in m.pillars do table.insert(pillars, b) end
	for _, b in m.lamps do table.insert(lamps, b) end
	for _, b in m.low or {} do table.insert(low_, b) end
	for _, b in Street.solids(px, pz) do table.insert(solids, b) end
	local find = Finds.of(px, pz)
	for _, b in find and find.solids or {} do table.insert(solids, b) end
	if m.style == "pool" then
		wet += N * N
		for _, b in Pools.solids(px, pz) do table.insert(solids, b) end
		continue
	end
	for i = 0, N - 1 do for j = 0, N - 1 do
		local gi, gj, k = px * N + i, pz * N + j, i * N + j + 1
		if pits(gi, gj) then wet += 1 end
		if through(m.V[k], gi, gj, gi + 1, gj) then assert(gi < W - 1, "a hole in the outside") table.insert(E, { id(gi, gj), id(gi + 1, gj) }) end
		if through(m.H[k], gi, gj, gi, gj + 1) then assert(gj < W - 1, "a hole in the outside") table.insert(E, { id(gi, gj), id(gi, gj + 1) }) end
	end end
end end
for e, q in E do table.insert(adj[q[1]], { q[2], e }) table.insert(adj[q[2]], { q[1], e }) end
local num, low, n, bridges = {}, {}, 0, 0
do -- the usual search for ways that everything hangs on, without going too deep
	local stack = { { 1, 0, 1 } }
	n = 1 num[1], low[1] = 1, 1
	while #stack > 0 do
		local s = stack[#stack]
		local a = adj[s[1]][s[3]]
		if a then
			s[3] += 1
			if a[2] ~= s[2] then
				if num[a[1]] then low[s[1]] = math.min(low[s[1]], num[a[1]])
				else n += 1 num[a[1]], low[a[1]] = n, n table.insert(stack, { a[1], a[2], 1 }) end
			end
		else
			table.remove(stack)
			local up = stack[#stack]
			if up then low[up[1]] = math.min(low[up[1]], low[s[1]]) if low[s[1]] > num[up[1]] then bridges += 1 end end
		end
	end
end
print(string.format("%d squares, %d can be reached, %d places with only one way out; %d walls, %d pillars", W * W, n, bridges, #walls, #pillars))
local o = {} for k, v in styles do table.insert(o, k .. " " .. v) end print("pieces: " .. table.concat(o, ", "))
assert(n == W * W - wet and bridges == 0, "somebody could be cornered")
-- the pool rooms: every dry and wet square of them can be walked to, from every way in
for _, p in Pools.plans do
	local seen, list, all, doors = {}, {}, 0, 0
	local function walk(x, z) local f = string.char(p.f[x * p.n + z + 1]) return f ~= "#" and f ~= "X" end
	for x = 0, p.n - 1 do for z = 0, p.n - 1 do
		if walk(x, z) then
			all += 1
			if x == 0 or z == 0 or x == p.n - 1 or z == p.n - 1 then
				doors += 1
				assert((x == 0 or x == p.n - 1) and z % 2 == 1 or x % 2 == 1, "a way in that doesn't fit the yellow side")
				if #list == 0 then table.insert(list, { x, z }) seen[x * p.n + z] = true end
			end
		end
	end end
	for _, s in list do for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local x, z = s[1] + d[1], s[2] + d[2]
		if x >= 0 and z >= 0 and x < p.n and z < p.n and walk(x, z) and not seen[x * p.n + z] then seen[x * p.n + z] = true table.insert(list, { x, z }) end
	end end
	print(string.format("pool %s: %d of %d squares can be walked to, %d ways in", p.name, #list, all, doors))
	assert(#list == all, "a pool room nobody can get to")
end
print(#solids .. " floors, ceilings, arches and things standing about")
local function plain(list) -- a box with a name becomes one with its numbers under b
	local out = {}
	for _, w in list do
		if w.kind or w.y then local q = { b = { w[1], w[2], w[3], w[4] } } for k, v in w do if type(k) == "string" then q[k] = v end end table.insert(out, q) else table.insert(out, w) end
	end
	return out
end
walls, pillars, lamps, solids, low_ = plain(walls), plain(pillars), plain(lamps), plain(solids), plain(low_)
if process.args[1] then fs.writeFile(process.args[1], serde.encode("json", { width = Rooms.width, walls = walls, pillars = pillars, low = low_, lamps = lamps, solids = solids, fill = Pools.fill() })) end
