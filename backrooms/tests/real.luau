-- cloud.py run tests/real.luau VERSION : every piece of the game, used one by one on Roblox's own machines (its scripts are off here)
local RS, SSS, SP = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService"), game:GetService("StarterPlayer")
local out = {}
local function say(...) table.insert(out, string.format(...)) print(string.format(...)) end
local t0 = os.clock()
local rooms = Instance.new("Folder")
rooms.Name = "Rooms"
require(SSS.Server.Build)(rooms)
rooms.Parent = workspace
say("putting the rooms up took %.0f ms", (os.clock() - t0) * 1000)
say("rooms up: %s, parts %d, textures %d", tostring(rooms ~= nil), rooms and #rooms.Walls:GetChildren() or 0, (function() local n = 0 for _, d in rooms:GetDescendants() do if d:IsA("Texture") then n += 1 end end return n end)())
local C = SP.StarterPlayerScripts.Client
local Clip = require(RS.Shared.Clip)
local Beat = require(RS.Shared.Beat)
local Place = require(RS.Shared.Place)
local a = os.clock()
for _, n in { "run", "prowl", "walk", "rest", "stand", "halt", "kill", "drag" } do Clip.load(n) end
say("clips unpacked in %.0f ms", (os.clock() - a) * 1000)
a = os.clock()
local worst = 0
for i = 1, 60 do
	local p, q = Place.spots[math.random(#Place.spots)], Place.spots[math.random(#Place.spots)]
	local b = os.clock()
	Place.way(p[1], p[2], q[1], q[2])
	worst = math.max(worst, os.clock() - b)
end
say("finding a way: %.1f ms usually, %.1f ms at worst", (os.clock() - a) / 60 * 1000, worst * 1000)
-- his brain on this machine: what does a second of hunting cost?
a = os.clock()
local Brain = require(SSS.Server.Brain)
say("the map in his head took %.0f ms to open", (os.clock() - a) * 1000)
local him = Brain.new(60, 60, 0, 100, Random.new(3))
local cost, most, modes = 0, 0, {}
for i = 1, 60 * 90 do
	local now = 100 + i / 60
	local w = now * 0.12
	local px, pz = Place.push(84 + math.cos(w) * 60, 72 + math.sin(w) * 50, 1)
	local c = os.clock()
	him:update(now, him.mode == "catch" and {} or { { id = 1, x = px, z = pz, speed = 18, vx = 0, vz = 0 } })
	c = os.clock() - c
	cost += c most = math.max(most, c) modes[him.mode] = (modes[him.mode] or 0) + 1
	if i % 600 == 0 then task.wait() end
end
local list = {} for k, v in modes do table.insert(list, k .. " " .. v // 60) end
say("thinking: %.3f ms a frame, %.1f ms at most (90 s: %s)", cost / 5400 * 1000, most * 1000, table.concat(list, ", "))
-- his body, moved by the very code that runs on your iPad
local Him = require(C.Him)
local body = RS.Bodies.Remainder:Clone()
Him.load(body)
local root = body:FindFirstChild("RootPart", true)
Him.now = { mode = "run", since = 100, who = 0, turn = 0, x = 60, z = 60, yaw = 0.7, count = 1 }
a = os.clock()
for i = 1, 240 do Him.step(100.1 + i / 60, 1 / 60, Vector3.new(80, 4, 20)) end
say("moving him costs %.2f ms a frame", (os.clock() - a) / 240 * 1000)
task.wait(0.2)
local low, high = 99, -99
for _, b in body:GetDescendants() do
	if b:IsA("Bone") and b.Name ~= "Root" then local y = b.TransformedWorldCFrame.Position.Y low, high = math.min(low, y), math.max(high, y) end
end
say("while running his joints are between %.2f and %.2f studs high; body at %.0f, %.0f", low, high, root.Position.X, root.Position.Z)
for _, p in body:GetDescendants() do
	if p:IsA("MeshPart") and (not p.HasSkinnedMesh or (p.Size - p.MeshSize).Magnitude > 0.01) then say("BAD PART %s", p.Name) end
end
-- sounds: every one of them really loads, with the right length
local Ears = require(C.Ears)
local all = Ears.load(root)
local CP = game:GetService("ContentProvider")
local bad = {}
local need = { rooms.Walls:FindFirstChildWhichIsA("BasePart"), rooms.Carpet, rooms.Ceiling, body }
for _, s in all do table.insert(need, s) end
pcall(function() CP:PreloadAsync(need, function(id, status) if status ~= Enum.AssetFetchStatus.Success then table.insert(bad, id .. " " .. status.Name) end end) end)
task.wait(1)
for _, s in all do say("sound %-7s loaded %s, %.3f s", s.Name, tostring(s.IsLoaded), s.TimeLength) end
say("anything that didn't load: %s", #bad == 0 and "nothing" or table.concat(bad, ", "))
for i = 1, 30 do Ears.step(1 / 60, Vector3.new(20, 4, 20), 60, 60, i < 15 and "run" or "halt", i / 60) end
for i = 1, 30 do Ears.step(1 / 60, Vector3.new(20, 4, 20), 60, 60, i < 15 and "prowl" or "run", i % 15 / 60, 0.4) end
for i = 1, 60 do Ears.step(1 / 60, Vector3.new(20, 4, 20), 60, 60, i < 30 and "kill" or "drag", i / 60, nil, true) end
Ears.taken() Ears.ending(true) Ears.crushed() Ears.walk(1, 17) Ears.start()
local Eyes = require(C.Eyes)
local cam = Instance.new("Camera")
cam.Parent = workspace
Eyes.before(cam) Eyes.after(cam, 1 / 60, 5, 17, "run", 1.5, 60, 60) Eyes.after(cam, 1 / 60, 5, 17, "prowl", 1.5, 60, 60, 0.3)
-- the end, from the touch to the blue, with a real avatar in his hands
local Kill = require(RS.Shared.Kill)
local Limp = require(C.Limp)
for _, kind in { "R15" } do -- the game makes everybody R15
	local ok, body2 = pcall(function() return game:GetService("Players"):CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), Enum.HumanoidRigType[kind]) end)
	if not ok then say("no %s to try: %s", kind, tostring(body2)) continue end
	body2:PivotTo(CFrame.new(60, 3, 60))
	body2.Parent = workspace
	local px, pz, yaw = Place.face(60, 60, 60, 54, 0)
	local steps, long, t1 = 0, 0, os.clock()
	local plan = Kill.plan(px, pz, yaw, function() steps += 1 long = math.max(long, os.clock() - t1) task.wait() t1 = os.clock() end)
	Him.take({ since = 200, x = px, z = pz, yaw = yaw })
	local t2, pieces = os.clock(), 0
	repeat Him.step(200.2, 1 / 60, nil) task.wait() pieces += 1 until Him.plan.stomp or pieces > 300
	say("your own screen knows how it goes after %d frames", pieces)
	local limp = Limp.new(body2)
	local lowName = ""
	local grip, lowest, highest, cost2, frames, apart = 0, 99, -99, 0, 0, 0
	for i = 0, math.floor(plan.stomp * 60) do
		local u = i / 60
		Him.step(200 + Him.LATE + u, 1 / 60, nil)
		if i % 40 == 0 then task.wait() end
		if Him.plan.stomp then
			local c = os.clock()
			limp:step(Him.plan, u, 1 / 60, Him.hand, Eyes.lens(Him.plan, u))
			cost2 += os.clock() - c frames += 1
			if u < Kill.SLAM then Eyes.held(cam, Him.plan, cam.CFrame, u, 5, Him.head) else Eyes.lying(cam, Him.plan, u, Him.playing, Him.age, Him.from, 10) end
			if cam.CFrame.Position ~= cam.CFrame.Position then say("THE CAMERA IS NOWHERE at %.2f", u) break end
			for _, p in limp.copy:GetChildren() do if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then highest = math.max(highest, p.Position.Y) if p.Position.Y < lowest then lowest, lowName = p.Position.Y, string.format("%s at %.2f s", p.Name, u) end end end
			for _, j in limp.joints do apart = math.max(apart, ((j.on.CFrame * j.a).Position - (j.part.CFrame * j.b:Inverse()).Position).Magnitude) end
			local foot = limp.copy:FindFirstChild("RightFoot")
			if foot and Him.playing == "drag" then grip = math.max(grip, ((foot.CFrame * foot.RightAnkleRigAttachment.CFrame).Position - Him.hand.Position).Magnitude) end
		end
	end
	say("the end with an %s: %d joints, %d loose parts, leg %.2f, parts between %.2f (%s) and %.2f studs high, hand to ankle %.2f at most, joints %.2f apart, %.2f ms a frame. plan in %d pieces, longest %.1f ms; stomp at %.2f s", kind, #limp.joints, #limp.extras, limp.leg, lowest, lowName, highest, grip, apart, cost2 / math.max(1, frames) * 1000, steps, long * 1000, plan.stomp)
	limp:drop()
	Him.release()
	body2:Destroy()
end
local Lamps = require(C.Lamps)
Lamps.load(rooms.Lamps)
local eye = Vector3.new(60, 4, 60)
Lamps.step(1, 1 / 60, eye, true)
a = os.clock()
for i = 1, 120 do Lamps.step(1 + i / 60, 1 / 60, eye + Vector3.new(i / 20, 0, 0)) end
say("lamps cost %.2f ms a frame", (os.clock() - a) / 120 * 1000)
local on = 0
for _, d in rooms.Lamps:GetDescendants() do if d:IsA("SurfaceLight") and d.Enabled then on += 1 end end
say("lamps lit near you: %d", on)
body:Destroy()
return table.concat(out, "\n")
