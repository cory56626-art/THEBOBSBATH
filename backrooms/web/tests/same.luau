-- lune run web/tests/same.luau : the numbers web/tests/same.cjs must get too, so the page plays the same game to the digit
local load = require("../../tests/load")
local Rooms, Place, Pools, Kill, Beat, Look, Clip = load("shared/Rooms"), load("shared/Place"), load("shared/Pools"), load("shared/Kill"), load("shared/Beat"), load("shared/Look"), load("shared/Clip")
local function say(name, ...) local t = { ... } for i, v in t do t[i] = type(v) == "number" and string.format("%.4f", v) or tostring(v) end print(name .. " " .. table.concat(t, " ")) end
local w, p, l, sum = 0, 0, 0, 0
for i = 0, 9 do for j = 0, 9 do local q = Rooms.at(i, j) w += #q.walls p += #q.pillars l += #q.lamps for _, b in q.walls do sum += b[1] * 3 + b[2] * 5 + b[3] * 7 + b[4] * 11 end for _, b in q.lamps do sum += b[1] * b[3] end end end
say("rooms", w, p, l, sum)
local c, r = 0, 0
for i = 0, 1999 do local x, z = 100 + (i * 37) % 1000, 100 + (i * 91) % 1000 if Place.clear(x, z, x + i % 80, z + i % 53) then c += 1 end r += Place.reach(x, z, math.cos(i), math.sin(i), 300) end
say("looks", c, r)
local n, s = 0, 0
for _, pl in Pools.plans do for i = 0, pl.n / 24 - 1 do for j = 0, pl.n / 24 - 1 do local q = Pools.solids(pl.px + i, pl.pz + j) n += #q for _, b in q do s += (b[1] or 0) * 3 + (b.y1 or 0) end end end end
say("pools", n, s)
for _, at in { { 702, 703, 1.1 }, { 301, 1002, -2 }, { 1100, 400, 0.3 } } do
	local x, z = Place.push(at[1], at[2], 3)
	local k = Kill.plan(x, z, at[3], function() end)
	say("kill", k.lx, k.lz, k.look, k.gone, k.again, k.stomp, k.done, k.score)
	for _, u in { 1, 2.5, 4, 6.5 } do say("at", Kill.at(k, u)) end
end
for t = 0, 3, 0.7 do say("beat", Beat.at("run", t), Beat.covers("run", t, 0.016), Beat.nextStop("prowl", t), Look.at("halt", t, 5), Look.at("walk", t, 8)) end
for _, name in { "run", "walk", "prowl", "rest", "halt", "kill", "drag" } do
	local out = {}
	Clip.load(name)
	Clip.mode(name, 0.77, Beat, out)
	local a, b = 0, 0
	for i, f in out do local x, y, z = f:ToOrientation() a += x * i + y * 2 + z * 3 b += f.X + f.Y * 2 + f.Z * i end
	say("clip " .. name, a, b)
end
