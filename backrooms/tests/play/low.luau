-- PLACE=game.rbxl lune run tests/play/low.luau : on your knees: slower, lower, through the holes and up again only where there is room; and looking round a corner
local process, roblox = require("@lune/process"), require("@lune/roblox")
local e = require("./world")(process.env.PLACE or "game.rbxl")
local V, CF, E = roblox.Vector3, roblox.CFrame, roblox.Enum
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function run(s) for _ = 1, math.ceil(s * 60) do e:frame(1 / 60) end end
local RS, server = e.game:GetService("ReplicatedStorage"), e.game:GetService("ServerScriptService").Server
local Shared = RS.Shared
e:require(server.Brain, "server").sees = function() return false end
local Switch = e:require(server.Switch, "server") Switch.FIRST = { 9000, 9001 }
local Place, Rooms, Pace = e:require(Shared.Place, "client"), e:require(Shared.Rooms, "client"), e:require(Shared.Pace, "client")
local Legs, Lean, Eyes, Him = e:require(e.client.Legs, "client"), e:require(e.client.Lean, "client"), e:require(e.client.Eyes, "client"), e:require(e.client.Him, "client")
local ws = e.unwrap(e.game:GetService("Workspace"))
local function char() return e.unwrap(e.player.Character) end
local function body() return char().HumanoidRootPart end
local function human() return e.player.Character:FindFirstChildOfClass("Humanoid") end
local function put(x, z) body().CFrame = CF.new(x, 3, z) end
local function cam() return ws.CurrentCamera.CFrame.Position end
-- a hole with room on both sides
local hole
for px = 2, 8 do for pz = 0, 9 do for _, b in Rooms.at(px, pz).walls do
	if b.crawl and not hole then
		local flat = b[3] - b[1] > b[4] - b[2]
		local x, z = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
		local nx, nz = flat and 0 or 1, flat and 1 or 0
		if Place.clear(x + nx * 2, z + nz * 2, x + nx * 9, z + nz * 9, 1.5) and Place.clear(x - nx * 2, z - nz * 2, x - nx * 9, z - nz * 9, 1.5) then hole = { b = b, x = x, z = z, nx = nx, nz = nz } end
	end
end end end
local h = hole
put(h.x + h.nx * 6, h.z + h.nz * 6) run(4)
local function hatch() for _, d in ws.Rooms.Walls:GetChildren() do if d.Name == "Hatch" and (d.CFrame.Position - V.new(h.x, d.CFrame.Position.Y, h.z)).Magnitude < 1 then return d end end end
local p = hatch()
check(p and math.abs(p.Size.Y + Rooms.hole - Rooms.height) < 0.01 and math.abs(p.CFrame.Position.Y + p.Size.Y / 2 - Rooms.height) < 0.01, "there is a wall over the hole, and the hole is %.1f high", p and p.CFrame.Position.Y - p.Size.Y / 2 or 0)
local solid = 0
for _, d in ws.Rooms.Walls:GetDescendants() do if d:IsA("BasePart") and d.Name == "Wall" and d.CanCollide then
	local c, s = d.CFrame.Position, d.Size
	if math.abs(c.X - h.x) < s.X / 2 + 2.3 * h.nz and math.abs(c.Z - h.z) < s.Z / 2 + 2.3 * h.nx and math.abs((c.X - h.x) * h.nx + (c.Z - h.z) * h.nz) < 1 then solid += 1 end
end end
check(solid == 0, "and nothing else in it")
check(not Place.clear(h.x + h.nx * 6, h.z + h.nz * 6, h.x - h.nx * 6, h.z - h.nz * 6), "he sees only a wall there")
local high = cam().Y
e.me.move = V.new(0, 0, 0)
e:key("C", true) run(1.2)
local low = cam().Y
check(Legs.low and high - low > 1.55 and low < Rooms.hole - 0.6, "C: on your knees, eyes from %.2f down to %.2f", high, low)
local groups = 0 for _, d in e.player.Character:GetDescendants() do if d:IsA("BasePart") and d.CollisionGroup == "Low" then groups += 1 end end
check(groups >= 6, "%d parts of you don't touch the wall over a hole", groups)
check(char():GetAttribute("Low") == true, "the server knows")
e.me.move = V.new(1, 0, 0) run(1)
check(math.abs(human().WalkSpeed - Pace.crouch) < 0.3, "you go %.1f", human().WalkSpeed)
e.me.move = V.new(0, 0, 0)
put(h.x, h.z) run(0.3)
e:key("C", true) run(0.5) check(Legs.low, "in the hole you can't stand up")
e:key("LeftShift", true) run(0.5) check(Legs.low and not Legs.running, "or run") e:key("LeftShift", false)
check(Place.clear(h.x, h.z, h.x - h.nx * 6, h.z - h.nz * 6) and Place.clear(h.x, h.z, h.x + h.nx * 6, h.z + h.nz * 6), "in the hole he sees you from both sides")
put(h.x - h.nx * 5, h.z - h.nz * 5) run(0.3)
e:key("C", true) run(1.2)
groups = 0 for _, d in e.player.Character:GetDescendants() do if d:IsA("BasePart") and d.CollisionGroup == "Low" then groups += 1 end end
check(not Legs.low and math.abs(cam().Y - high) < 0.15 and groups == 0 and char():GetAttribute("Low") == false, "through it, and up again")
e:key("C", true) run(0.5) e:key("LeftShift", true) run(0.2) check(not Legs.low and Legs.running, "running gets you up") e:key("LeftShift", false) run(0.5)
-- the buttons
local function button(name) return e.unwrap(e.player:FindFirstChild("PlayerGui"):FindFirstChild(name, true)) end
local function finger() return { UserInputType = E.UserInputType.Touch, UserInputState = E.UserInputState.Begin, KeyCode = E.KeyCode.Unknown, Position = V.zero, Delta = V.zero } end
local function onto(b, f) local cx = e.cx e.cx = "client" e.signal(b, "InputBegan"):Fire(f) e.cx = cx end
local f = finger() e:fire("UserInputService", "InputBegan", f, true) onto(button("Crouch"), f) run(0.3) e:fire("UserInputService", "InputEnded", f, true)
check(Legs.low, "the Crouch button") f = finger() e:fire("UserInputService", "InputBegan", f, true) onto(button("Crouch"), f) run(0.6) check(not Legs.low, "and up")
-- a corner: stand close behind the end of a wall, looking at it
local done = { [-1] = 0, [1] = 0 }
local wrong = 0
for px = 2, 8 do for pz = 0, 9 do for _, b in Rooms.at(px, pz).walls do
	if b.low or b.crawl or b.place then continue end
	local flat = b[3] - b[1] > b[4] - b[2]
	if not flat or b[3] - b[1] < 8 then continue end
	for _, s in { -1, 1 } do
		local x, z = (s > 0 and b[3] or b[1]) - s * 1, b[4] + 1.8
		-- you look north at the wall; its end is on your right if s is 1
		if Place.clear(x, z, x + s * 5, z, 1) and Place.clear(x + s * 2.2, z, x + s * 2.2, z - 20, 0.5) and Place.clear(x - s * 5, z, x, z, 1) then
			done[s] += 1
			if Lean.choose(x, z, 0) ~= s then wrong += 1 end
			if done[1] == 1 and s == 1 and done[-1] >= 0 then hole.corner = { x, z } end
		end
	end
end end end
check(done[1] > 10 and done[-1] > 10 and wrong < 10, "at %d ends of walls it knows which way to lean, wrong at %d", done[1] + done[-1], wrong)
local c = hole.corner
put(c[1], c[2]) run(0.5) Eyes.face(e.client and ws.CurrentCamera, 0) run(0.5)
local at = cam()
f = finger() e:fire("UserInputService", "InputBegan", f, true) onto(button("Lean"), f) run(1)
local right = ws.CurrentCamera.CFrame.RightVector
local out = cam() - at
check(out.Magnitude > 1.4 and math.abs(body().CFrame.Position.X - c[1]) < 0.3, "the Lean button: your eyes %.2f studs out, your body where it was", out.Magnitude)
check(Place.clear(cam().X, cam().Z, cam().X, cam().Z, 0.4), "not in a wall")
run(0.4) check(math.abs(char():GetAttribute("Lean")) == 1, "the others see you lean")
e:fire("UserInputService", "InputEnded", f, false) run(1.2)
check((cam() - at).Magnitude < 0.2 and Lean.now == 0, "and back")
e:key("Q", true) run(1) check(Lean.now < -0.9, "Q is left") e:key("Q", false) e:key("E", true) run(1) check(Lean.now > 0.9, "E is right") e:key("E", false) run(1)
-- what he sees of somebody behind a low wall
local seen, hid, near_ = 0, 0, 0
for px = 0, 9 do for pz = 0, 9 do for _, b in Rooms.at(px, pz).walls do
	if not b.half then continue end
	local flat = b[3] - b[1] > b[4] - b[2]
	local x, z, nx, nz = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2, flat and 0 or 1, flat and 1 or 0
	if not Place.clear(x + nx * 22, z + nz * 22, x - nx * 1.5, z - nz * 1.5) then continue end
	if Place.over(x + nx * 22, z + nz * 22, 8, x - nx * 1.5, z - nz * 1.5, 4.8) then seen += 1 end
	if not Place.over(x + nx * 22, z + nz * 22, 8, x - nx * 1.5, z - nz * 1.5, 3) then hid += 1 end
	if Place.over(x + nx * 3, z + nz * 3, 8, x - nx * 1.5, z - nz * 1.5, 3) then near_ += 1 end
end end end
check(seen > 20 and hid == seen and near_ == seen, "behind %d low walls: he sees you standing, not on your knees (%d), and again once he is right at it (%d)", seen, hid, near_)
print("wrong", bad, "faults", e.faults or 0)
if bad > 0 or next(e.faults or {}) then process.exit(1) end
