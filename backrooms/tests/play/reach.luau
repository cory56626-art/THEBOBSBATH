-- PLACE=game.rbxl PART=1 lune run tests/play/reach.luau (1: breakers and bottles, 2 to 4: a third of the doors) : the buttons of everything you can open, shut, throw or drink.  From every spot near one:
-- is there a wall in between, and is there a button?  Until version 188 they showed through walls, and a breaker on the other side looked like one that wasn't there
local process = require("@lune/process")
local e = require("./world")(process.env.PLACE or "game.rbxl")
local part = tonumber(process.env.PART or "1")
local Shared = e.game:GetService("ReplicatedStorage").Shared
local Ask, Hinges = e:require(e.client.Ask, "client"), e:require(e.client.Hinges, "client")
local Rooms, Place, Power, Doors = e:require(Shared.Rooms, "client"), e:require(Shared.Place, "client"), e:require(Shared.Power, "client"), e:require(Shared.Doors, "client")
local V = require("@lune/roblox").Vector3
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
for _ = 1, 120 do e:frame(1 / 60) end
local clock = 1e6
local function near(prompt, x, z)
	clock += 1
	Ask.step(clock, V.new(x, 4.5, z))
	return e.unwrap(prompt).MaxActivationDistance > 0
end
-- does the line from your eyes to it go through any wall?  Worked out here once more, and not with what the game uses: walls are boxes
local function through(x0, z0, x1, z1, own)
	for dx = -1, 1 do for dz = -1, 1 do
		local px, pz = (x0 + x1) / 2 // 144 + dx, (z0 + z1) / 2 // 144 + dz
		if px < 0 or pz < 0 or px > 9 or pz > 9 then continue end
		for _, w in Rooms.at(px, pz).walls do
			if w == own or w.low or w.crawl or w.nook or w.door and not w.lock and w.state ~= 0 then continue end
			local t0, t1 = 0, 1
			for k = 1, 2 do
				local o, d = k == 1 and x0 or z0, k == 1 and x1 - x0 or z1 - z0
				local lo, hi = w[k], w[k + 2]
				if math.abs(d) < 1e-9 then if o <= lo or o >= hi then t1 = -1 end
				else local a, b = (lo - o) / d, (hi - o) / d if a > b then a, b = b, a end t0, t1 = math.max(t0, a), math.min(t1, b) end
			end
			if t1 - t0 > 1e-6 then return true end
		end
	end end
	return false
end
local function try(what, prompt, x, z, reach, px, pz, own, step)
	local can, cant, wrong, seen = 0, 0, 0, 0
	local nearest = math.huge
	for r = 1.5, reach - 0.5, step do
		for i = 0, 15 do
			local a = i * math.pi / 8 + 0.1
			local ex, ez = x + math.sin(a) * r, z + math.cos(a) * r
			if not Place.clear(ex, ez, ex, ez, 0.6) then continue end -- nobody can stand there
			local qx, qz = px, pz
			if type(px) == "function" then qx, qz = px(ex, ez) end
			local wall, shown = through(ex, ez, qx, qz, own), near(prompt, ex, ez)
			if shown then can += 1 if r < nearest then nearest = r end else cant += 1 end
			if shown and wall then wrong += 1 elseif not shown and not wall then seen += 1 end
		end
	end
	return can, cant, wrong, seen, nearest
end
local sum = { n = 0, none = 0, wrong = 0, seen = 0, can = 0, cant = 0 }
local function add(what, ...)
	local can, cant, wrong, seen = ...
	sum.n += 1 sum.can += can sum.cant += cant sum.wrong += wrong sum.seen += seen
	if can < 3 then sum.none += 1 print("   nobody gets to", what, can, cant) end
end
local function done(name)
	check(sum.n > 0 and sum.none == 0 and sum.wrong == 0 and sum.seen <= sum.can * 0.01, "%d %s: a button from %d spots, none from %d.  Through a wall: %d.  In plain sight and no button: %d", sum.n, name, sum.can, sum.cant, sum.wrong, sum.seen)
	sum = { n = 0, none = 0, wrong = 0, seen = 0, can = 0, cant = 0 }
end
local rooms = e.game:GetService("Workspace").Rooms
if part == 1 then
	local front = 0
	for _, m in rooms:GetChildren() do
		if m.Name ~= "Breaker" then continue end
		local c = e.unwrap(m.Case).CFrame
		local p, out = c.Position, c.LookVector
		add("a breaker", try("breaker", m.Case.ProximityPrompt, p.X, p.Z, 9, p.X + out.X * 0.7, p.Z + out.Z * 0.7, nil, 1.5))
		for i = 0, 15 do local a = i * math.pi / 8 local x, z = p.X + math.sin(a) * 4, p.Z + math.cos(a) * 4 if (x - p.X) * out.X + (z - p.Z) * out.Z < -0.5 and near(m.Case.ProximityPrompt, x, z) then front += 1 end end
	end
	done("breakers") check(front == 0, "never from behind the wall it hangs on (%d)", front)
	for _, m in rooms:GetChildren() do
		if m.Name ~= "Bottle" then continue end
		local p = e.unwrap(m.Glass).CFrame.Position
		add("a bottle", try("bottle", m.Glass.ProximityPrompt, p.X, p.Z, 8, p.X, p.Z, nil, 1.2))
	end
	done("bottles")
else
	local Halls = e:require(e.client.Halls, "client")
	local ids = {}
	for px = 0, 9 do for pz = 0, 9 do for _, w in Rooms.at(px, pz).walls do if w.door and type(w.door) == "number" then table.insert(ids, w.door) end end end end
	for i, id in ids do
		if i % 3 ~= part - 2 then continue end
		local d = Doors.get(id)
		if not Hinges.up[id] then Hinges.hang(d) end
		local cx, cz, nx, nz = Doors.at(d)
		add("door " .. id, try("door", Hinges.up[id].prompt, cx, cz, 6.5, function(x, z) local s = Doors.side(d, x, z) return cx + nx * s * 0.9, cz + nz * s * 0.9 end, nil, d, 1.5))
	end
	done("doors")
end
local n = 0 for _, f in e.faults do n += 1 print(f) end
print("wrong", bad, "faults", n)
if bad + n > 0 then process.exit(1) end
