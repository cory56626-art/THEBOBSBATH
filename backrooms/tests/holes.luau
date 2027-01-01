-- lune run tests/holes.luau : the crawl spaces (Nooks).  Are there enough, can everybody get to the hole, does anything stand in them or in front of them, what do you see from in there,
-- and is there no way at all for anything that walks upright to get in?
local load = require("./load")
local Place, Rooms, Nooks, Pace = load("shared/Place"), load("shared/Rooms"), load("shared/Nooks"), load("shared/Pace")
local bad = 0
local function check(ok, what) if not ok then bad += 1 print("WRONG  " .. what) end end
local pieces, least = 0, 9
for px = 0, Rooms.pieces - 1 do for pz = 0, Rooms.pieces - 1 do
	local m = Rooms.at(px, pz)
	if m.nooks then pieces += 1 least = math.min(least, #m.nooks) end
end end
local all = Nooks.all
local overlap, blocked, far, blind = 0, 0, {}, 0
for n, b in all do
	local d, back = b.door_, b.back
	local cx, cz = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
	local piece = Rooms.at(cx // Rooms.piece, cz // Rooms.piece)
	for _, list in { piece.walls, piece.pillars, piece.low or {} } do
		for _, w in list do if w[1] < b[3] - 0.02 and w[3] > b[1] + 0.02 and w[2] < b[4] - 0.02 and w[4] > b[2] + 0.02 then overlap += 1 end end
	end
	for _, l in piece.lamps do if not l.battery and l[1] + 1.7 > b[1] and l[1] - 1.7 < b[3] and l[2] + 0.8 > b[2] and l[2] - 0.8 < b[4] and not l.glow then overlap += 1 end end
	-- to the hole, and out of it again
	local fx, fz = d[1] + d[3] * 1.8, d[2] + d[4] * 1.8
	if not Place.clear(fx, fz, fx, fz, 1.4) then blocked += 1 end
	check(Place.nook(back[1], back[2]) == b and Place.nook(d[1] - d[3] * 0.1, d[2] - d[4] * 0.1) == b and not Place.nook(d[1] + d[3] * 0.1, d[2] + d[4] * 0.1), "where it begins and ends")
	check(Place.under(back[1], back[2]) and Place.under(d[1] + d[3], d[2] + d[4]) and not Place.under(d[1] + d[3] * 1.5, d[2] + d[4] * 1.5), "where you can stand up")
	-- out of the hole you can see, through the walls you can't, and nobody walks in
	check(Place.clear(back[1], back[2], d[1] + d[3] * 2, d[2] + d[4] * 2), "you can't see out of the hole")
	check(Place.reach(back[1], back[2], d[3], d[4], 60) > 6.5, "what you see of the room from in there")
	check(not Place.walks(d[1] + d[3] * 4, d[2] + d[4] * 4, back[1], back[2]), "he could walk in")
	local seen = 0
	for a = 0, 71 do
		local x, z = back[1] + math.cos(a * math.pi / 36) * 14, back[2] + math.sin(a * math.pi / 36) * 14
		if Place.clear(back[1], back[2], x, z) then
			seen += 1
			if (x - d[1]) * d[3] + (z - d[2]) * d[4] < 0 then blind += 1 end
		end
	end
	check(seen < 24, "you see through the walls of it: " .. seen)
	local q = Place.spot(cx // 12, cz // 12)
	check(Place.clear(q[1], q[2], q[1], q[2], 1.5) and not Place.nook(q[1], q[2]), "somebody could wake up in the wall of one")
end
-- from anywhere in the yellow rooms: how far on foot is the nearest, and do you see one?
math.randomseed(5)
local see = 0
local tries = 0
while tries < 400 do
	local s = Place.spot(math.random(12, Place.squares - 13), math.random(12, Place.squares - 13))
	local m = Rooms.at(s[1] // Rooms.piece, s[2] // Rooms.piece)
	if not m.nooks then continue end
	tries += 1
	local list = {}
	for _, b in all do table.insert(list, { (b.door_[1] - s[1]) ^ 2 + (b.door_[2] - s[2]) ^ 2, b }) end
	table.sort(list, function(a, b) return a[1] < b[1] end)
	local best = math.huge
	local sees = false
	for i = 1, 4 do
		local d = list[i][2].door_
		if Place.clear(s[1], s[2], d[1] + d[3] * 2, d[2] + d[4] * 2) then sees = true end
		local _, long = Place.way(s[1], s[2], d[1] + d[3] * 2, d[2] + d[4] * 2)
		best = math.min(best, long)
	end
	if sees then see += 1 end
	if best == math.huge then print("no way", s[1], s[2], m.style) end
	table.insert(far, best)
end
table.sort(far)
check(#all < 90 and far[math.floor(#far * 0.9)] < 150 and far[#far] < 220, "too many, or too far to the next one")
check(overlap == 0, overlap .. " walls or lamps inside one")
check(blocked == 0, blocked .. " with something in front of the hole")
check(blind == 0, blind .. " looks through the back of one")
print(string.format("%d crawl spaces in %d pieces, %d at least in each.  the nearest is usually %.0f studs away on foot (%.1f s running), nine times in ten under %.0f, %.0f at most.  you see one from %.0f%% of all places", #all, pieces, least, far[#far // 2], far[#far // 2] / Pace.run, far[math.floor(#far * 0.9)], far[#far], 100 * see / tries))
-- REMAINDER, and you crawl in right in front of him.  He can't have you there.  He stops outside, looks in, and goes away; and if he didn't see where you went, he doesn't come to the hole at all
local Brain, Ways = load("server/Brain"), load("server/Ways")
local R = { NextNumber = function(_, a, b) return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end }
local stood, near_, got, walls, blind_ = 0, {}, 0, 0, 0
local n, dt = 0, 1 / 30
while n < 24 do
	local b = all[math.random(1, #all)]
	local d = b.door_
	local hx, hz = d[1] + d[3] * 30 + d[4] * 4, d[2] + d[4] * 30 + d[3] * 4
	if not Place.walks(hx, hz, d[1] + d[3] * 3, d[2] + d[4] * 3) then continue end
	n += 1
	local hidden = n % 4 == 0 -- he never saw you
	local me = { id = 1, x = d[1] + d[3] * 7, z = d[2] + d[4] * 7, speed = 20, vx = -d[3] * 20, vz = -d[4] * 20 }
	local him = Brain.new(hx, hz, math.atan2(d[3], d[4]), 0, R)
	if hidden then me.x, me.z = b.back[1], b.back[2] end
	local least, halted = math.huge, false
	for i = 1, 30 * 30 do
		local now = i * dt
		me.nook = Place.nook(me.x, me.z)
		local tx, tz = b.back[1], b.back[2]
		local ex, ez = tx - me.x, tz - me.z
		local l = math.sqrt(ex * ex + ez * ez)
		local v = math.min(l / dt, ((me.x - d[1]) * d[3] + (me.z - d[2]) * d[4]) > 1.3 and 23 or Pace.crouch)
		if l > 0.05 then me.x += ex / l * v * dt me.z += ez / l * v * dt me.vx, me.vz = ex / l * v, ez / l * v end
		me.speed, me.low = v, me.nook ~= nil
		him:update(now, { me })
		if him.mode == "catch" then got += 1 break end
		if not Place.clear(him.x, him.z, him.x, him.z, 0.6) then walls += 1 end
		if me.nook then
			least = math.min(least, math.sqrt((him.x - d[1]) ^ 2 + (him.z - d[2]) ^ 2))
			if him.mode == "halt" or him.mode == "rest" then halted = true end
		end
	end
	if hidden then if him.seenAt > 0 then blind_ += 1 end else table.insert(near_, least) if halted then stood += 1 end end
end
table.sort(near_)
check(got == 0, "he got somebody in there " .. got)
check(walls == 0, "he stood in a wall")
check(stood == #near_, "he didn't stop outside")
check(near_[#near_ // 2] < 9, "he doesn't come to the hole")
check(blind_ == 0, "he saw somebody in there")
print(string.format("Remainder: %d of %d times he stops outside, usually %.1f studs from the hole", stood, #near_, near_[#near_ // 2]))
print(bad == 0 and "all right" or bad .. " WRONG")
if bad > 0 then require("@lune/process").exit(1) end
