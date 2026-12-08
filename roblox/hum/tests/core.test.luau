-- Local tests (no Roblox): grid, line of sight, pathfinding and movement on the real generated level.
--   tests/run.sh
local Grid = require("../src/ReplicatedStorage/Grid")
local Nav = require("../src/ReplicatedStorage/Nav")
local Mover = require("../src/ReplicatedStorage/Mover")
local Rng = require("../src/ReplicatedStorage/Rng")
local D = require("../build/LevelData")
local BotNet = require("../src/ReplicatedStorage/BotNet")

local fails = 0
local function check(c, msg)
	if not c then
		fails += 1
		print("FAIL: " .. msg)
	end
end

local g = Grid.new(D)
local walk = 0
for x = 0, g.W - 1 do
	for z = 0, g.H - 1 do
		if g:walkable(x, z) then
			walk += 1
		end
	end
end
print("walkable cells", walk)
check(walk > 2000, "walkable count")

-- LOS: a cell sees itself; a wall blocks
local sx, sz = D.spawns[1][1], D.spawns[1][2]
check(g:los(sx, sz, sx + 1, sz + 1), "los within a cell")
local blockedFound = false
for x = 1, g.W - 2 do
	for z = 1, g.H - 2 do
		if g:walkable(x, z) and g:walkable(x + 1, z) and g:blocked(x, z, 1, 0) then
			local ax, az = g:center(x, z)
			local bx, bz = g:center(x + 1, z)
			check(not g:los(ax, az, bx, bz), "wall blocks los")
			blockedFound = true
			break
		end
	end
	if blockedFound then
		break
	end
end

-- moving between two points never crosses a wall edge
local function crossesWall(ax, az, bx, bz)
	local x0, z0 = g:cellOf(ax, az)
	local x1, z1 = g:cellOf(bx, bz)
	if x0 == x1 and z0 == z1 then
		return false
	end
	if math.abs(x1 - x0) + math.abs(z1 - z0) > 1 then
		-- diagonal in one tick (rare): must be an open diagonal
		return not g:diagonalOpen(x0, z0, math.sign(x1 - x0), math.sign(z1 - z0))
	end
	return g:blocked(x0, z0, x1 - x0, z1 - z0)
end

local t0 = os.clock()
local paths, total, worst = 0, 0, 0
for _, s in D.spawns do
	for _, p in D.places do
		local a = os.clock()
		local path = Nav.find(g, s[1], s[2], p.x, p.z, { radius = 1.3 })
		local ms = (os.clock() - a) * 1000
		worst = math.max(worst, ms)
		check(path ~= nil, ("path spawn->%s"):format(p.id))
		if path then
			paths += 1
			total += #path
		end
	end
end
print(("paths %d, avg legs %.1f, worst %.2f ms, all %.0f ms"):format(paths, total / math.max(paths, 1), worst,
	(os.clock() - t0) * 1000))

-- walk bodies along random paths at 10 Hz
local rng = Rng.new(7)
local cells = {}
for x = 0, g.W - 1 do
	for z = 0, g.H - 1 do
		if g:walkable(x, z) then
			table.insert(cells, { x, z })
		end
	end
end
local arrived, stuckRuns, wallHits, runs = 0, 0, 0, 120
for run = 1, runs do
	local a = rng:pick(cells)
	local b = rng:pick(cells)
	local ax, az = g:center(a[1], a[2])
	local bx, bz = g:center(b[1], b[2])
	local path = Nav.find(g, ax, az, bx, bz, { radius = 1.3 })
	if path then
		local m = Mover.new(ax, az, {})
		m.want = 13
		m:setPath(path)
		local limit = Nav.length(ax, az, path) / 13 * 2.2 + 4
		local t, wasStuck = 0, false
		while t < limit and not m.arrived do
			local px, pz = m.x, m.z
			m:step(g, 0.1)
			if crossesWall(px, pz, m.x, m.z) then
				wallHits += 1
			end
			if m.stuck then
				wasStuck = true
			end
			t += 0.1
		end
		if m.arrived and m:distTo(bx, bz) < 2.5 then
			arrived += 1
		end
		if wasStuck then
			stuckRuns += 1
		end
	end
end
print(("movement: arrived %d/%d, stuck in %d runs, wall crossings %d"):format(arrived, runs, stuckRuns, wallHits))
check(arrived >= runs * 0.95, "bodies reach their goals")
check(wallHits == 0, "no wall crossings")

-- bot snapshots survive the wire
do
	local list = {}
	for i = 1, 12 do
		table.insert(list, { id = i, x = -200 + i * 33.3, z = 190 - i * 31.1, yaw = -3 + i * 0.5, look = -3 + i * 0.5 + 0.7,
			speed = i * 2.1, flags = i * 17 % 256 })
	end
	local t, back = BotNet.unpack(BotNet.pack(123.25, list))
	check(t == 123.25 and #back == 12, "snapshot header")
	local worst = 0
	for i, a in list do
		local b = back[i]
		local dyaw = math.abs((a.yaw - b.yaw + math.pi) % (2 * math.pi) - math.pi)
		local dlook = math.abs((a.look - b.look + math.pi) % (2 * math.pi) - math.pi)
		worst = math.max(worst, math.abs(a.x - b.x), math.abs(a.z - b.z))
		check(b.id == a.id and b.flags == a.flags and dyaw < 0.02 and dlook < 0.04 and math.abs(b.speed - a.speed) < 0.13,
			"snapshot fields " .. i)
	end
	check(worst < 0.01, "snapshot positions")
	print("botnet: 12 bots in", buffer.len(BotNet.pack(0, list)), "bytes")
end

print(if fails == 0 then "ALL PASSED" else ("%d FAILED"):format(fails))
