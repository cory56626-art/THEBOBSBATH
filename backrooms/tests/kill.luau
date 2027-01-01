-- lune run tests/kill.luau : ends hundreds of lives all over the place and checks that every one of them works
-- WALL=1: only people who stand right by a wall, or among the fridges
local load = require("./load")
local Vector3 = require("@lune/roblox").Vector3
local Place, Kill, Tall = load("shared/Place"), load("shared/Kill"), load("shared/Tall")
local env = require("@lune/process").env
local PART, WALL = tonumber(env.PART or "0"), env.WALL ~= nil
math.randomseed(11 + PART * 31)
local n, t0 = WALL and 700 or 400, os.clock()
local cramped, out, stuck, none, worst, lands, lost, shoe = 0, 0, 0, 0, 0, 0, 0, 0
local k = 0
while k < n do
	-- somebody runs from one place to another and is caught on the way
	local px, pz, hx, hz
	if WALL then
		px, pz = 5 + math.random() * 1430, 5 + math.random() * 1430
		if k % 2 == 1 then px, pz = 600 + math.random() * 96, 800 + math.random() * 60 end
		if Place.wet(px, pz) or not Place.clear(px, pz, px, pz, 1) or Place.clear(px, pz, px, pz, 2.2) then continue end
		local a, d = math.random() * 6.283, 3 + math.random() * 5
		hx, hz = Place.push(px + math.sin(a) * d, pz + math.cos(a) * d, 1.4)
		if not Place.clear(px, pz, hx, hz) then continue end
	else
		local a = load.dry(function() return math.random(0, Place.squares - 1) end)
		local list = Place.around(a[1], a[2], 15, 130)
		local b = list[math.random(#list)]
		local way = Place.way(a[1], a[2], b[1], b[2])
		px, pz, hx, hz = a[1], a[2], a[1], a[2] + 5
		if way and #way > 0 then
			local i = math.random(#way)
			local p, q = way[i - 1] or a, way[i]
			local t = math.random()
			px, pz = Place.push(p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t, 1)
			hx, hz = p[1], p[2]
		end
	end
	k += 1
	local x, z, yaw = Place.face(px, pz, hx, hz, 0)
	local c = os.clock()
	local p = Kill.plan(x, z, yaw)
	worst = math.max(worst, os.clock() - c)
	if p.room < 3 then cramped += 1 end
	if p.room == 0 then none += 1 end
	-- your eyes and the rest of you: nothing jumps, nothing goes through the floor, and nothing ends up in a wall
	local oe, ob
	for i = 0, math.floor(Kill.OFF * 60) do
		local u = i / 60
		local eye, body, over = Kill.lens(p, u).Position, Kill.body(p, u)
		assert(eye == eye and body == body, "not a number")
		assert(eye.Y > 2 and eye.Y < Place.height - 0.2, string.format("your eyes are %.2f high at %.2f", eye.Y, u))
		if oe then
			assert((eye - oe).Magnitude < 0.75, string.format("your eyes jump %.2f at %.2f", (eye - oe).Magnitude, u))
			assert((body.Position - ob).Magnitude < 1.2, string.format("the rest of you jumps %.2f at %.2f", (body.Position - ob).Magnitude, u))
		end
		local low = math.min((body * Vector3.new(0, -3, 0)).Y, (body * Vector3.new(0, 1, 0)).Y)
		if u > Kill.LET then assert(low > -0.6, string.format("%.2f under the floor at %.2f", low, u)) end
		if over > 0.99 and lands == 0 then lands = u end
		oe, ob = eye, body.Position
	end
	assert(lands > 0 and lands < Kill.OFF, "you never see yourself land")
	local eye = Kill.lens(p, 1).Position
	if not Place.clear(eye.X, eye.Z, eye.X, eye.Z, 0.15) then out += 1 end
	local lies = Kill.body(p, Kill.OFF)
	for _, y in { -2.8, -1.5, 0, 1 } do
		local q = lies * Vector3.new(0, y, 0)
		if p.room > 0 and not Place.clear(q.X, q.Z, q.X, q.Z) then stuck += 1 break end
	end
	-- your head lies next to it, not in it, and not in his foot
	local q = lies:PointToObjectSpace(Vector3.new(p.rx, 0.6, p.rz))
	assert(math.abs(q.X) > 1.55 or q.Y < -3.5 or q.Y > 1.6, string.format("your head lies in your body: %.1f %.1f", q.X, q.Y))
	if not Place.clear(p.rx, p.rz, p.rx, p.rz, 0.3) then lost += 1 end
	if (p.rx - x) ^ 2 + (p.rz - z) ^ 2 < 1.5 then shoe += 1 end
	-- and the other one
	local sx, sz, turn = Tall.spot(px, pz, hx, hz)
	local at = { px = px, pz = pz, x = sx, z = sz, yaw = turn }
	local old
	for i = 0, 120 do
		local b = Tall.body(at, i / 60)
		assert(b == b and (b * Vector3.new(0, -1, 0)).Y > 0.3, "its body is nowhere")
		if old then assert((b.Position - old).Magnitude < 0.5, "it jumps") end
		old = b.Position
	end
end
print(string.format("%d kills: you lie there after %.2f s, no room to fall straight %d times, none at all %d times; eyes in a wall %d times, body in a wall %d times; planning %.2f ms at most, %.1f s in all", n, lands, cramped, none, out, stuck, worst * 1000, os.clock() - t0))
assert(stuck / n < 0.02, "bodies in walls")
print(string.format("your head lies in a wall %d times, under his foot %d times", lost, shoe))
assert(lost / n < 0.02 and shoe / n < 0.02, "where is your head")
assert(out / n < 0.01, "eyes in walls")
