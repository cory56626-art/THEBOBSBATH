-- Set pieces: does the Pacer do the smart thing in situations we can predict?
--   1 it watches you climb into a cabinet          -> it pulls that cabinet open
--   2 it hears a cabinet door                       -> it goes and checks it
--   3 you vanish near a group of cabinets, quietly  -> it checks them; if it knows your favourite, that one first
local H = require("./Harness")
local C, g, nav, data, Habits, Brain = H.C, H.g, H.nav, H.data, H.Habits, H.Brain

local fails = 0
local function check(c: any, msg: string)
	if not c then
		fails += 1
		print("FAIL: " .. msg)
	end
end

-- a floor cell `cells` away from (x, z) with a clear line to it
local function viewpoint(cab: any, cells: number): (number?, number?)
	local fx, fz = g:centerIdx(cab.front)
	for r = cells, cells + 4 do
		for _, d in { { cab.fx, cab.fz }, { cab.fz, cab.fx }, { -cab.fz, -cab.fx } } do
			local x, z = fx + d[1] * r * C.CELL, fz + d[2] * r * C.CELL
			if g:walkable(g:cellOf(x, z)) and g:los(x, z, fx, fz) then
				return x, z
			end
		end
	end
	return nil, nil
end

local function setup(cab: any, px: number, pz: number, habits: any?)
	local world = { C = C, grid = g, nav = nav, now = 0, targets = {}, noises = {} }
	local brain = Brain.new(world, H.mods, px, pz)
	local fx, fz = g:centerIdx(cab.front)
	brain.body.look = math.atan2(-(fx - px), -(fz - pz))
	local a = H.newAgent("hider", fx, fz)
	world.targets[a.id] = a
	brain:setHabits(a.id, habits or Habits.new())
	local log = { checks = {}, caught = false, at = nil }
	world.openCabinet = function(idx)
		table.insert(log.checks, idx)
		return if a.hidden == idx then a.id else nil
	end
	world.catch = function(id, reason)
		log.caught, log.reason, log.at = true, reason, world.now
		a.alive = false
	end
	return world, brain, a, log
end

local function run(world: any, brain: any, log: any, secs: number, each: any?)
	for _ = 1, math.floor(secs * 20) do
		world.now += 0.05
		if each then
			each(world.now)
		end
		brain:update(0.05)
		brain:pullEvents()
		if log.caught then
			break
		end
	end
end

-- 1: watched you go in
local s1, n1 = 0, 0
for k = 1, #data.cabinets, 4 do
	local cab = data.cabinets[k]
	local px, pz = viewpoint(cab, 6)
	if px then
		n1 += 1
		local world, brain, a, log = setup(cab, px, pz)
		run(world, brain, log, 0.5)
		a.hidden = cab.idx
		run(world, brain, log, 12)
		if log.caught and log.checks[1] == cab.idx then
			s1 += 1
		end
	end
end
print(("seen going in: caught at the right cabinet %d/%d"):format(s1, n1))
check(n1 >= 10 and s1 >= n1 * 0.9, "it pulls open the cabinet it saw you enter")

-- 2: heard the door (out of sight, around a corner)
local s2, n2 = 0, 0
for k = 2, #data.cabinets, 4 do
	local cab = data.cabinets[k]
	local fx, fz = g:centerIdx(cab.front)
	-- somewhere 20-40 studs away by walking, with no line of sight
	local field = nav:field(fx, fz, 60)
	local px, pz
	for i, d in field do
		if d > 20 and g:walkableIdx(i) then
			local x, z = g:centerIdx(i)
			if not g:los(x, z, fx, fz) and H.dist(x, z, fx, fz) < 26 then
				px, pz = x, z
				break
			end
		end
	end
	if px then
		n2 += 1
		local world, brain, a, log = setup(cab, px, pz)
		a.hidden = cab.idx
		world.now += 0.05
		table.insert(world.noises, { x = fx, z = fz, r = C.NOISE.door, t = world.now, src = a.id, kind = "door" })
		run(world, brain, log, 20)
		if log.caught then
			s2 += 1
		end
	end
end
print(("heard the door: found %d/%d"):format(s2, n2))
check(n2 >= 10 and s2 >= n2 * 0.8, "it finds you after hearing the cabinet door")

-- 3: a room with several cabinets. It heard you run in, then nothing. Which cabinet does it open first?
-- Without memory it has to guess; if it knows you always hide in one of them, it should open that one first.
local function lostInRoom(cab: any, room: any, habits: any?): (boolean, number, number)
	local rx, rz = g:center(room.x0 + 3, room.z0 + 3)
	local field = nav:field(rx, rz, 70)
	local px, pz
	for i, d in field do
		if d > 30 and g:walkableIdx(i) then
			local x, z = g:centerIdx(i)
			if not g:los(x, z, rx, rz) and H.dist(x, z, rx, rz) < 40 then
				px, pz = x, z
				break
			end
		end
	end
	if not px then
		return false, 0, 0
	end
	local world, brain, a, log = setup(cab, px :: number, pz :: number, habits)
	a.hidden = cab.idx
	world.now += 0.05
	table.insert(world.noises, { x = rx, z = rz, r = C.NOISE.sprint, t = world.now, src = a.id, kind = "sprint" })
	run(world, brain, log, 40)
	local n = 0
	for _, c in log.checks do
		n += 1
		if c == cab.idx then
			break
		end
	end
	return log.caught, n, log.at or 40
end
local byRoom = {}
for _, cab in data.cabinets do
	byRoom[cab.room] = byRoom[cab.room] or {}
	table.insert(byRoom[cab.room], cab)
end
local foundFresh, foundHabit, checksFresh, checksHabit, tFresh, tHabit, n3 = 0, 0, 0, 0, 0, 0, 0
local firstFresh, firstHabit = 0, 0
for r, cabs in byRoom do
	if #cabs >= 2 then
		for _, cab in cabs do
			local ok1, c1, t1 = lostInRoom(cab, data.rooms[r], nil)
			local fav = Habits.new()
			fav:recordHide(cab.idx, 3)
			local ok2, c2, t2 = lostInRoom(cab, data.rooms[r], fav)
			if c1 > 0 or c2 > 0 then
				n3 += 1
				foundFresh += if ok1 then 1 else 0
				foundHabit += if ok2 then 1 else 0
				firstFresh += if ok1 and c1 == 1 then 1 else 0
				firstHabit += if ok2 and c2 == 1 then 1 else 0
				checksFresh += c1
				checksHabit += c2
				tFresh += t1
				tHabit += t2
			end
		end
	end
end
print(("room of cabinets, no memory:        found %d/%d, right one first %d, %.2f opened, %.1f s"):format(
	foundFresh, n3, firstFresh, checksFresh / n3, tFresh / n3))
print(("room of cabinets, knows your spot:  found %d/%d, right one first %d, %.2f opened, %.1f s"):format(
	foundHabit, n3, firstHabit, checksHabit / n3, tHabit / n3))
check(n3 >= 15, "enough rooms with several cabinets")
check(foundHabit >= foundFresh, "knowing your favourite spot finds you at least as often")
check(firstHabit > firstFresh, "knowing your favourite spot, it opens the right cabinet first more often")
check(firstHabit >= n3 * 0.75, "it usually goes straight to your favourite spot")

if fails == 0 then
	print("ALL PASSED")
else
	print(fails .. " FAILED")
end
