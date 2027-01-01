-- lune run tests/office.luau [OUT.ppm] : the office.  Can you get everywhere, out of every room two ways, through every door, and does anything stand in the way of one?
local process, fs = require("@lune/process"), require("@lune/fs")
local load = require("./load")
local Office, Place, Rooms, Power = load("shared/Office"), load("shared/Place"), load("shared/Rooms"), load("shared/Power")
local wrong = 0
local function check(ok, ...) local s = string.format(...) if ok then print("ok     " .. s) else wrong += 1 print("WRONG  " .. s) end end
local A = Office.area
-- every half stud somebody can stand on, and which of them belong together
local STEP, WIDE = 0.75, 1.02
local n = (A[3] - A[1]) / STEP
local boxes = {}
for px = Office.px - 1, Office.px + 1 do
	for pz = Office.pz, Office.pz + 2 do
		local m = px < Rooms.pieces and Rooms.at(px, pz)
		if m then for _, list in { m.walls, m.pillars, m.low or {} } do for _, b in list do table.insert(boxes, b) end end end
	end
end
local solid = table.create(n * n, 0)
local function cover(b, r, v)
	for i = math.max(0, math.floor((b[1] - r - A[1]) / STEP)), math.min(n - 1, math.ceil((b[3] + r - A[1]) / STEP)) do
		for j = math.max(0, math.floor((b[2] - r - A[2]) / STEP)), math.min(n - 1, math.ceil((b[4] + r - A[2]) / STEP)) do
			local x, z = A[1] + (i + 0.5) * STEP, A[2] + (j + 0.5) * STEP
			if x > b[1] - r and x < b[3] + r and z > b[2] - r and z < b[4] + r then solid[i * n + j + 1] = math.max(solid[i * n + j + 1], v) end
		end
	end
end
for _, b in boxes do if not b.door then cover(b, WIDE, 2) end end
local function flood(shut) -- shut: a room nobody gets into
	local seen, list, at = {}, {}, 1
	for _, w in Office.ways do
		local i, j = math.floor((w[1] - w[3] * 3 - A[1]) / STEP), math.floor((w[2] - w[4] * 3 - A[2]) / STEP)
		local k = i * n + j + 1
		if solid[k] ~= 0 then print("a way in is blocked", w[1], w[2]) end
		if not seen[k] then seen[k] = true table.insert(list, k) end
	end
	while at <= #list do
		local k = list[at] at += 1
		local i, j = (k - 1) // n, (k - 1) % n
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local p, q = i + d[1], j + d[2]
			local e = p * n + q + 1
			if p >= 0 and q >= 0 and p < n and q < n and not seen[e] and solid[e] == 0 and not (shut and shut(A[1] + (p + 0.5) * STEP, A[2] + (q + 0.5) * STEP)) then seen[e] = true table.insert(list, e) end
		end
	end
	return seen, #list
end
local seen, count = flood()
local lost, free = {}, 0
for i = 0, n - 1 do for j = 0, n - 1 do
	local k = i * n + j + 1
	if solid[k] == 0 then
		free += 1
		if not seen[k] then local r = Office.room(A[1] + (i + 0.5) * STEP, A[2] + (j + 0.5) * STEP) lost[r] = (lost[r] or 0) + 1 end
	end
end end
local out = {} for r, c in lost do table.insert(out, string.format("%s %.0f", r, c * STEP * STEP)) end
-- one of the cubicles has no way in: that is how it should be
check(lost.cubicles and lost.cubicles * STEP * STEP < 150 and #out == 1, "you get to %.1f%% of it; not to: %s (square studs)", count / free * 100, table.concat(out, ", "))
-- out of every room, whichever one door you may not use
local doors = {}
for px = Office.px, Office.px + 1 do for pz = Office.pz, Office.pz + 1 do for _, b in Rooms.at(px, pz).walls do if b.door then table.insert(doors, b) end end end end
local stuck = {}
for _, d in doors do
	local s = flood(function(x, z) return x > d[1] - 1.5 and x < d[3] + 1.5 and z > d[2] - 1.5 and z < d[4] + 1.5 end)
	local gone = {}
	for k in seen do if not s[k] then local x, z = A[1] + ((k - 1) // n + 0.5) * STEP, A[2] + ((k - 1) % n + 0.5) * STEP if math.abs(x - (d[1] + d[3]) / 2) > 4 or math.abs(z - (d[2] + d[4]) / 2) > 4 then local r = Office.room(x, z) gone[r] = (gone[r] or 0) + 1 end end end
	for r, c in gone do if c > 40 then stuck[r] = true end end
	-- and nothing stands right in front of it
	local cx, cz = (d[1] + d[3]) / 2, (d[2] + d[4]) / 2
	for _, g in { -1, 1 } do
		local x, z = cx + (d.flat and 0 or 2.6 * g), cz + (d.flat and 2.6 * g or 0)
		if not Place.clear(x, z, x, z, 1.1) then check(false, "something stands in front of a door of the %s at %.0f %.0f", Office.room(x, z), cx - A[1], cz - A[2]) end
	end
end
out = {} for r in stuck do table.insert(out, r) end
check(#out == 0, "%d doors, and you get out of every room without any one of them%s", #doors, #out > 0 and ": not " .. table.concat(out, ", ") or "")
-- nothing hangs in a wall or outside
local bad, kinds, things = {}, {}, 0
for px = Office.px, Office.px + 1 do for pz = Office.pz, Office.pz + 1 do
	for _, b in Rooms.at(px, pz).solids do
		kinds[b.kind] = (kinds[b.kind] or 0) + 1
		if b.kind == "thing" and not (b.shape == "Sash" or b.shape:find("Blind")) then
			things += 1
			if b.foot then
				local c, s = math.abs(math.cos(b.yaw)), math.abs(math.sin(b.yaw))
				local w, d = (b.foot[1] * c + b.foot[2] * s) / 2 - 0.1, (b.foot[1] * s + b.foot[2] * c) / 2 - 0.1
				for _, q in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
					local x, z = b.x + q[1] * w, b.z + q[2] * d
					for _, o in boxes do if not o.low and not o.place and not o.door and not o.half and x > o[1] and x < o[3] and z > o[2] and z < o[4] then bad[string.format("%s %.0f %.0f", b.shape, b.x - A[1], b.z - A[2])] = true end end
					if Office.room(x, z) ~= Office.room(b.x, b.z) then bad[string.format("%s %.0f %.0f", b.shape, b.x - A[1], b.z - A[2])] = true end
				end
			end
		end
	end
end end
out = {} for r in bad do table.insert(out, r) end
check(#out == 0, "%d things in it, none of them in a wall%s", things, #out > 0 and ": but " .. table.concat(out, ", ") or "")
local list = {} for k, v in kinds do table.insert(list, k .. " " .. v) end print("       " .. table.concat(list, ", "))
-- he stays out of it, the boxes for the electricity are in it, and it is half dark
for px = Office.px, Office.px + 1 do for pz = Office.pz, Office.pz + 1 do local b = Power.box(px * Rooms.pieces + pz + 1) check(b ~= nil, "a breaker box at %s", b and string.format("%.0f %.0f, in the %s", b.x - A[1], b.z - A[2], Office.room(b.x + b.nx, b.z + b.nz)) or "nowhere") end end
local s, c = 0, 0
for x = A[1] + 6, A[3], 12 do for z = A[2] + 6, A[4], 12 do s += Power.level(x, z) c += 1 end end
check(s / c > 0.1 and s / c < 0.35, "dim, but not black: %.2f", s / c) -- (the user: "very dim lit not too bright")
check(Place.wet(A[1] + 20, 20) and not Place.wet(A[1] - 3, 20) and not Place.wet(A[1] + 20, A[4] + 3), "Remainder stays out of it")
if process.args[1] then
	local q = 3 -- pixels to a stud
	local w = 288 * q
	local img = buffer.create(w * w * 3)
	local function dot(x, z, r, g, b) if x >= 0 and z >= 0 and x < w and z < w then local o = (z * w + x) * 3 buffer.writeu8(img, o, r) buffer.writeu8(img, o + 1, g) buffer.writeu8(img, o + 2, b) end end
	local function rect(b, r, g, bb) for x = math.floor((b[1] - A[1]) * q), math.ceil((b[3] - A[1]) * q) - 1 do for z = math.floor((b[2] - A[2]) * q), math.ceil((b[4] - A[2]) * q) - 1 do dot(x, z, r, g, bb) end end end
	for x = 0, w - 1 do for z = 0, w - 1 do local l = 60 + 150 * Power.about(A[1] + x / q, A[2] + z / q) dot(x, z, l * 0.9, l, l * 0.8) end end
	for _, b in boxes do if b.door then rect(b, 200, 90, 40) elseif b.kind == "pane" then rect(b, 60, 140, 230) elseif b.low then rect(b, 120, 110, 90) elseif b.place then rect(b, 90, 80, 110) else rect(b, 10, 10, 12) end end
	for px = Office.px, Office.px + 1 do for pz = Office.pz, Office.pz + 1 do
		for _, b in Rooms.at(px, pz).solids do if b.kind == "thing" then -- a dot, and which way it looks
			for t = 0, 2.5, 0.25 do dot(math.floor((b.x - math.sin(b.yaw) * t - A[1]) * q), math.floor((b.z - math.cos(b.yaw) * t - A[2]) * q), 230, 30, 60) end end end
		for _, l in Rooms.at(px, pz).lamps do if l[3] > 0 then rect({ l[1] - 1, l[2] - 1, l[1] + 1, l[2] + 1 }, 255, 240, 80) end end
	end end
	fs.writeFile(process.args[1], string.format("P6\n%d %d\n255\n", w, w) .. buffer.tostring(img))
end
print(wrong == 0 and "all right" or wrong .. " WRONG")
if wrong > 0 then process.exit(1) end
