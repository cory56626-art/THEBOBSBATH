-- cloud.py run tests/den.luau VERSION : the crawl spaces (Nooks) on Roblox's own machines, put up by the game's own code.
-- Somebody on their knees gets in, right to the far end.  Somebody standing doesn't get in at all, from no side.  Is the lantern there, does the light come out of the hole?
local SSS, RS, SP, PS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("StarterPlayer"), game:GetService("PhysicsService")
local out, bad = {}, 0
local function say(...) table.insert(out, string.format(...)) end
for _, g in { "Hatch", "Low" } do if not PS:IsCollisionGroupRegistered(g) then PS:RegisterCollisionGroup(g) end end
PS:CollisionGroupSetCollidable("Hatch", "Low", false)
local rooms = Instance.new("Folder")
rooms.Name = "Rooms"
require(SSS.Server.Build)(rooms)
rooms.Parent = workspace
local Halls = require(SP.StarterPlayerScripts.Client.Halls)
local Nooks, Rooms = require(RS.Shared.Nooks), require(RS.Shared.Rooms)
local walls = Instance.new("Folder")
walls.Name = "Walls"
walls.Parent = rooms
Halls.load(walls)
for px = 0, 9 do for pz = 0, 9 do Rooms.at(px, pz) end end
local function cast(group, x, z, tx, tz)
	local p = RaycastParams.new()
	p.CollisionGroup, p.RespectCanCollide = group, true
	-- a body: two wide, five high, one deep, just over the floor
	return workspace:Blockcast(CFrame.lookAt(Vector3.new(x, 2.75, z), Vector3.new(tx, 2.75, tz)), Vector3.new(2, 5, 1), Vector3.new(tx - x, 0, tz - z), p)
end
local n, in_, stood, lamps, slow = 0, 0, 0, 0, 0
local why = {}
for q = 1, #Nooks.all, 5 do
	local b = Nooks.all[q]
	local d = b.door_
	n += 1
	local t0 = os.clock()
	Halls.step(q, d[1], d[2], 0, 0, true)
	slow = math.max(slow, (os.clock() - t0) * 1000)
	local ox, oz = d[1] + d[3] * 3, d[2] + d[4] * 3
	local hit = cast("Low", ox, oz, b.back[1], b.back[2])
	if hit then bad += 1 table.insert(why, string.format("%d: on your knees you hit %s at %.1f %.1f", q, hit.Instance.Name, hit.Position.X - d[1], hit.Position.Z - d[2])) else in_ += 1 end
	local up = cast("Default", ox, oz, b.back[1], b.back[2])
	if up then stood += 1 else bad += 1 table.insert(why, q .. ": somebody standing gets in") end
	-- from every side, at a standing height, to the middle of it
	local mx, mz = (d[1] + b.back[1]) / 2, (d[2] + b.back[2]) / 2
	for a = 0, 11 do
		local x, z = mx + math.sin(a * math.pi / 6) * 9, mz + math.cos(a * math.pi / 6) * 9
		if not cast("Default", x, z, mx, mz) then
			-- a ray that starts inside a wall doesn't see that wall
			local o = OverlapParams.new()
			if #workspace:GetPartBoundsInBox(CFrame.new(x, 2.75, z), Vector3.new(1, 4, 1), o) == 0 then bad += 1 table.insert(why, string.format("%d: open to the side, %d", q, a * 30)) end
		end
	end
	local floor = workspace:Raycast(Vector3.new(b.back[1], 2, b.back[2]), Vector3.new(0, -4, 0))
	if not floor or math.abs(floor.Position.Y) > 0.5 then bad += 1 table.insert(why, q .. ": no floor") end
	for _, l in rooms:GetDescendants() do
		if l:IsA("SpotLight") and l.Parent:IsA("BasePart") and (l.Parent.Position - Vector3.new(mx, 2, mz)).Magnitude < 8 and l.Parent:GetAttribute("Battery") then lamps += 1 break end
	end
end
say("%d of %d looked at: on your knees you get to the far end of %d; standing nobody gets into %d; a lantern in %d; a piece takes %.0f ms at most", n, #Nooks.all, in_, stood, lamps, slow)
if lamps < n then say("lanterns missing: %d", n - lamps) end
for i = 1, math.min(8, #why) do say("   %s", why[i]) end
table.insert(out, bad == 0 and "all right" or "WRONG")
return table.concat(out, "\n")
