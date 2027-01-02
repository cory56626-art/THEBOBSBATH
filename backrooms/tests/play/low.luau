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
-- leaning: always to the side you press, whichever way you look and wherever the walls are
local done, wrong, least = 0, 0, 9
math.randomseed(4)
local R = { NextInteger = function(_, a, b) return math.random(a, b) end, NextNumber = function(_, a, b) return a + (b - a) * math.random() end }
local key = { [-1] = "Q", [1] = "E" }
while done < 60 do
	local i, j = R:NextInteger(20, 90), R:NextInteger(5, 90)
	local s = Place.spot(i, j)
	if Place.wet(s[1], s[2]) then continue end
	local yaw, side, with = R:NextNumber(-3.1, 3.1), done % 2 * 2 - 1, done % 4 < 2
	put(s[1], s[2]) run(0.1) e.me.yaw = yaw run(0.3)
	local at, rest = cam(), body().CFrame.Position
	local f = finger()
	if with then e:fire("UserInputService", "InputBegan", f, true) onto(button("Lean"), f) run(0.3) e.me.move = V.new(math.cos(yaw), 0, -math.sin(yaw)) * side else e:key(key[side], true) end
	run(1)
	local out = (cam() - at):Dot(V.new(math.cos(yaw), 0, -math.sin(yaw))) * side
	local room = math.max(0, math.min(2.1, Place.reach(at.X, at.Z, math.cos(yaw) * side, -math.sin(yaw) * side, 3) - 0.55))
	if out < room - 0.25 or Lean.now * side < 0.9 or not Place.clear(cam().X, cam().Z, cam().X, cam().Z, 0.3) or (body().CFrame.Position - rest).Magnitude > 0.05 then wrong += 1 print("    ", yaw, side, with, out, room) end
	if room > 2 then least = math.min(least, out) end
	if done == 4 then run(0.4) check(char():GetAttribute("Lean") == side, "the others see you lean to that side") end
	if with then e.me.move = V.zero run(0.05) e:fire("UserInputService", "InputEnded", f, false) else e:key(key[side], false) end
	run(0.8)
	if (cam() - at).Magnitude > 0.25 then wrong += 1 print("    not back", (cam() - at).Magnitude) end
	done += 1
end
do
	-- the stick alone walks, the button alone does nothing, and while you run a thumb that lands on it doesn't stop you
	local from = body().CFrame.Position
	local f = finger() e:fire("UserInputService", "InputBegan", f, true) onto(button("Lean"), f) run(0.6)
	check(math.abs(Lean.now) < 0.01, "the button alone: nothing") e:fire("UserInputService", "InputEnded", f, false) run(0.2)
	e.me.move = V.new(1, 0, 0) run(0.6) check((body().CFrame.Position - from).Magnitude > 1 and math.abs(Lean.now) < 0.01, "the stick alone: you walk") e.me.move = V.zero run(0.5)
	e.me.move = V.new(0, 0, -1) e:key("LeftShift", true) run(0.5) f = finger() e:fire("UserInputService", "InputBegan", f, true) onto(button("Lean"), f) run(0.3)
	check(Legs.running and not Lean.held, "in the middle of running it does nothing") e:fire("UserInputService", "InputEnded", f, false) e:key("LeftShift", false) e.me.move = V.zero run(0.5)
end
check(wrong == 0, "%d times, half with the button and the stick, half with a key, looking everywhere: wrong %d; with room your eyes go at least %.1f studs out", done, wrong, least)
-- the zoom: in slowly, out again, on your knees too, slower to look around with, and gone when you run or a new tape begins
local function fov() return e.camera.FieldOfView end
local function tapped() local g = finger() e:fire("UserInputService", "InputBegan", g, true) onto(button("Zoom"), g) run(0.05) e:fire("UserInputService", "InputEnded", g, true) end
do
	-- the little motor of the lens: you hear it while it moves, and only then
	local function lens() for _, s in e.unwrap(e.game:GetService("SoundService")):GetDescendants() do if s.Name == "Lens" then return s end end end
	local l, most, after = lens(), 0, 0
	tapped() for _ = 1, 60 do e:frame(1 / 60) most = math.max(most, l.Volume) end run(1.5) after = l.Volume local in_ = e.wrap(l).PlaybackSpeed
	local still = not e.wrap(l).IsPlaying
	tapped() run(0.2) local out_ = e.wrap(l).PlaybackSpeed run(1.5)
	check(most > 0.7 and after == 0 and still and out_ > in_ and l.Volume == 0, "the lens has a motor: %.2f loud while it moves, %.2f once it is there, a little higher on its way out (%.2f, %.2f)", most, after, in_, out_)
end
do
	put(620, 300) e.me.yaw = 0.5 run(1)
	local far = fov()
	tapped() run(0.35) local half = fov() run(1.6) local near = fov()
	check(far > 64 and half < far - 6 and half > near + 6 and near > 23.5 and near < 27, -- three times as big and no more
		 "zoom button: %.0f degrees, %.0f on the way, %.1f zoomed in", far, half, near)
	local function spun() local was = e.camera.CFrame.LookVector e.me.spin = 0.02 run(0.25) e.me.spin = nil local l = e.camera.CFrame.LookVector return math.deg(math.acos(math.clamp(was:Dot(l), -1, 1))) end
	local slow = spun()
	e:key("C", true) run(1) check(Legs.low and fov() < 28, "and it stays in on your knees") e:key("C", true) run(0.6)
	tapped() run(1) check(math.abs(fov() - far) < 0.5, "out again")
	local quick = spun()
	check(quick / slow > 2.6 and quick / slow < 3.5, "the same move of your thumb turns you %.1f degrees zoomed in, %.1f otherwise", slow, quick)
	e:key("Z", true) run(1.8) local key_ = fov() e.me.move = V.new(1, 0, 0) e:key("LeftShift", true) run(1.5) local ran = fov() e:key("LeftShift", false) e.me.move = V.zero run(1)
	check(key_ < 28 and ran > 64, "the key does it too, and running takes it out")
end
-- what he sees of somebody behind a low wall
local seen, hid, near_ = 0, 0, 0
for px = 0, 9 do for pz = 0, 9 do for _, b in Rooms.at(px, pz).walls do
	if not b.half or b.y1 and (b.y1 > 4.8 or b.y1 < 3) then continue end -- (the cubicles in the office are as high as your eyes, the counter there is lower than your knees hide, and he never comes there)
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
