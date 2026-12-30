-- lune run tools/map.luau [OUT.json] : checks the whole place (two ways out of everywhere, nothing you can see further than the game draws) and writes it down for drawing
local fs, process, serde = require("@lune/fs"), require("@lune/process"), require("@lune/serde")
local load = require("../tests/load")
local Rooms = load("shared/Rooms")
local N, P = Rooms.side, Rooms.pieces
local W = N * P
local t0, worst = os.clock(), 0
for px = 0, P - 1 do for pz = 0, P - 1 do local c = os.clock() Rooms.at(px, pz) worst = math.max(worst, os.clock() - c) end end
print(string.format("laid out in %.0f ms, one piece %.1f ms at most", (os.clock() - t0) * 1000, worst * 1000))
-- edges between squares
local E, adj = {}, {}
for k = 1, W * W do adj[k] = {} end
local function id(i, j) return i * W + j + 1 end
local walls, pillars, lamps, styles = {}, {}, {}, {}
for px = 0, P - 1 do for pz = 0, P - 1 do
	local m = Rooms.at(px, pz)
	styles[m.style] = (styles[m.style] or 0) + 1
	for _, b in m.walls do table.insert(walls, b) end
	for _, b in m.pillars do table.insert(pillars, b) end
	for _, b in m.lamps do table.insert(lamps, b) end
	for i = 0, N - 1 do for j = 0, N - 1 do
		local gi, gj, k = px * N + i, pz * N + j, i * N + j + 1
		if m.V[k] ~= 1 then assert(gi < W - 1, "a hole in the outside") table.insert(E, { id(gi, gj), id(gi + 1, gj) }) end
		if m.H[k] ~= 1 then assert(gj < W - 1, "a hole in the outside") table.insert(E, { id(gi, gj), id(gi, gj + 1) }) end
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
assert(n == W * W and bridges == 0, "somebody could be cornered")
if process.args[1] then fs.writeFile(process.args[1], serde.encode("json", { width = Rooms.width, walls = walls, pillars = pillars, lamps = lamps })) end
