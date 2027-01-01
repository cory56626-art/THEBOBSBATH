-- lune run tests/locked.luau : the locked doors.  How many there are, that there are two ways out of everything without them, and that nothing ever means to go through one
local load = require("./load")
local Rooms, Place, Doors, Office = load("shared/Rooms"), load("shared/Place"), load("shared/Doors"), load("shared/Office")
local Ways = load("server/Ways")
local wrong = 0
local function check(ok, ...) local s = string.format(...) if ok then print("ok     " .. s) else wrong += 1 print("WRONG  " .. s) end end
local all, locked, office, most = 0, {}, 0, 0
for px = 0, Rooms.pieces - 1 do for pz = 0, Rooms.pieces - 1 do
	local n = 0
	for _, b in Rooms.at(px, pz).walls do if b.door then all += 1 if b.lock then n += 1 table.insert(locked, b) if Office.of(px, pz) then office += 1 end end end end
	most = math.max(most, n)
end end
check(#locked > all * 0.15 and #locked < all * 0.45, "%d of %d doors are locked, %d of them in the office, never more than %d close together", #locked, all, office, most)
-- the whole place as squares: cut any one way between two of them, and you still get everywhere (locked doors, crawl holes and low walls are no ways)
local N, P = Rooms.side, Rooms.pieces
local M = N * P
local function cuts(more: boolean): (number, { { number } }) -- more: as if the locked ones were open
	local g = table.create(M * M)
	for k = 1, M * M do g[k] = {} end
	for px = 0, P - 1 do for pz = 0, P - 1 do
		local m = Rooms.at(px, pz)
		for i = 0, N - 1 do for j = 0, N - 1 do
			local a = (px * N + i) * M + pz * N + j + 1
			local function way(q) return q == 0 or q == 2 or q == 3 or q == 4 or q == 7 or more and q == 8 end
			if px * N + i < M - 1 and way(m.V[i * N + j + 1]) then table.insert(g[a], a + M) table.insert(g[a + M], a) end
			if pz * N + j < M - 1 and way(m.H[i * N + j + 1]) then table.insert(g[a], a + 1) table.insert(g[a + 1], a) end
		end end
	end end
	local seen, low, from, step = table.create(M * M, 0), table.create(M * M, 0), table.create(M * M, 0), table.create(M * M, 0)
	local clock, k, one = 1, 1, {}
	seen[1], low[1] = 1, 1
	while k ~= 0 do
		step[k] += 1
		local to = g[k][step[k]]
		if to then
			if to == from[k] then continue end
			if seen[to] == 0 then clock += 1 seen[to], low[to], from[to] = clock, clock, k k = to else low[k] = math.min(low[k], seen[to]) end
		else
			local b = from[k]
			if b ~= 0 then if low[k] > seen[b] then table.insert(one, { k, b }) end low[b] = math.min(low[b], low[k]) end
			k = b
		end
	end
	return clock, one
end
-- (the rooms of the pools and the places to find aren't made of squares, so this can't look into those: tests/finds, tests/pools and tests/office do)
local get, one = cuts(false)
local getAll, oneAll = cuts(true)
check(get == getAll and get > M * M * 0.9, "you get to %d squares, and to %d if nothing was locked", get, getAll)
check(#one <= #oneAll, "places with only one way out: %d, and %d if nothing was locked", #one, #oneAll)
-- to everybody who walks or looks it is a wall
local through, seenBy, opened, paths = 0, 0, 0, 0
for _, b in locked do
	local x, z, nx, nz = Doors.at(b)
	if Place.walks(x - nx * 3, z - nz * 3, x + nx * 3, z + nz * 3) then through += 1 end
	if Place.clear(x - nx * 2, z - nz * 2, x + nx * 2, z + nz * 2) or Place.gate(x - nx * 2, z - nz * 2, x + nx * 2, z + nz * 2) then seenBy += 1 end
	for _, s in { 1, -1, 9, -9 } do if Doors.set(b.door, s, 1) then opened += 1 end end
	-- the way from one side to the other goes round
	local x0, z0, x1, z1 = x - nx * 5, z - nz * 5, x + nx * 5, z + nz * 5
	x0, z0 = Place.push(x0, z0, Place.girth + 0.1) x1, z1 = Place.push(x1, z1, Place.girth + 0.1)
	local way = Place.way(x0, z0, x1, z1)
	local px, pz = x0, z0
	for _, q in way or {} do
		if not Place.clear(px, pz, q[1], q[2], 0.4) then paths += 1 end
		px, pz = q[1], q[2]
	end
	local a, c = Ways.at(x0, z0), Ways.at(x1, z1)
	if a ~= c and Ways.far(a, c) < 14 then paths += 1 end
end
check(through == 0 and seenBy == 0 and opened == 0 and paths == 0, "walked through %d, looked through %d, opened or smashed %d, ways that lead through one %d", through, seenBy, opened, paths)
if wrong > 0 then error("no") end
print("all right")
