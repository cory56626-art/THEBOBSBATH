-- PLACE=game.rbxl lune run tests/play/doors.luau : doors: shut, open, pushed open at a run, never shut on anybody, smashed by him, and whole again later
local process, roblox = require("@lune/process"), require("@lune/roblox")
local e = require("./world")(process.env.PLACE or "game.rbxl")
local V, CF = roblox.Vector3, roblox.CFrame
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function run(s) for _ = 1, math.ceil(s * 60) do e:frame(1 / 60) end end
local RS, server = e.game:GetService("ReplicatedStorage"), e.game:GetService("ServerScriptService").Server
local Shared = RS.Shared
local Brain = e:require(server.Brain, "server")
local sees = Brain.sees
Brain.sees = function() return false end
local Switch = e:require(server.Switch, "server") Switch.FIRST = { 9000, 9001 }
local Doors, SDoors, Place, SPlace, Rooms = e:require(Shared.Doors, "client"), e:require(Shared.Doors, "server"), e:require(Shared.Place, "client"), e:require(Shared.Place, "server"), e:require(Shared.Rooms, "client")
local Hinges, Ask = e:require(e.client.Hinges, "client"), e:require(e.client.Ask, "client")
local function body() return e.unwrap(e.player.Character).HumanoidRootPart end
local function put(x, z) body().CFrame = CF.new(x, 3, z) end
-- a shut door with room on both sides
local d
for px = 3, 6 do for pz = 0, 9 do for _, b in Rooms.at(px, pz).walls do
	if b.door and not b.lock and not d and b.state == 0 then
		local x, z, nx, nz = Doors.at(b)
		if Place.clear(x - nx * 1, z - nz * 1, x - nx * 12, z - nz * 12, 1) and Place.clear(x + nx, z + nz, x + nx * 12, z + nz * 12, 1) then d = b end
	end
end end end
local x, z, nx, nz = Doors.at(d)
local id = d.door
put(x - nx * 7, z - nz * 7) run(3)
local h = Hinges.up[id]
check(h and h.leaf and h.block.CanCollide and math.abs(h.leaf.CFrame.Position.Y - Doors.HIGH / 2) < 0.01, "a shut door, and it is solid")
local function tip() -- the far corner of it
	return (e.unwrap(h.leaf).CFrame * CF.new(Doors.WIDE / 2, 0, 0)).Position
end
local was = tip()
check(not Place.clear(x - nx * 7, z - nz * 7, x + nx * 7, z + nz * 7) and not SPlace.clear(x - nx * 7, z - nz * 7, x + nx * 7, z + nz * 7), "nobody sees through it")
check(SPlace.walks(x - nx * 7, z - nz * 7, x + nx * 7, z + nz * 7), "but he knows it is a way through")
-- opening it
local function press() local cx = e.cx e.cx = "client" e.signal(e.unwrap(h.prompt), "Triggered"):Fire(e.player) e.cx = cx end
put(x - nx * 11, z - nz * 11) run(0.3) press() run(0.2)
check(SDoors.get(id).state == 0, "from eleven studs away the server says no") run(0.6)
check(Doors.get(id).state == 0 and (tip() - was).Magnitude < 0.05, "and your screen shuts it again")
put(x - nx * 3.5, z - nz * 3.5) run(0.5)
press() run(0.1) check(not h.block.CanCollide, "opened: nothing in the way at once") run(0.9)
local s = Doors.get(id).state
check(s == 1 and SDoors.get(id).state == 1, "it is open, away from you")
local t = tip()
check((t.X - x) * nx + (t.Z - z) * nz > 3, "its edge stands %.1f studs into the other room", (t.X - x) * nx + (t.Z - z) * nz)
check(Place.clear(x - nx * 7, z - nz * 7, x + nx * 7, z + nz * 7) and SPlace.clear(x - nx * 7, z - nz * 7, x + nx * 7, z + nz * 7), "and everybody sees through")
check(h.prompt.ActionText == "Close", "now the button says Close")
-- shutting it with yourself in the doorway
put(x, z) run(0.4) press() run(0.8)
check(not h.block.CanCollide, "shut while you stand in it: not solid") put(x + nx * 4, z + nz * 4) run(0.3)
check(Doors.get(id).state ~= 0 or h.block.CanCollide, "solid once you are out")
if Doors.get(id).state ~= 0 then press() run(0.8) end
check(Doors.get(id).state == 0 and SDoors.get(id).state == 0 and (tip() - was).Magnitude < 0.05 and h.block.CanCollide, "shut, exactly where it was")
-- running at it, from the other side
e:key("LeftShift", true) e.me.move = V.new(-nx, 0, -nz)
put(x + nx * 9, z + nz * 9) run(0.9)
e.me.move = V.new(0, 0, 0) e:key("LeftShift", false) run(0.6)
check(Doors.get(id).state == -1 and SDoors.get(id).state == -1, "run at it and you push it open, the other way round: %d", Doors.get(id).state)
put(x - nx * 4, z - nz * 4) run(0.5) press() run(0.8) check(SDoors.get(id).state == 0, "shut again")
-- a locked one: it rattles, for everybody, and stays shut
do
	local l
	for px = 2, 7 do for pz = 0, 9 do for _, b in Rooms.at(px, pz).walls do if b.lock and not l then l = b end end end end
	local lx, lz, mx, mz = Doors.at(l)
	local cry, heard = {}, Hinges.heard
	Hinges.heard = function(kind, at) table.insert(cry, kind) heard(kind, at) end
	put(lx - mx * 4, lz - mz * 4) run(3)
	local q = Hinges.up[l.door]
	check(q and q.leaf and q.block.CanCollide and q.prompt.ActionText == "Open", "a locked door looks like any other")
	local function corner() return (e.unwrap(q.leaf).CFrame * CF.new(Doors.WIDE / 2, 0, 0)).Position end
	local rest, far = corner(), 0
	do local cx = e.cx e.cx = "client" e.signal(e.unwrap(q.prompt), "Triggered"):Fire(e.player) e.cx = cx end
	for _ = 1, 60 do run(1 / 60) far = math.max(far, (corner() - rest).Magnitude) end
	check(far > 0.008 and far < 0.12 and (corner() - rest).Magnitude < 1e-3, "pull at it and it gives %.3f studs, no more, and it is back where it was", far)
	check(#cry == 1 and cry[1] == "locked" and q.prompt.ActionText == "Locked", "it rattles once, and now the button says Locked")
	check(Doors.get(l.door).state == 0 and SDoors.get(l.door).state == 0 and q.block.CanCollide, "shut, here and on the server")
	do local cx = e.cx e.cx = "client" Hinges.rattle(l.door) e.cx = cx end run(1)
	check(#cry == 2, "somebody else pulls at it: you hear that too")
	e:key("LeftShift", true) e.me.move = V.new(mx, 0, mz) run(0.8) e.me.move = V.new(0, 0, 0) e:key("LeftShift", false)
	check(Doors.get(l.door).state == 0 and #cry == 2, "run at it: nothing, you know it is locked")
	Hinges.heard = heard
	put(x - nx * 4, z - nz * 4) run(1)
	h = Hinges.up[id] -- you were far away: it was taken down and hung up again
end
-- him
local other
for oid, o in Rooms.doors do local ox, oz = Doors.at(o) if oid ~= id and not o.lock and o.state == 0 and (ox - x) ^ 2 + (oz - z) ^ 2 < 55 * 55 then other = o end end
local function him(mode, b) -- he goes at it in this gait
	local bx, bz, mx, mz = SDoors.at(b)
	local r = { NextNumber = function(_, a, c) return (a + c) / 2 end, NextInteger = function(_, a) return a end }
	local q = Brain.new(bx - mx * 9, bz - mz * 9, Brain.toward(mx, mz), 100, r)
	q:enter(mode, 100, "test") q.way, q.step = { { bx + mx * 9, bz + mz * 9 } }, 1
	local cx = e.cx e.cx = "server"
	for i = 1, 600 do q:go(mode, 100 + i / 60, 1 / 60, 3, 0.1) if SDoors.get(b.door).state ~= 0 then break end end
	e.cx = cx
	return math.abs((q.x - bx) * mx + (q.z - bz) * mz)
end
if other then
	local off = him("prowl", other)
	check(SDoors.get(other.door).state == 1, "creeping he opens it, %.1f studs before it", off)
	run(0.3) check(Doors.get(other.door).state == 1, "and you see it open")
end
put(x - nx * 14, z - nz * 14) run(0.5)
local off = him("run", d)
check(SDoors.get(id).state == 9, "running he goes straight through it, %.1f studs before it", off)
run(0.1)
local bits, stump = 0, false
for _, p in e.unwrap(h.model):GetChildren() do if p.Name:find("^Splinter") then bits += 1 end if p.Name == "Stump" then stump = true end end
check(bits == 11 and stump and h.leaf == nil and not h.block.CanCollide and not h.prompt.Enabled, "%d splinters and a strip on the hinges, no door and no button", bits)
local low = 9
for _ = 1, 90 do e:frame(1 / 60) for _, p in e.unwrap(h.model):GetChildren() do if p.Name:find("^Splinter") then low = math.min(low, p.CFrame.Position.Y) end end end
local flat, beyond = 0, 0
for _, p in e.unwrap(h.model):GetChildren() do if p.Name:find("^Splinter") then
	local c = p.CFrame
	if math.abs(c.Position.Y) < 0.12 and math.abs(c.LookVector.Y) > 0.99 then flat += 1 end
	if (c.Position.X - x) * nx + (c.Position.Z - z) * nz > 0 then beyond += 1 end
end end
check(low > 0.02 and flat == 11 and beyond == 11, "they all lie flat on the floor (%d), on the side he went to (%d), never under it (%.2f)", flat, beyond, low)
check(next(Hinges.moving) == nil, "and nothing moves any more")
press() run(0.3) check(SDoors.get(id).state == 9, "nobody can shut that")
-- somebody who comes in now
check(SDoors.text():find(id .. ":9", 1, true) ~= nil, "somebody who joins now hears of it: %s", SDoors.text())
-- whole again, but only behind your back
run(160) check(SDoors.get(id).state == 9, "after 160 s with you beside it: still broken")
for i = 20, 100 do local p = Place.spot(i, 30) if math.abs(p[1] - x) + math.abs(p[2] - z) > 400 and not Place.wet(p[1], p[2]) then put(p[1], p[2]) break end end run(8)
check(math.abs(SDoors.get(id).state) < 9 and Doors.get(id).state == SDoors.get(id).state, "you far away (%d studs): there is a door again (%s %s)", math.sqrt((body().CFrame.Position.X - x) ^ 2 + (body().CFrame.Position.Z - z) ^ 2), SDoors.get(id).state, Doors.get(id).state)
-- the button on the screen
if SDoors.get(id).state ~= 0 then SDoors.set(id, 0, 1) run(1) end -- he may have been through it already
put(x - nx * 3.5, z - nz * 3.5) run(1.5) h = Hinges.up[id]
local cx = e.cx e.cx = "client" e.signal(e.unwrap(h.prompt), "PromptShown"):Fire(roblox.Enum.ProximityPromptInputType.Touch) e.cx = cx run(0.1)
local gui = e.unwrap(e.player:FindFirstChild("PlayerGui")):FindFirstChild("Ask")
local says = false if gui then for _, c in gui:GetDescendants() do if (c:IsA("TextLabel") or c:IsA("TextButton")) and c.Text == "Open" then says = true end end end
check(gui and says and Ask.shown == 1, "a button that says Open (%s, %s, shown %s)", h.prompt.ActionText, SDoors.get(id).state, Ask.shown)
e.cx = "client" e.signal(e.unwrap(h.prompt), "PromptHidden"):Fire() e.cx = cx run(0.1)
check(Ask.shown == 0 and not e.unwrap(e.player:FindFirstChild("PlayerGui")):FindFirstChild("Ask"), "and gone when you walk off")
Brain.sees = sees
print("wrong", bad, "faults", e.faults or 0)
if bad > 0 or next(e.faults or {}) then process.exit(1) end
