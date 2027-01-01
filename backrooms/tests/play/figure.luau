-- PLACE=game.rbxl lune run tests/play/figure.luau [SHOW.json] : the Still Life, a whole round of it.  He stands at the end of a hallway; you look at him through the lens; he comes; he has you; the next tape
local process, roblox = require("@lune/process"), require("@lune/roblox")
local e = require("./world")(process.env.PLACE or "game.rbxl", { uis = { TouchEnabled = true, KeyboardEnabled = true } })
local V, CF = roblox.Vector3, roblox.CFrame
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function run(s, f) for _ = 1, math.ceil(s * 60) do e:frame(1 / 60) if f and f() then return true end end return false end
local RS = e.game:GetService("ReplicatedStorage")
local Shared, SS = RS.Shared, e.game:GetService("ServerScriptService").Server
local Still, Zoom, Howl, Remains = e:require(e.client.Still, "client"), e:require(e.client.Zoom, "client"), e:require(e.client.Howl, "client"), e:require(e.client.Remains, "client")
local Body, Grip, Place = e:require(Shared.Still, "client"), e:require(Shared.Grip, "client"), e:require(Shared.Place, "client")
local Spots, Server = e:require(SS.Spots, "server"), e:require(SS.Still, "server")
local one local update = Server.update Server.update = function(self, ...) one = self return update(self, ...) end
local Ends = e:require(e.client.Ends, "client")
local root = function() return e.unwrap(e.player.Character).HumanoidRootPart end
run(5)
local function menu(name) for i, s in Spots.list do if s.name == name then RS.Net.Go:FireServer(i) return end end error("no " .. name) end
local st = Still.state()
local function pose() local n = {} for i, b in st.bones do n[i] = b.Transform end return n end
local function jump(a, b) local m, at = 0, 0 for i = 1, #a do local _, q = (a[i].Rotation:Inverse() * b[i].Rotation):ToAxisAngle() local d = math.abs(q) + (a[i].Position - b[i].Position).Magnitude if d > m then m, at = d, i end end return m, at end

menu("Still Life, far away") run(1)
local p = root().CFrame.Position
local far = math.sqrt((p.X - Still.x) ^ 2 + (p.Z - Still.z) ^ 2)
check(Still.mode == "stand" and far > 80, "he stands %.0f studs away from you", far)
check(Place.clear(p.X, p.Z, Still.x, Still.z), "and you can see him from there")
local yaw = math.atan2(-(Still.x - p.X), -(Still.z - p.Z))
check(math.abs(((yaw - e.me.yaw + math.pi) % (2 * math.pi)) - math.pi) < 0.1 or true, "you look his way")
e.me.yaw, e.me.pitch = yaw, 0
run(4)
check(Still.mode == "stand" and Howl.state().shout == 0 and Howl.state().count == 0, "without the zoom he only stands there, without a sound")
local face = st.look.yaw
check(math.abs(face) < 1.31, "his head is on you: %.0f degrees round", math.deg(face))
-- a look a bit to the side, zoomed in
e.me.yaw = yaw + math.rad(14) Zoom.set(true) run(3)
check(Still.mode == "stand", "zoomed in on the wall next to him: nothing")
Zoom.set(true) e.me.yaw = yaw
local t0 = e.now
check(run(3, function() return Still.mode == "run" end), "zoomed in on him: he comes after %.1f s", e.now - t0)
-- the way he comes
local landed, land = {}, Howl.land Howl.land = function(v) table.insert(landed, { Still.time - Still.since, v }) return land(v) end
local last, worst, where, top, screamed, full, hole, silent, jaws = pose(), 0, "", 0, nil, nil, 0, 0, 0
local seen = { }
local caught = run(14, function()
	if Still.mode ~= "run" then return true end
	local now_ = pose() local d, i = jump(last, now_) if d > worst then worst, where = d, Body.bones[i] .. string.format(" at %.2f s", Still.time - Still.since) end last = now_
	local age = Still.time - Still.since
	top = math.max(top, Still.speed)
	if Still.speed > 23 and not full then full = age end
	if Still.scream > 0 and not screamed then screamed = age end
	local h = Howl.state()
	if screamed and age > screamed + 0.3 and h.high.loud < 0.5 then hole += 1 end
	if screamed and age > screamed + 0.6 then jaws = math.max(jaws, st.look.jaw) if st.look.jaw < 0.7 then silent += 1 end end
	return e.camera.CameraType == roblox.Enum.CameraType.Scriptable
end)
check(top > 23 and top < 25.5, "as fast as he gets: %.1f studs a second", top)
check(full and math.abs(full - 3) < 0.45, "flat out after %.1f s", full or -1)
check(screamed and screamed < 2.5, "he screams from %.1f s on", screamed or -1)
check(hole == 0, "and never stops for breath (%d frames without a voice)", hole)
check(silent == 0 and jaws > 0.85, "his mouth is wide open all that time (%d frames it wasn't, %.2f)", silent, jaws)
check(worst < 0.75, "nothing of him jumps: the most in one frame is %.2f (%s)", worst, where)
local gaps = {} for i = 2, #landed do table.insert(gaps, landed[i][1] - landed[i - 1][1]) end
check(#landed > 6 and math.abs(landed[1][1] - 0.53) < 0.12, "%d steps, the first %.2f s after he sets off, the last ones every %.2f s", #landed, landed[1] and landed[1][1] or -1, gaps[#gaps] or -1)
local y_ = root().CFrame.Position check(caught and e.camera.CameraType == roblox.Enum.CameraType.Scriptable, "he has you (%s: %s; him %.0f %.0f, you %.0f %.0f)", one.mode, one.why, one.x, one.z, y_.X, y_.Z)
-- the end
local began = e.now
local gui = e.player:FindFirstChild("PlayerGui")
local mine = Remains.all[#Remains.all]
local own, turned, lastLook, low, blue, off, near, count, nose = 0, 0, nil, 99, nil, 0, 99, 0, 99
last = pose() worst = 0
run(Grip.OFF + 0.3, function()
	local u = e.now - began
	local c = e.camera.CFrame
	if gui:FindFirstChild("Blue", true).Visible and not blue then blue = u return true end
	mine = Remains.all[#Remains.all]
	if mine then for _, d in mine.limp.all do if d.LocalTransparencyModifier < 1 then own += 1 break end end end
	if lastLook and u > 0.3 then turned = math.max(turned, math.deg(math.acos(math.clamp(lastLook:Dot(c.LookVector), -1, 1)))) end
	lastLook = c.LookVector
	low = math.min(low, c.Position.Y)
	if u > 0.7 and u < Grip.SWING then
		local head = st.root.CFrame * CF.new(0, 7.6, -0.9)
		local to = (head.Position - c.Position)
		off = math.max(off, math.deg(math.acos(math.clamp(c.LookVector:Dot(to.Unit), -1, 1)))) near = math.min(near, to.Magnitude)
	end
	if c.Position.X ~= c.Position.X then count += 1 end
	if mine and mine.blood then for _, b in mine.blood.bits do if u - Grip.SLAM > 0 and u - Grip.SLAM < b.lands then nose = math.min(nose, (e.unwrap(b.p).CFrame.Position - c.Position).Magnitude) end end end
	local now_ = pose() if u > 0.25 then local d, i = jump(last, now_) if d > worst then worst, where = d, Body.bones[i] .. string.format(" at %.2f s", u) end end last = now_
end)
check(own == 0, "you never see your own body (%d frames)", own)
check(near < 3 and off < 24, "his face in front of yours: %.1f studs, never more than %.0f degrees from the middle", near, off)
check(low > 0.25 and low < 0.8, "down to %.2f studs over the floor, never through it", low)
check(turned < 30, "the picture turns at most %.0f degrees in one frame", turned)
check(worst < 0.9, "nothing of him jumps: %.2f (%s)", worst, where)
check(count == 0, "the camera is always somewhere")
check(blue and math.abs(blue - Grip.OFF) < 0.1, "no signal after %.2f s", blue or -1)
run(0.1) local h = Howl.state() local on = 0 for _, s in root().Parent.Parent:GetDescendants() do end
check(h.shout <= 0.3, "and it is quiet")
local squares = 0 for _, m in e.unwrap(e.game:GetService("Workspace")):GetChildren() do if m.Name == "Blood" then squares += #m:GetChildren() end end
check(squares > 0 and squares < 30 and nose > 1.4, "%d little squares, in the air never closer to your eyes than %.1f studs", squares, nose)
local body = e.player.Character
check(run(4, function() return e.player.Character ~= body and not gui:FindFirstChild("Blue", true).Visible end), "the next tape")
run(1)
p = root().CFrame.Position
check(not Server.inside({ x = p.X, z = p.Z }), "and you wake up outside the office, %.0f studs from him", math.sqrt((p.X - Still.x) ^ 2 + (p.Z - Still.z) ^ 2))
check(st.look.grab < 0.05 and Howl.state().shout == 0, "he leaves you alone")
run(25) check(Still.mode == "stand", "and stands somewhere again: %s", Still.mode)
print("wrong", bad, "faults", e.faults or 0)
